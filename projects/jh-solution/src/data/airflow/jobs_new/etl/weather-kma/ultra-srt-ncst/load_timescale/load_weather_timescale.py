import os
from datetime import datetime
from zoneinfo import ZoneInfo

import psycopg2
from pyspark.sql import SparkSession


KST = ZoneInfo("Asia/Seoul")

OBS_BASE_DATE = os.getenv("OBS_BASE_DATE") or os.getenv("BASE_DATE") or datetime.now(KST).strftime("%Y%m%d")
OBS_BASE_TIME = os.getenv("OBS_BASE_TIME") or os.getenv("BASE_TIME") or datetime.now(KST).strftime("%H00")
EXPECTED_LOCATION_COUNT = int(os.getenv("EXPECTED_LOCATION_COUNT", "4"))

MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "http://minio:9000")
MINIO_ACCESS_KEY = os.getenv("MINIO_ACCESS_KEY")
MINIO_SECRET_KEY = os.getenv("MINIO_SECRET_KEY")
PARQUET_BUCKET = os.getenv("PARQUET_BUCKET", "parquet-data")

TIMESCALE_HOST = os.getenv("TIMESCALE_HOST", "cngp_tsdb-test")
TIMESCALE_PORT = os.getenv("TIMESCALE_PORT", "5432")
TIMESCALE_DB = os.getenv("TIMESCALE_DB", "cngp_ts")
TIMESCALE_USER = os.getenv("TIMESCALE_USER", "cngp")
TIMESCALE_PASSWORD = os.getenv("TIMESCALE_PASSWORD", "cngp")
DB_SCHEMA = os.getenv("DB_SCHEMA", "ts")

DATASET_NAME = os.getenv("DATASET_NAME", "ultra-srt-ncst")
INPUT_PATH = f"s3a://{PARQUET_BUCKET}/weather-kma/{DATASET_NAME}/base_date={OBS_BASE_DATE}/base_time={OBS_BASE_TIME}/"

LOCATION_TABLE = f"{DB_SCHEMA}.tb_weather_location"
STG_TABLE = f"{DB_SCHEMA}.stg_weather_kma_ultra_srt_ncst"
WEATHER_TABLE = f"{DB_SCHEMA}.ts_weather_kma_ultra_srt_ncst"


def create_spark():
    return (
        SparkSession.builder
        .appName("kma-weather-to-timescale")
        .config("spark.hadoop.fs.s3a.endpoint", MINIO_ENDPOINT)
        .config("spark.hadoop.fs.s3a.access.key", MINIO_ACCESS_KEY)
        .config("spark.hadoop.fs.s3a.secret.key", MINIO_SECRET_KEY)
        .config("spark.hadoop.fs.s3a.path.style.access", "true")
        .config("spark.hadoop.fs.s3a.connection.ssl.enabled", "false")
        .config("spark.hadoop.fs.s3a.impl", "org.apache.hadoop.fs.s3a.S3AFileSystem")
        .config("spark.hadoop.fs.s3a.aws.credentials.provider", "org.apache.hadoop.fs.s3a.SimpleAWSCredentialsProvider")
        .getOrCreate()
    )


def conn():
    return psycopg2.connect(
        host=TIMESCALE_HOST,
        port=TIMESCALE_PORT,
        dbname=TIMESCALE_DB,
        user=TIMESCALE_USER,
        password=TIMESCALE_PASSWORD,
    )


def target_dt_naive() -> datetime:
    return datetime.strptime(f"{OBS_BASE_DATE}{OBS_BASE_TIME}", "%Y%m%d%H%M")


