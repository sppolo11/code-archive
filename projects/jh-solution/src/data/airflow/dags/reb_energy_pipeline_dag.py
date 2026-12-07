from datetime import datetime, timedelta
from pathlib import Path

from airflow import DAG
from airflow.decorators import task
from airflow.models import Variable
from airflow.providers.docker.operators.docker import DockerOperator
from airflow.providers.postgres.operators.postgres import PostgresOperator
from airflow.hooks.base import BaseHook

from docker.types import Mount


SOURCE_NAME = "reb"

INPUT_DIR = f"/data/lake/raw/{SOURCE_NAME}/excel"
PROCESSED_DIR = f"/data/lake/processed/{SOURCE_NAME}/excel"
FAILED_DIR = f"/data/lake/failed/{SOURCE_NAME}/excel"


default_args = {
    "owner": "suwon-platform-reb",
    "depends_on_past": False,
    "retries": 1,
    "retry_delay": timedelta(minutes=1),
}


with DAG(
    dag_id="reb_energy_pipeline",
    description="REB excel -> normalized csv -> parquet -> timescale pipeline",
    start_date=datetime(2025, 1, 1),
    schedule="05 */1 * * *",
    catchup=False,
    default_args=default_args,
    tags=["reb", "energy", "pipeline"],
) as dag:

    minio_conn = BaseHook.get_connection("minio_conn")
    timescale_conn = BaseHook.get_connection("timescale_conn")

    # Airflow Connection extra에는 http://minio:9000 형태로 저장해도 되지만,
    # MinIO Python SDK는 endpoint에 scheme 없이 minio:9000 형태만 허용한다.
    minio_endpoint = (
        minio_conn.extra_dejson["endpoint_url"]
        .replace("http://", "")
        .replace("https://", "")
        .rstrip("/")
    )

    raw_bucket = Variable.get(
        "RAW_BUCKET",
        default_var="raw-data",
    )

    normalized_bucket = Variable.get(
        "NORMALIZED_BUCKET",
        default_var="normalized-data",
    )

    parquet_bucket = Variable.get(
        "PARQUET_BUCKET",
        default_var="parquet-data",
    )

    minio_env = {
        "MINIO_ENDPOINT": minio_endpoint,
        "MINIO_ACCESS_KEY": minio_conn.login,
        "MINIO_SECRET_KEY": minio_conn.password,
    }

    timescale_env = {
        "TIMESCALE_HOST": timescale_conn.host,
        "TIMESCALE_PORT": str(timescale_conn.port or 5432),
        "TIMESCALE_DB": timescale_conn.schema,
        "TIMESCALE_USER": timescale_conn.login,
        "TIMESCALE_PASSWORD": timescale_conn.password,
        "DB_SCHEMA": "ts",
    }

    reb_env = {
        **minio_env,
        "SOURCE_NAME": SOURCE_NAME,
        "NORMALIZED_BUCKET": normalized_bucket,
        "PARQUET_BUCKET": parquet_bucket,
    }

    docker_common_kwargs = {
        "api_version": "auto",
        "auto_remove": True,
        "docker_url": "unix://var/run/docker.sock",
        "network_mode": "suwon-net",
        "mount_tmp_dir": False,
    }


    @task
    def list_excel_jobs():
        input_dir = Path(INPUT_DIR)

        files = sorted([
            p for p in input_dir.iterdir()
            if p.is_file()
            and p.suffix.lower() == ".xlsx"
        ])

        if not files:
            return []

        return [
            {

                "environment": {
                    **minio_env,

                    "RAW_BUCKET": raw_bucket,
                    "NORMALIZED_BUCKET": normalized_bucket,

                    "SOURCE_NAME": SOURCE_NAME,
                    "FILE_TYPE": "xlsx",

                    "INPUT_DIR": INPUT_DIR,
                    "PROCESSED_DIR": PROCESSED_DIR,
                    "FAILED_DIR": FAILED_DIR,

                    "MANIFEST_LOCK_FILE": (
                        f"{PROCESSED_DIR}/processed_files.lock"
                    ),

                    "TARGET_FILE": file.name,
                }

            }
            for file in files
        ]

    extract_reb_raw = DockerOperator.partial(
        task_id="extract_reb_raw",
        image="reb-excel-ingest:0.1",
        **docker_common_kwargs,
        skip_on_exit_code=[99],
        pool="reb_ingest_pool",
        mounts=[
            Mount(
                source="/data/lake",
                target="/data/lake",
                type="bind",
            ),
        ],
    ).expand_kwargs(
        list_excel_jobs()
    )


    normalize_reb_parquet = DockerOperator(
        task_id="normalize_reb_parquet",
        image="reb-parquet-transform:0.1",
        **docker_common_kwargs,
        environment=reb_env,
    )


    load_reb_timescale = DockerOperator(
        task_id="load_reb_timescale",
        image="reb-timescale-load:0.1",
        **docker_common_kwargs,
        environment={
            **reb_env,
            **timescale_env,
            "SPARK_DRIVER_MEMORY": "1g",
            "SPARK_SQL_SHUFFLE_PARTITIONS": "2",
            "JDBC_BATCH_SIZE": "5000",
            "JDBC_NUM_PARTITIONS": "2",
        },
    )


    validate_reb_timescale = DockerOperator(
        task_id="validate_reb_timescale",
        image="reb-timescale-validate:0.1",
        **docker_common_kwargs,
        environment=timescale_env,
    )


#    validate_reb_timescale = PostgresOperator(
#        task_id="validate_reb_timescale",
#        postgres_conn_id="timescale_conn",
#        sql="""
#        SELECT COUNT(*) FROM ts_reb_bldg_engy_usqty;
#        """,
#    )

    extract_reb_raw >> normalize_reb_parquet >> load_reb_timescale >> validate_reb_timescale

