import io
import json
import os
import re
from datetime import datetime
from zoneinfo import ZoneInfo

import pandas as pd
from minio import Minio


KST = ZoneInfo("Asia/Seoul")

MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "minio:9000").replace("http://", "").replace("https://", "")
MINIO_SECURE = os.getenv("MINIO_SECURE", "false").lower() == "true"
MINIO_ACCESS_KEY = os.getenv("MINIO_ACCESS_KEY", "admin")
MINIO_SECRET_KEY = os.getenv("MINIO_SECRET_KEY", "admin")

RAW_BUCKET = os.getenv("RAW_BUCKET", "raw-data")
PARQUET_BUCKET = os.getenv("PARQUET_BUCKET", "parquet-data")

SOURCE_NAME = os.getenv("SOURCE_NAME", "reb")
RAW_PREFIX = os.getenv("RAW_PREFIX", f"{SOURCE_NAME}/xlsx/")
PARQUET_PREFIX = os.getenv("PARQUET_PREFIX", f"{SOURCE_NAME}/energy/")

TARGET_YEAR = os.getenv("TARGET_YEAR")
TARGET_MONTH = os.getenv("TARGET_MONTH")

FORCE_REPROCESS = os.getenv("FORCE_REPROCESS", "false").lower() == "true"


NULL_LIKE_VALUES = {
    "",
    " ",
    "-",
    "--",
    "nan",
    "NaN",
    "None",
    "none",
    "null",
    "NULL",
}


ENERGY_COLUMN_MAP = {
    "전기": "ELEC",
    "전력": "ELEC",
    "가스": "GAS",
    "지역난방": "DIST_HEAT",
    "난방": "HEAT",
    "수도": "WATER",
    "온수": "HOT_WATER",
}


def minio_client() -> Minio:
    return Minio(
        MINIO_ENDPOINT,
        access_key=MINIO_ACCESS_KEY,
        secret_key=MINIO_SECRET_KEY,
        secure=MINIO_SECURE,
    )


def object_exists(client: Minio, bucket: str, key: str) -> bool:
    try:
        client.stat_object(bucket, key)
        return True
    except Exception:
        return False


def upload_bytes(
    client: Minio,
    bucket: str,
    key: str,
    data: bytes,
    content_type: str,
) -> None:
    if not client.bucket_exists(bucket):
        client.make_bucket(bucket)

    client.put_object(
        bucket,
        key,
        io.BytesIO(data),
        length=len(data),
        content_type=content_type,
    )


def list_raw_excel_keys(client: Minio) -> list[str]:
    print(f"list raw excel: s3://{RAW_BUCKET}/{RAW_PREFIX}")

    keys = [
        obj.object_name
        for obj in client.list_objects(RAW_BUCKET, prefix=RAW_PREFIX, recursive=True)
        if obj.object_name.lower().endswith((".xlsx", ".xls"))
    ]

    if not keys:
        raise RuntimeError(f"no raw excel files found: s3://{RAW_BUCKET}/{RAW_PREFIX}")

    return sorted(keys)


def extract_year_month_from_name(filename: str) -> tuple[str, str] | None:
    basename = os.path.basename(filename)

    m = re.search(r"(20\d{2})[-_\.]?(0[1-9]|1[0-2])", basename)
    if not m:
        return None

    return m.group(1), m.group(2)


def clean_string(value):
    if pd.isna(value):
        return None

    value = str(value).strip()

    if value in NULL_LIKE_VALUES:
        return None

    return value


def clean_number(value):
    if pd.isna(value):
        return None

    value = str(value).strip().replace(",", "")

    if value in NULL_LIKE_VALUES:
        return None

    try:
        return float(value)
    except ValueError:
        return None


def normalize_columns(df: pd.DataFrame) -> pd.DataFrame:
    df = df.copy()
    df.columns = [str(c).strip() for c in df.columns]
    return df


def find_column(df: pd.DataFrame, candidates: list[str]) -> str | None:
    cols = {str(c).strip(): c for c in df.columns}

    for candidate in candidates:
        if candidate in cols:
            return cols[candidate]

    for candidate in candidates:
        for col in df.columns:
            if candidate in str(col):
                return col

    return None


def infer_energy_columns(df: pd.DataFrame) -> list[tuple[str, str]]:
    result = []

    for col in df.columns:
        col_name = str(col).strip()

        for keyword, code in ENERGY_COLUMN_MAP.items():
            if keyword in col_name:
                result.append((col, code))
                break

    return result


