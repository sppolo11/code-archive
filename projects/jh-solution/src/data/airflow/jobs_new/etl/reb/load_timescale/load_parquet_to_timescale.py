import os
import psycopg2

from pyspark.sql import SparkSession
from pyspark.sql.functions import col, concat_ws, lit, lpad, to_timestamp, upper


MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "http://minio:9000")
MINIO_ACCESS_KEY = os.getenv("MINIO_ACCESS_KEY", "admin")
MINIO_SECRET_KEY = os.getenv("MINIO_SECRET_KEY", "admin")

SOURCE_NAME = os.getenv("SOURCE_NAME", "reb")
PARQUET_BUCKET = os.getenv("PARQUET_BUCKET", "parquet-data")

TIMESCALE_HOST = os.getenv("TIMESCALE_HOST", "tsdb")
TIMESCALE_PORT = os.getenv("TIMESCALE_PORT", "5432")
TIMESCALE_DB = os.getenv("TIMESCALE_DB", "cngp_ts")
TIMESCALE_USER = os.getenv("TIMESCALE_USER", "cngp")
TIMESCALE_PASSWORD = os.getenv("TIMESCALE_PASSWORD", "cngp")

DB_SCHEMA = os.getenv("DB_SCHEMA", "ts")

SPARK_DRIVER_MEMORY = os.getenv("SPARK_DRIVER_MEMORY", "1g")
SPARK_SQL_SHUFFLE_PARTITIONS = os.getenv("SPARK_SQL_SHUFFLE_PARTITIONS", "2")
JDBC_BATCH_SIZE = os.getenv("JDBC_BATCH_SIZE", "5000")
JDBC_NUM_PARTITIONS = os.getenv("JDBC_NUM_PARTITIONS", "2")

STG_BLDG_TABLE = f'{DB_SCHEMA}.stg_reb_bldg_energy_usage'
STG_BJDONG_TABLE = f'{DB_SCHEMA}.stg_reb_bjdong_energy_usage'

BLDG_INFO_TABLE = f'{DB_SCHEMA}.tb_reb_bldg_info'
BLDG_USAGE_TABLE = f'{DB_SCHEMA}.ts_reb_bldg_engy_usqty'

BJDONG_INFO_TABLE = f'{DB_SCHEMA}.tb_reb_bjdong_info'
BJDONG_USAGE_TABLE = f'{DB_SCHEMA}.ts_reb_bjdong_engy_usqty'

INPUT_PATH = f"s3a://{PARQUET_BUCKET}/{SOURCE_NAME}/energy/"


def create_spark() -> SparkSession:
    return (
        SparkSession.builder
        .appName("reb-parquet-to-timescale")
        .config("spark.driver.memory", SPARK_DRIVER_MEMORY)
        .config("spark.sql.shuffle.partitions", SPARK_SQL_SHUFFLE_PARTITIONS)
        .config("spark.default.parallelism", SPARK_SQL_SHUFFLE_PARTITIONS)
        .config("spark.hadoop.fs.s3a.endpoint", MINIO_ENDPOINT)
        .config("spark.hadoop.fs.s3a.access.key", MINIO_ACCESS_KEY)
        .config("spark.hadoop.fs.s3a.secret.key", MINIO_SECRET_KEY)
        .config("spark.hadoop.fs.s3a.path.style.access", "true")
        .config("spark.hadoop.fs.s3a.connection.ssl.enabled", "false")
        .config("spark.hadoop.fs.s3a.impl", "org.apache.hadoop.fs.s3a.S3AFileSystem")
        .config(
            "spark.hadoop.fs.s3a.aws.credentials.provider",
            "org.apache.hadoop.fs.s3a.SimpleAWSCredentialsProvider",
        )
        .config("spark.hadoop.fs.s3a.endpoint.region", "us-east-1")
        .getOrCreate()
    )


def get_conn():
    return psycopg2.connect(
        host=TIMESCALE_HOST,
        port=TIMESCALE_PORT,
        dbname=TIMESCALE_DB,
        user=TIMESCALE_USER,
        password=TIMESCALE_PASSWORD,
    )


