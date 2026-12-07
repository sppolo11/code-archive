import io
import os
from datetime import datetime

import pandas as pd
import psycopg2
from minio import Minio
from psycopg2.extras import execute_values


MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "minio:9000").replace("http://", "").replace("https://", "")
MINIO_SECURE = os.getenv("MINIO_SECURE", "false").lower() == "true"
MINIO_ACCESS_KEY = os.getenv("MINIO_ACCESS_KEY", "admin")
MINIO_SECRET_KEY = os.getenv("MINIO_SECRET_KEY", "admin")

PARQUET_BUCKET = os.getenv("PARQUET_BUCKET", "parquet-data")
SOURCE_NAME = os.getenv("SOURCE_NAME", "reb")
PARQUET_PREFIX = os.getenv("PARQUET_PREFIX", f"{SOURCE_NAME}/energy/")
TARGET_YEAR = os.getenv("TARGET_YEAR")
TARGET_MONTH = os.getenv("TARGET_MONTH")

TIMESCALE_HOST = os.getenv("TIMESCALE_HOST", "tsdb")
TIMESCALE_PORT = int(os.getenv("TIMESCALE_PORT", "5432"))
TIMESCALE_DB = os.getenv("TIMESCALE_DB", "cngp_ts")
TIMESCALE_USER = os.getenv("TIMESCALE_USER", "cngp")
TIMESCALE_PASSWORD = os.getenv("TIMESCALE_PASSWORD", "cngp")
DB_SCHEMA = os.getenv("DB_SCHEMA", "ts")

BLDG_INFO_TABLE = f"{DB_SCHEMA}.tb_reb_bldg_info"
BJDONG_INFO_TABLE = f"{DB_SCHEMA}.tb_reb_bjdong_info"
BLDG_USAGE_TABLE = f"{DB_SCHEMA}.ts_reb_bldg_engy_usqty"
BJDONG_USAGE_TABLE = f"{DB_SCHEMA}.ts_reb_bjdong_engy_usqty"

BATCH_SIZE = int(os.getenv("DB_BATCH_SIZE", "5000"))


NULL_LIKE_VALUES = {
    "",
    " ",
    "-",
    "--",
    "nan",
    "NaN",
    "None",
    "null",
    "NULL",
}


def get_client() -> Minio:
    return Minio(
        MINIO_ENDPOINT,
        access_key=MINIO_ACCESS_KEY,
        secret_key=MINIO_SECRET_KEY,
        secure=MINIO_SECURE,
    )


def get_conn():
    return psycopg2.connect(
        host=TIMESCALE_HOST,
        port=TIMESCALE_PORT,
        dbname=TIMESCALE_DB,
        user=TIMESCALE_USER,
        password=TIMESCALE_PASSWORD,
    )


def list_parquet_keys(client: Minio) -> list[str]:
    prefix = PARQUET_PREFIX

    if TARGET_YEAR and TARGET_MONTH:
        prefix = f"{SOURCE_NAME}/energy/year={TARGET_YEAR}/month={str(TARGET_MONTH).zfill(2)}/"

    print(f"list parquet: s3://{PARQUET_BUCKET}/{prefix}")

    keys = [
        obj.object_name
        for obj in client.list_objects(PARQUET_BUCKET, prefix=prefix, recursive=True)
        if obj.object_name.endswith(".parquet")
    ]

    if not keys:
        raise RuntimeError(f"no parquet files found: s3://{PARQUET_BUCKET}/{prefix}")

    return sorted(keys)


def read_parquet_objects(client: Minio, keys: list[str]) -> pd.DataFrame:
    frames = []

    for key in keys:
        print(f"read parquet: s3://{PARQUET_BUCKET}/{key}")

        obj = client.get_object(PARQUET_BUCKET, key)

        try:
            frames.append(pd.read_parquet(io.BytesIO(obj.read())))
        finally:
            obj.close()
            obj.release_conn()

    if not frames:
        raise RuntimeError("no parquet frames")

    return pd.concat(frames, ignore_index=True)


def clean_str(value):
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


def to_msrmt_dt(year, month):
    return datetime(int(year), int(month), 1, 0, 0, 0)


def dataframe_to_records(df: pd.DataFrame, cols: list[str]) -> list[tuple]:
    cleaned = df[cols].copy()
    cleaned = cleaned.where(pd.notna(cleaned), None)
    return [tuple(row) for row in cleaned.to_numpy()]