def normalize_building_sheet(df: pd.DataFrame, year: str, month: str) -> pd.DataFrame:
    df = normalize_columns(df)

    bldg_id_col = find_column(df, ["MGM_BLD_PK", "bldg_id", "건물ID", "건물관리번호"])
    sigungu_cd_col = find_column(df, ["SIGUNGU_CD", "시군구코드"])
    bjdong_cd_col = find_column(df, ["BJDONG_CD", "법정동코드"])
    sido_nm_col = find_column(df, ["SIDO_NM", "시도명"])
    sigungu_nm_col = find_column(df, ["SIGUNGU_NM", "시군구명"])
    bjdong_nm_col = find_column(df, ["BJDONG_NM", "법정동명"])
    bun_col = find_column(df, ["BUN", "본번"])
    ji_col = find_column(df, ["JI", "부번"])
    unit_col = find_column(df, ["UNIT_NM", "단위"])

    energy_cols = infer_energy_columns(df)

    if not energy_cols:
        raise RuntimeError("no building energy columns found")

    rows = []

    for _, r in df.iterrows():
        for energy_col, energy_code in energy_cols:
            energy_use = clean_number(r.get(energy_col))

            if energy_use is None:
                continue

            rows.append(
                {
                    "grain": "building",
                    "year": year,
                    "month": month,
                    "MGM_BLD_PK": clean_string(r.get(bldg_id_col)) if bldg_id_col else None,
                    "SIGUNGU_CD": clean_string(r.get(sigungu_cd_col)) if sigungu_cd_col else None,
                    "BJDONG_CD": clean_string(r.get(bjdong_cd_col)) if bjdong_cd_col else None,
                    "SIDO_NM": clean_string(r.get(sido_nm_col)) if sido_nm_col else None,
                    "SIGUNGU_NM": clean_string(r.get(sigungu_nm_col)) if sigungu_nm_col else None,
                    "BJDONG_NM": clean_string(r.get(bjdong_nm_col)) if bjdong_nm_col else None,
                    "BUN": clean_string(r.get(bun_col)) if bun_col else None,
                    "JI": clean_string(r.get(ji_col)) if ji_col else None,
                    "energy_type": energy_code,
                    "UNIT_NM": clean_string(r.get(unit_col)) if unit_col else None,
                    "energy_use": energy_use,
                }
            )

    return pd.DataFrame(rows)


def normalize_bjdong_sheet(df: pd.DataFrame, year: str, month: str) -> pd.DataFrame:
    df = normalize_columns(df)

    sigungu_cd_col = find_column(df, ["SIGUNGU_CD", "시군구코드"])
    bjdong_cd_col = find_column(df, ["BJDONG_CD", "법정동코드"])
    sido_nm_col = find_column(df, ["SIDO_NM", "시도명"])
    sigungu_nm_col = find_column(df, ["SIGUNGU_NM", "시군구명"])
    bjdong_nm_col = find_column(df, ["BJDONG_NM", "법정동명"])
    unit_col = find_column(df, ["UNIT_NM", "단위"])

    energy_cols = infer_energy_columns(df)

    if not energy_cols:
        raise RuntimeError("no bjdong energy columns found")

    rows = []

    for _, r in df.iterrows():
        for energy_col, energy_code in energy_cols:
            energy_use = clean_number(r.get(energy_col))

            if energy_use is None:
                continue

            rows.append(
                {
                    "grain": "bjdong",
                    "year": year,
                    "month": month,
                    "MGM_BLD_PK": None,
                    "SIGUNGU_CD": clean_string(r.get(sigungu_cd_col)) if sigungu_cd_col else None,
                    "BJDONG_CD": clean_string(r.get(bjdong_cd_col)) if bjdong_cd_col else None,
                    "SIDO_NM": clean_string(r.get(sido_nm_col)) if sido_nm_col else None,
                    "SIGUNGU_NM": clean_string(r.get(sigungu_nm_col)) if sigungu_nm_col else None,
                    "BJDONG_NM": clean_string(r.get(bjdong_nm_col)) if bjdong_nm_col else None,
                    "BUN": None,
                    "JI": None,
                    "energy_type": energy_code,
                    "UNIT_NM": clean_string(r.get(unit_col)) if unit_col else None,
                    "energy_use": energy_use,
                }
            )

    return pd.DataFrame(rows)


def detect_sheet_type(sheet_name: str) -> str | None:
    name = sheet_name.lower()

    if "bjdong" in name or "법정동" in sheet_name or "동별" in sheet_name:
        return "bjdong"

    if "building" in name or "bldg" in name or "건물" in sheet_name:
        return "building"

    return None