def merge_and_check():
    target_dt = target_dt_naive()

    with conn() as connection:
        with connection.cursor() as cur:
            print("check staging rows")
            cur.execute(f"SELECT COUNT(*), COUNT(DISTINCT location_code) FROM {STG_TABLE}")
            stg_row_count, stg_location_count = cur.fetchone()
            print(f"stg_row_count={stg_row_count}, stg_location_count={stg_location_count}")

            if stg_location_count != EXPECTED_LOCATION_COUNT:
                raise RuntimeError(
                    f"staging location count mismatch: expected={EXPECTED_LOCATION_COUNT}, actual={stg_location_count}"
                )

            print("merge weather location")
            cur.execute(f"""
                INSERT INTO {LOCATION_TABLE} (
                    location_code,
                    sido_nm,
                    sigungu_nm,
                    nx,
                    ny
                )
                SELECT DISTINCT
                    location_code,
                    sido_nm,
                    sigungu_nm,
                    nx,
                    ny
                FROM {STG_TABLE}
                ON CONFLICT (location_code)
                DO UPDATE SET
                    sido_nm = EXCLUDED.sido_nm,
                    sigungu_nm = EXCLUDED.sigungu_nm,
                    nx = EXCLUDED.nx,
                    ny = EXCLUDED.ny,
                    reg_dt = now();
            """)

            print("merge weather observation")
            cur.execute(f"""
                INSERT INTO {WEATHER_TABLE} (
                    weather_location_id,
                    msrmt_dt,
                    temp,
                    humidity,
                    rainfall_1h,
                    precip_type,
                    wind_speed,
                    wind_direction,
                    wind_u,
                    wind_v
                )
                SELECT
                    l.id AS weather_location_id,
                    s.msrmt_dt,
                    s.temp,
                    s.humidity,
                    s.rainfall_1h,
                    s.precip_type,
                    s.wind_speed,
                    s.wind_direction,
                    s.wind_u,
                    s.wind_v
                FROM {STG_TABLE} s
                JOIN {LOCATION_TABLE} l
                  ON l.location_code = s.location_code
                ON CONFLICT (weather_location_id, msrmt_dt)
                DO UPDATE SET
                    temp = EXCLUDED.temp,
                    humidity = EXCLUDED.humidity,
                    rainfall_1h = EXCLUDED.rainfall_1h,
                    precip_type = EXCLUDED.precip_type,
                    wind_speed = EXCLUDED.wind_speed,
                    wind_direction = EXCLUDED.wind_direction,
                    wind_u = EXCLUDED.wind_u,
                    wind_v = EXCLUDED.wind_v,
                    reg_dt = now();
            """)

            print("check loaded rows")
            cur.execute(
                f"""
                SELECT COUNT(*), COUNT(DISTINCT weather_location_id)
                FROM {WEATHER_TABLE}
                WHERE msrmt_dt = %s
                """,
                (target_dt,),
            )
            loaded_row_count, loaded_location_count = cur.fetchone()
            print(f"loaded_row_count={loaded_row_count}, loaded_location_count={loaded_location_count}, target_dt={target_dt}")

            if loaded_location_count != EXPECTED_LOCATION_COUNT:
                raise RuntimeError(
                    f"loaded location count mismatch: expected={EXPECTED_LOCATION_COUNT}, actual={loaded_location_count}, target_dt={target_dt}"
                )


def main():
    spark = create_spark()
    print(f"read parquet: {INPUT_PATH}")

    df = spark.read.parquet(INPUT_PATH)
    df = df.dropDuplicates(["location_code", "msrmt_dt"])

    row_count = df.count()
    location_count = df.select("location_code").distinct().count()
    print(f"parquet row_count={row_count}, location_count={location_count}")

    if location_count != EXPECTED_LOCATION_COUNT:
        raise RuntimeError(f"parquet location count mismatch: expected={EXPECTED_LOCATION_COUNT}, actual={location_count}")

    jdbc_url = f"jdbc:postgresql://{TIMESCALE_HOST}:{TIMESCALE_PORT}/{TIMESCALE_DB}"

    print(f"write staging: {STG_TABLE}")
    (
        df.write
        .format("jdbc")
        .mode("overwrite")
        .option("url", jdbc_url)
        .option("dbtable", STG_TABLE)
        .option("user", TIMESCALE_USER)
        .option("password", TIMESCALE_PASSWORD)
        .option("driver", "org.postgresql.Driver")
        .save()
    )

    merge_and_check()
    spark.stop()
    print("weather load done")


if __name__ == "__main__":
    main()