def prepare_base(df: pd.DataFrame) -> pd.DataFrame:
    required = ["year", "month", "energy_type", "energy_use", "grain"]
    missing = [c for c in required if c not in df.columns]

    if missing:
        raise ValueError(f"missing columns in parquet: {missing}")

    str_cols = [
        "MGM_BLD_PK",
        "SIGUNGU_CD",
        "BJDONG_CD",
        "SIDO_NM",
        "SIGUNGU_NM",
        "BJDONG_NM",
        "BUN",
        "JI",
        "UNIT_NM",
        "energy_type",
        "grain",
    ]

    for col in str_cols:
        if col in df.columns:
            df[col] = df[col].map(clean_str)

    df["year"] = df["year"].astype(str).str.strip()
    df["month"] = df["month"].astype(str).str.strip().str.zfill(2)

    df["msrmt_dt"] = [
        to_msrmt_dt(y, m)
        for y, m in zip(df["year"], df["month"])
    ]

    df["msrmt_val"] = df["energy_use"].map(clean_number)

    before = len(df)
    df = df[df["grain"].isin(["building", "bjdong"])].copy()
    after = len(df)

    if before != after:
        print(f"drop invalid grain rows={before - after}")

    print(f"null msrmt_val rows={df['msrmt_val'].isna().sum()}")

    return df


def insert_bldg(conn, df: pd.DataFrame) -> int:
    bldg_df = df[df["grain"] == "building"].copy()

    if bldg_df.empty:
        return 0

    bldg_df = bldg_df.rename(
        columns={
            "MGM_BLD_PK": "bldg_id",
            "SIGUNGU_CD": "sigungu_cd",
            "BJDONG_CD": "bjdong_cd",
            "SIDO_NM": "sido_nm",
            "SIGUNGU_NM": "sigungu_nm",
            "BJDONG_NM": "bjdong_nm",
            "BUN": "bun",
            "JI": "ji",
            "energy_type": "engy_src_cd",
            "UNIT_NM": "unit_nm",
        }
    )

    master_cols = [
        "bldg_id",
        "sigungu_cd",
        "bjdong_cd",
        "sido_nm",
        "sigungu_nm",
        "bjdong_nm",
        "bun",
        "ji",
    ]

    usage_cols = [
        "bldg_id",
        "sigungu_cd",
        "bjdong_cd",
        "bun",
        "ji",
        "msrmt_dt",
        "engy_src_cd",
        "unit_nm",
        "msrmt_val",
    ]

    master_rows = dataframe_to_records(
        bldg_df[master_cols].drop_duplicates(),
        master_cols,
    )

    usage_rows = dataframe_to_records(
        bldg_df,
        usage_cols,
    )

    with conn.cursor() as cur:
        if master_rows:
            execute_values(
                cur,
                f"""
                WITH src (
                    bldg_id,
                    sigungu_cd,
                    bjdong_cd,
                    sido_nm,
                    sigungu_nm,
                    bjdong_nm,
                    bun,
                    ji
                ) AS (VALUES %s)
                INSERT INTO {BLDG_INFO_TABLE} (
                    bldg_id,
                    sigungu_cd,
                    bjdong_cd,
                    sido_nm,
                    sigungu_nm,
                    bjdong_nm,
                    bun,
                    ji
                )
                SELECT
                    s.bldg_id,
                    s.sigungu_cd,
                    s.bjdong_cd,
                    s.sido_nm,
                    s.sigungu_nm,
                    s.bjdong_nm,
                    s.bun,
                    s.ji
                FROM src s
                WHERE NOT EXISTS (
                    SELECT 1
                    FROM {BLDG_INFO_TABLE} b
                    WHERE COALESCE(b.bldg_id, '') = COALESCE(s.bldg_id, '')
                      AND COALESCE(b.sigungu_cd, '') = COALESCE(s.sigungu_cd, '')
                      AND COALESCE(b.bjdong_cd, '') = COALESCE(s.bjdong_cd, '')
                      AND COALESCE(b.bun, '') = COALESCE(s.bun, '')
                      AND COALESCE(b.ji, '') = COALESCE(s.ji, '')
                )
                """,
                master_rows,
                page_size=BATCH_SIZE,
            )

        if usage_rows:
            execute_values(
                cur,
                f"""
                WITH src (
                    bldg_id,
                    sigungu_cd,
                    bjdong_cd,
                    bun,
                    ji,
                    msrmt_dt,
                    engy_src_cd,
                    unit_nm,
                    msrmt_val
                ) AS (VALUES %s)
                INSERT INTO {BLDG_USAGE_TABLE} (
                    bldg_info_id,
                    bldg_id,
                    msrmt_dt,
                    engy_src_cd,
                    unit_nm,
                    msrmt_val
                )
                SELECT
                    b.id,
                    s.bldg_id,
                    s.msrmt_dt::timestamptz,
                    s.engy_src_cd,
                    s.unit_nm,
                    s.msrmt_val::double precision
                FROM src s
                JOIN {BLDG_INFO_TABLE} b
                  ON COALESCE(b.bldg_id, '') = COALESCE(s.bldg_id, '')
                 AND COALESCE(b.sigungu_cd, '') = COALESCE(s.sigungu_cd, '')
                 AND COALESCE(b.bjdong_cd, '') = COALESCE(s.bjdong_cd, '')
                 AND COALESCE(b.bun, '') = COALESCE(s.bun, '')
                 AND COALESCE(b.ji, '') = COALESCE(s.ji, '')
                WHERE s.engy_src_cd IS NOT NULL
                  AND s.msrmt_dt IS NOT NULL
                ON CONFLICT (bldg_info_id, engy_src_cd, msrmt_dt)
                DO UPDATE SET
                    bldg_id = EXCLUDED.bldg_id,
                    unit_nm = EXCLUDED.unit_nm,
                    msrmt_val = EXCLUDED.msrmt_val,
                    reg_dt = now()
                """,
                usage_rows,
                page_size=BATCH_SIZE,
            )

    return len(usage_rows)