def normalize_excel_bytes(data: bytes, key: str) -> pd.DataFrame:
    inferred = extract_year_month_from_name(key)

    if inferred is None:
        if not TARGET_YEAR or not TARGET_MONTH:
            raise RuntimeError(f"cannot infer year/month from file name: {key}")

        year, month = TARGET_YEAR, str(TARGET_MONTH).zfill(2)
    else:
        year, month = inferred

    xls = pd.ExcelFile(io.BytesIO(data))
    frames = []

    for sheet in xls.sheet_names:
        sheet_type = detect_sheet_type(sheet)

        if sheet_type is None:
            print(f"skip unknown sheet: file={key}, sheet={sheet}")
            continue

        df = pd.read_excel(xls, sheet_name=sheet)

        if df.empty:
            print(f"skip empty sheet: file={key}, sheet={sheet}")
            continue

        if sheet_type == "building":
            out = normalize_building_sheet(df, year, month)
        else:
            out = normalize_bjdong_sheet(df, year, month)

        if not out.empty:
            frames.append(out)

    if not frames:
        raise RuntimeError(f"no normalized rows from file: {key}")

    result = pd.concat(frames, ignore_index=True)

    result["energy_use"] = result["energy_use"].map(clean_number)
    result = result[result["energy_use"].notna()].copy()

    result["year"] = result["year"].astype(str)
    result["month"] = result["month"].astype(str).str.zfill(2)

    return result


def build_parquet_key(year: str, month: str) -> str:
    return (
        f"{PARQUET_PREFIX}"
        f"year={year}/"
        f"month={month}/"
        f"reb_energy_{year}{month}.parquet"
    )


def build_metadata_key(run_ts: str) -> str:
    return f"{PARQUET_PREFIX}_metadata/normalize_{run_ts}.json"


def write_parquet(df: pd.DataFrame) -> bytes:
    buffer = io.BytesIO()
    df.to_parquet(buffer, index=False)
    return buffer.getvalue()


def main() -> None:
    client = minio_client()
    raw_keys = list_raw_excel_keys(client)

    all_frames = []

    for key in raw_keys:
        print(f"read raw excel: s3://{RAW_BUCKET}/{key}")

        obj = client.get_object(RAW_BUCKET, key)

        try:
            data = obj.read()
        finally:
            obj.close()
            obj.release_conn()

        normalized = normalize_excel_bytes(data, key)
        all_frames.append(normalized)

    if not all_frames:
        raise RuntimeError("no normalized frames")

    df = pd.concat(all_frames, ignore_index=True)

    df["energy_use"] = df["energy_use"].map(clean_number)
    df = df[df["energy_use"].notna()].copy()

    print(f"normalized rows={len(df)}")
    print(f"grain counts={df['grain'].value_counts(dropna=False).to_dict()}")

    if df.empty:
        raise RuntimeError("normalized dataframe is empty")

    written = []

    for (year, month), part in df.groupby(["year", "month"]):
        key = build_parquet_key(year, month)

        if object_exists(client, PARQUET_BUCKET, key) and not FORCE_REPROCESS:
            print(f"skip existing parquet: s3://{PARQUET_BUCKET}/{key}")
            continue

        parquet_bytes = write_parquet(part)

        upload_bytes(
            client,
            PARQUET_BUCKET,
            key,
            parquet_bytes,
            "application/octet-stream",
        )

        print(f"uploaded parquet: s3://{PARQUET_BUCKET}/{key}, rows={len(part)}")

        written.append(
            {
                "bucket": PARQUET_BUCKET,
                "key": key,
                "year": year,
                "month": month,
                "rows": len(part),
                "grain_counts": part["grain"].value_counts(dropna=False).to_dict(),
            }
        )

    run_ts = datetime.now(KST).strftime("%Y%m%dT%H%M%S%z")

    metadata = {
        "job": "normalize_reb_parquet",
        "source": SOURCE_NAME,
        "raw_bucket": RAW_BUCKET,
        "raw_prefix": RAW_PREFIX,
        "parquet_bucket": PARQUET_BUCKET,
        "parquet_prefix": PARQUET_PREFIX,
        "target_year": TARGET_YEAR,
        "target_month": TARGET_MONTH,
        "force_reprocess": FORCE_REPROCESS,
        "normalized_rows": len(df),
        "grain_counts": df["grain"].value_counts(dropna=False).to_dict(),
        "written": written,
        "created_at": datetime.now(KST).isoformat(),
    }

    meta_key = build_metadata_key(run_ts)

    upload_bytes(
        client,
        PARQUET_BUCKET,
        meta_key,
        json.dumps(metadata, ensure_ascii=False, indent=2).encode("utf-8"),
        "application/json",
    )

    print(f"uploaded metadata: s3://{PARQUET_BUCKET}/{meta_key}")

    if not written:
        print("no parquet written. all target files already exist and FORCE_REPROCESS=false")

    print("[NORMALIZE_SUCCESS] REB parquet normalize completed")


if __name__ == "__main__":
    main()
