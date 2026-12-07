import os

from pyspark.sql import SparkSession
from pyspark.sql.functions import col, lpad


MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "http://minio:9000")
MINIO_ACCESS_KEY = os.getenv("MINIO_ACCESS_KEY", "admin")
MINIO_SECRET_KEY = os.getenv("MINIO_SECRET_KEY", "jhsolution")

SOURCE_NAME = os.getenv("SOURCE_NAME", "reb")
NORMALIZED_BUCKET = os.getenv("NORMALIZED_BUCKET", "normalized-data")
PARQUET_BUCKET = os.getenv("PARQUET_BUCKET", "parquet-data")

INPUT_PATH = f"s3a://{NORMALIZED_BUCKET}/source={SOURCE_NAME}/"
OUTPUT_PATH = f"s3a://{PARQUET_BUCKET}/source={SOURCE_NAME}/"


def create_spark() -> SparkSession:
    return (
        SparkSession.builder
        .appName("reb-normalized-to-parquet")
        .config("spark.hadoop.fs.s3a.endpoint", MINIO_ENDPOINT)
        .config("spark.hadoop.fs.s3a.access.key", MINIO_ACCESS_KEY)
        .config("spark.hadoop.fs.s3a.secret.key", MINIO_SECRET_KEY)
        .config("spark.hadoop.fs.s3a.path.style.access", "true")
        .config("spark.hadoop.fs.s3a.connection.ssl.enabled", "false")
        .config("spark.hadoop.fs.s3a.impl", "org.apache.hadoop.fs.s3a.S3AFileSystem")
        .config("spark.hadoop.fs.s3a.aws.credentials.provider", "org.apache.hadoop.fs.s3a.SimpleAWSCredentialsProvider")
        .config("spark.hadoop.fs.s3a.endpoint.region", "us-east-1")
        .getOrCreate()
    )


def main():
    spark = create_spark()

    print(f"read from: {INPUT_PATH}")

    df = (
        spark.read
        .option("header", "true")
        .option("encoding", "UTF-8")
        .csv(INPUT_PATH)
    )


    df = (
        df
        .withColumn("year", col("year").cast("string"))
        .withColumn(
            "month",
            lpad(col("month").cast("string"), 2, "0")
        )
        .withColumn("energy_use", col("energy_use").cast("double"))
    )


    print(f"write to: {OUTPUT_PATH}")

    (
        df.write
        .mode("overwrite")
        .partitionBy("year", "month")
        .parquet(OUTPUT_PATH)
    )

    print("normalized csv to parquet done")

    spark.stop()


if __name__ == "__main__":
    main()