def insert_bjdong(conn, df: pd.DataFrame) -> int:
    bjdong_df = df[df["grain"] == "bjdong"].copy()

    if bjdong_df.empty:
        return 0

    bjdong_df = bjdong_df.rename(
        columns={
            "SIGUNGU_CD": "sigungu_cd",
            "BJDONG_CD": "bjdong_cd",
            "SIDO_NM": "sido_nm",
            "SIGUNGU_NM": "sigungu_nm",
            "BJDONG_NM": "bjdong_nm",
            "energy_type": "engy_src_cd",
            "UNIT_NM": "unit_nm",
        }
    )

    master_cols = [
        "sigungu_cd",
        "bjdong_cd",
        "sido_nm",
        "sigungu_nm",
        "bjdong_nm",
    ]

    usage_cols = [
        "sigungu_cd",
        "bjdong_cd",
        "msrmt_dt",
        "engy_src_cd",
        "unit_nm",
        "msrmt_val",
    ]

    master_rows = dataframe_to_records(
        bjdong_df[master_cols].drop_duplicates(),
        master_cols,
    )

    usage_rows = dataframe_to_records(
        bjdong_df,
        usage_cols,
    )

    with conn.cursor() as cur:
        if master_rows:
            execute_values(
                cur,
                f"""
                INSERT INTO {BJDONG_INFO_TABLE} (
                    sigungu_cd,
                    bjdong_cd,
                    sido_nm,
                    sigungu_nm,
                    bjdong_nm
                )
                VALUES %s
                ON CONFLICT (sigungu_cd, bjdong_cd)
                DO UPDATE SET
                    sido_nm = EXCLUDED.sido_nm,
                    sigungu_nm = EXCLUDED.sigungu_nm,
                    bjdong_nm = EXCLUDED.bjdong_nm,
                    reg_dt = now()
                """,
                master_rows,
                page_size=BATCH_SIZE,
            )

        if usage_rows:
            execute_values(
                cur,
                f"""
                WITH src (
                    sigungu_cd,
                    bjdong_cd,
                    msrmt_dt,
                    engy_src_cd,
                    unit_nm,
                    msrmt_val
                ) AS (VALUES %s)
                INSERT INTO {BJDONG_USAGE_TABLE} (
                    bjdong_info_id,
                    msrmt_dt,
                    engy_src_cd,
                    unit_nm,
                    msrmt_val
                )
                SELECT
                    b.id,
                    s.msrmt_dt::timestamptz,
                    s.engy_src_cd,
                    s.unit_nm,
                    s.msrmt_val::double precision
                FROM src s
                JOIN {BJDONG_INFO_TABLE} b
                  ON b.sigungu_cd = s.sigungu_cd
                 AND b.bjdong_cd = s.bjdong_cd
                WHERE s.engy_src_cd IS NOT NULL
                  AND s.msrmt_dt IS NOT NULL
                ON CONFLICT (bjdong_info_id, engy_src_cd, msrmt_dt)
                DO UPDATE SET
                    unit_nm = EXCLUDED.unit_nm,
                    msrmt_val = EXCLUDED.msrmt_val,
                    reg_dt = now()
                """,
                usage_rows,
                page_size=BATCH_SIZE,
            )

    return len(usage_rows)


def main() -> None:
    client = get_client()
    keys = list_parquet_keys(client)

    df = read_parquet_objects(client, keys)
    df = prepare_base(df)

    print(f"total parquet rows={len(df)}")
    print(f"grain counts={df['grain'].value_counts(dropna=False).to_dict()}")

    with get_conn() as conn:
        bldg_rows = insert_bldg(conn, df)
        bjdong_rows = insert_bjdong(conn, df)
        conn.commit()

    print(f"loaded building rows={bldg_rows}")
    print(f"loaded bjdong rows={bjdong_rows}")

    if bldg_rows == 0 and bjdong_rows == 0:
        raise RuntimeError("no rows loaded to TimescaleDB")

    print("[LOAD_SUCCESS] REB Timescale load completed")


if __name__ == "__main__":
    main()