def merge_bldg_staging_to_target():
    conn = get_conn()

    try:
        with conn:
            with conn.cursor() as cur:
                print("insert missing building info")

                cur.execute(f"""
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
                    SELECT DISTINCT
                        s.bldg_id,
                        s.sigungu_cd,
                        s.bjdong_cd,
                        s.sido_nm,
                        s.sigungu_nm,
                        s.bjdong_nm,
                        s.bun,
                        s.ji
                    FROM {STG_BLDG_TABLE} s
                    WHERE NOT EXISTS (
                        SELECT 1
                        FROM {BLDG_INFO_TABLE} b
                        WHERE
                            COALESCE(b.bldg_id, '') = COALESCE(s.bldg_id, '')
                            AND COALESCE(b.sigungu_cd, '') = COALESCE(s.sigungu_cd, '')
                            AND COALESCE(b.bjdong_cd, '') = COALESCE(s.bjdong_cd, '')
                            AND COALESCE(b.bun, '') = COALESCE(s.bun, '')
                            AND COALESCE(b.ji, '') = COALESCE(s.ji, '')
                    );
                """)

                print("insert building usage fact")

                cur.execute(f"""
                    INSERT INTO {BLDG_USAGE_TABLE} (
                        bldg_info_id,
                        bldg_id,
                        msrmt_dt,
                        engy_src_cd,
                        unit_nm,
                        msrmt_val
                    )
                    SELECT
                        b.id AS bldg_info_id,
                        s.bldg_id,
                        s.msrmt_dt,
                        s.engy_src_cd,
                        s.unit_nm,
                        s.msrmt_val
                    FROM {STG_BLDG_TABLE} s
                    JOIN {BLDG_INFO_TABLE} b
                      ON COALESCE(b.bldg_id, '') = COALESCE(s.bldg_id, '')
                     AND COALESCE(b.sigungu_cd, '') = COALESCE(s.sigungu_cd, '')
                     AND COALESCE(b.bjdong_cd, '') = COALESCE(s.bjdong_cd, '')
                     AND COALESCE(b.bun, '') = COALESCE(s.bun, '')
                     AND COALESCE(b.ji, '') = COALESCE(s.ji, '')
                    ON CONFLICT (
                        bldg_info_id,
                        engy_src_cd,
                        msrmt_dt
                    )
                    DO UPDATE SET
                        bldg_id = EXCLUDED.bldg_id,
                        unit_nm = EXCLUDED.unit_nm,
                        msrmt_val = EXCLUDED.msrmt_val,
                        reg_dt = now();
                """)

    finally:
        conn.close()


def merge_bjdong_staging_to_target():
    conn = get_conn()

    try:
        with conn:
            with conn.cursor() as cur:
                print("insert missing bjdong info")

                cur.execute(f"""
                    INSERT INTO {BJDONG_INFO_TABLE} (
                        sigungu_cd,
                        bjdong_cd,
                        sido_nm,
                        sigungu_nm,
                        bjdong_nm
                    )
                    SELECT DISTINCT
                        s.sigungu_cd,
                        s.bjdong_cd,
                        s.sido_nm,
                        s.sigungu_nm,
                        s.bjdong_nm
                    FROM {STG_BJDONG_TABLE} s
                    ON CONFLICT (
                        sigungu_cd,
                        bjdong_cd
                    )
                    DO UPDATE SET
                        sido_nm = EXCLUDED.sido_nm,
                        sigungu_nm = EXCLUDED.sigungu_nm,
                        bjdong_nm = EXCLUDED.bjdong_nm,
                        reg_dt = now();
                """)

                print("insert bjdong usage fact")

                cur.execute(f"""
                    INSERT INTO {BJDONG_USAGE_TABLE} (
                        bjdong_info_id,
                        msrmt_dt,
                        engy_src_cd,
                        unit_nm,
                        msrmt_val
                    )
                    SELECT
                        b.id AS bjdong_info_id,
                        s.msrmt_dt,
                        s.engy_src_cd,
                        s.unit_nm,
                        s.msrmt_val
                    FROM {STG_BJDONG_TABLE} s
                    JOIN {BJDONG_INFO_TABLE} b
                      ON b.sigungu_cd = s.sigungu_cd
                     AND b.bjdong_cd = s.bjdong_cd
                    ON CONFLICT (
                        bjdong_info_id,
                        engy_src_cd,
                        msrmt_dt
                    )
                    DO UPDATE SET
                        unit_nm = EXCLUDED.unit_nm,
                        msrmt_val = EXCLUDED.msrmt_val,
                        reg_dt = now();
                """)

    finally:
        conn.close()


