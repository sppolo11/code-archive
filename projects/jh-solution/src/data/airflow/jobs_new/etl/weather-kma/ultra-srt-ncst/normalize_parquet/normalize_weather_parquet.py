import json
import os
from datetime import datetime
from zoneinfo import ZoneInfo

from pyspark.sql import SparkSession


KST = ZoneInfo("Asia/Seoul")

DATASET_NAME = os.getenv("DATASET_NAME", "ultra-srt-ncst")
MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "http://minio:9000")
MINIO_ACCESS_KEY = os.getenv("MINIO_ACCESS_KEY")
MINIO_SECRET_KEY = os.getenv("MINIO_SECRET_KEY")
RAW_BUCKET = os.getenv("RAW_BUCKET", "raw-data")
PARQUET_BUCKET = os.getenv("PARQUET_BUCKET", "parquet-data")

OBS_BASE_DATE = os.getenv("OBS_BASE_DATE") or os.getenv("BASE_DATE") or datetime.now(KST).strftime("%Y%m%d")
OBS_BASE_TIME = os.getenv("OBS_BASE_TIME") or os.getenv("BASE_TIME") or datetime.now(KST).strftime("%H00")
EXPECTED_LOCATION_COUNT = int(os.getenv("EXPECTED_LOCATION_COUNT", "4"))

INPUT_PATH = f"s3a://{RAW_BUCKET}/weather-kma/{DATASET_NAME}/base_date={OBS_BASE_DATE}/base_time={OBS_BASE_TIME}/*.json"
OUTPUT_PATH = f"s3a://{PARQUET_BUCKET}/weather-kma/{DATASET_NAME}/"

CATEGORY_MAP = {
    "T1H": "temp",
    "REH": "humidity",
    "RN1": "rainfall_1h",
    "PTY": "precip_type",
    "WSD": "wind_speed",
    "VEC": "wind_direction",
    "UUU": "wind_u",
    "VVV": "wind_v",
}


def create_spark():
    return (
        SparkSession.builder
        .appName("kma-weather-normalize")
        .config("spark.hadoop.fs.s3a.endpoint", MINIO_ENDPOINT)
        .config("spark.hadoop.fs.s3a.access.key", MINIO_ACCESS_KEY)
        .config("spark.hadoop.fs.s3a.secret.key", MINIO_SECRET_KEY)
        .config("spark.hadoop.fs.s3a.path.style.access", "true")
        .config("spark.hadoop.fs.s3a.connection.ssl.enabled", "false")
        .config("spark.hadoop.fs.s3a.impl", "org.apache.hadoop.fs.s3a.S3AFileSystem")
        .config("spark.hadoop.fs.s3a.aws.credentials.provider", "org.apache.hadoop.fs.s3a.SimpleAWSCredentialsProvider")
        .getOrCreate()
    )


def extract_items(data):
    items = data.get("response", {}).get("body", {}).get("items", {}).get("item", [])
    if isinstance(items, dict):
        return [items]
    return items or []


def parse_json_files(spark):
    rows = []
    files = spark.sparkContext.wholeTextFiles(INPUT_PATH).collect()

    if not files:
        raise RuntimeError(f"raw json not found: {INPUT_PATH}")

    for path, content in files:
        data = json.loads(content)
        meta = data.get("_meta", {})
        items = extract_items(data)

        if not items:
            raise RuntimeError(f"empty KMA items in raw file: {path}")

        row = {
            "location_code": meta.get("location_code"),
            "sido_nm": meta.get("sido_nm"),
            "sigungu_nm": meta.get("sigungu_nm"),
            "nx": int(meta.get("nx")),
            "ny": int(meta.get("ny")),
            "base_date": meta.get("base_date"),
            "base_time": meta.get("base_time"),
        }

        if row["base_date"] != OBS_BASE_DATE or row["base_time"] != OBS_BASE_TIME:
            raise RuntimeError(f"raw metadata time mismatch: path={path}, meta={row}")

        for item in items:
            target_col = CATEGORY_MAP.get(item.get("category"))
            if not target_col:
                continue
            value = item.get("obsrValue")
            try:
                value = float(value)
            except Exception:
                pass
            row[target_col] = value

        rows.append(row)

    location_codes = {row["location_code"] for row in rows}
    if len(location_codes) != EXPECTED_LOCATION_COUNT:
        raise RuntimeError(f"normalized location count mismatch: expected={EXPECTED_LOCATION_COUNT}, actual={len(location_codes)}, locations={sorted(location_codes)}")

    return spark.createDataFrame(rows)


def main():
    spark = create_spark()
    print(f"read raw json: {INPUT_PATH}")

    df = parse_json_files(spark)
    df.createOrReplaceTempView("weather_raw")

    normalized_df = spark.sql("""
        SELECT
            location_code,
            sido_nm,
            sigungu_nm,
            nx,
            ny,
            base_date,
            base_time,
            to_timestamp(
                concat(
                    substr(base_date, 1, 4), '-',
                    substr(base_date, 5, 2), '-',
                    substr(base_date, 7, 2), ' ',
                    substr(base_time, 1, 2), ':00:00'
                )
            ) AS msrmt_dt,
            temp,
            humidity,
            rainfall_1h,
            precip_type,
            wind_speed,
            wind_direction,
            wind_u,
            wind_v
        FROM weather_raw
    """)

    row_count = normalized_df.count()
    location_count = normalized_df.select("location_code").distinct().count()
    print(f"normalized row_count={row_count}, location_count={location_count}")

    if location_count != EXPECTED_LOCATION_COUNT:
        raise RuntimeError(f"parquet location count mismatch: expected={EXPECTED_LOCATION_COUNT}, actual={location_count}")

    normalized_df.printSchema()
    normalized_df.show(20, False)

    print(f"write parquet: {OUTPUT_PATH}")
    (
        normalized_df.write
        .mode("append")
        .partitionBy("base_date", "base_time", "location_code")
        .parquet(OUTPUT_PATH)
    )

    spark.stop()
    print("normalize weather parquet done")


if __name__ == "__main__":
    main()