def write_jdbc(df, table_name: str):
    jdbc_url = (
        f"jdbc:postgresql://"
        f"{TIMESCALE_HOST}:"
        f"{TIMESCALE_PORT}/"
        f"{TIMESCALE_DB}"
    )

    df = df.coalesce(int(JDBC_NUM_PARTITIONS))

    print(f"write staging table: {jdbc_url}, table={table_name}")
    print(f"jdbc write partitions: {df.rdd.getNumPartitions()}")

    (
        df.write
        .format("jdbc")
        .mode("overwrite")
        .option("url", jdbc_url)
        .option("dbtable", table_name)
        .option("user", TIMESCALE_USER)
        .option("password", TIMESCALE_PASSWORD)
        .option("driver", "org.postgresql.Driver")
        .option("batchsize", JDBC_BATCH_SIZE)
        .option("numPartitions", JDBC_NUM_PARTITIONS)
        .option("truncate", "true")
        .save()
    )


def main():
    spark = create_spark()

    print(f"read parquet from: {INPUT_PATH}")

    df = spark.read.parquet(INPUT_PATH)

    print("source schema")
    df.printSchema()

    if "sheet_name" not in df.columns:
        raise ValueError(
            "sheet_name column is required to split JIBUN/BJDONG sheets. "
            "Add normalized_df['sheet_name'] = sheet_name in ingest/normalize step."
        )

    base_df = (
        df
        .withColumn(
            "msrmt_dt",
            to_timestamp(
                concat_ws(
                    "-",
                    col("year").cast("string"),
                    lpad(col("month").cast("string"), 2, "0"),
                    lit("01 00:00:00"),
                )
            )
        )
        .select(
            col("sheet_name"),

            col("MGM_BLD_PK").alias("bldg_id"),

            col("SIGUNGU_CD").alias("sigungu_cd"),
            col("BJDONG_CD").alias("bjdong_cd"),

            col("SIDO_NM").alias("sido_nm"),
            col("SIGUNGU_NM").alias("sigungu_nm"),
            col("BJDONG_NM").alias("bjdong_nm"),

            col("BUN").alias("bun"),
            col("JI").alias("ji"),

            col("msrmt_dt"),

            col("energy_type").alias("engy_src_cd"),
            col("UNIT_NM").alias("unit_nm"),

            col("energy_use").cast("double").alias("msrmt_val"),
        )
    )

    bldg_df = (
        base_df
        .filter(~upper(col("sheet_name")).startswith("BJDONG"))
        .drop("sheet_name")
        .dropDuplicates([
            "bldg_id",
            "sigungu_cd",
            "bjdong_cd",
            "bun",
            "ji",
            "engy_src_cd",
            "msrmt_dt",
        ])
    )

    bjdong_df = (
        base_df
        .filter(upper(col("sheet_name")).startswith("BJDONG"))
        .select(
            "sigungu_cd",
            "bjdong_cd",
            "sido_nm",
            "sigungu_nm",
            "bjdong_nm",
            "msrmt_dt",
            "engy_src_cd",
            "unit_nm",
            "msrmt_val",
        )
        .dropDuplicates([
            "sigungu_cd",
            "bjdong_cd",
            "engy_src_cd",
            "msrmt_dt",
        ])
    )

    bldg_count = bldg_df.count()
    bjdong_count = bjdong_df.count()

    print(f"building detail rows: {bldg_count}")
    print(f"bjdong aggregate rows: {bjdong_count}")

    if bldg_count > 0:
        write_jdbc(bldg_df, STG_BLDG_TABLE)
        merge_bldg_staging_to_target()
    else:
        print("no building detail rows to load")

    if bjdong_count > 0:
        write_jdbc(bjdong_df, STG_BJDONG_TABLE)
        merge_bjdong_staging_to_target()
    else:
        print("no bjdong aggregate rows to load")

    print("parquet to timescale done")

    spark.stop()


if __name__ == "__main__":
    main()

