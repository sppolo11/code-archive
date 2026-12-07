from datetime import timedelta

import pendulum
from airflow import DAG
from airflow.hooks.base import BaseHook
from airflow.models import Variable
from airflow.providers.docker.operators.docker import DockerOperator


DAG_ID = "weather_kma_ultra_srt_ncst"
OWNER = "suwon-platform-weather"
DATASET_NAME = "ultra-srt-ncst"

DOCKER_NETWORK = "suwon-net"
DOCKER_URL = "unix://var/run/docker.sock"
KST = pendulum.timezone("Asia/Seoul")

DEFAULT_ARGS = {
    "owner": OWNER,
    "depends_on_past": False,
    "retries": 1,
    "retry_delay": timedelta(minutes=15),
}

DOCKER_COMMON_KWARGS = {
    "api_version": "auto",
    "auto_remove": True,
    "docker_url": DOCKER_URL,
    "network_mode": DOCKER_NETWORK,
    "mount_tmp_dir": False,
}

# 매시 정각 실행 시 직전 1시간 관측값을 수집한다.
# 예: 18:00 실행 -> OBS_BASE_DATE=20260528, OBS_BASE_TIME=1700
OBS_BASE_DATE_TEMPLATE = (
    "{{ (data_interval_end.in_timezone('Asia/Seoul') "
    "- macros.timedelta(hours=1)).strftime('%Y%m%d') }}"
)

OBS_BASE_TIME_TEMPLATE = (
    "{{ (data_interval_end.in_timezone('Asia/Seoul') "
    "- macros.timedelta(hours=1)).strftime('%H00') }}"
)


with DAG(
    dag_id=DAG_ID,
    description="KMA ultra short nowcast hourly previous-hour pipeline",
    start_date=pendulum.datetime(2025, 1, 1, tz=KST),
    schedule="0 * * * *",
    catchup=False,
    default_args=DEFAULT_ARGS,
    max_active_runs=1,
    tags=["weather", "kma", "ultra-srt-ncst", "pipeline"],
) as dag:
    minio_conn = BaseHook.get_connection("minio_conn")
    timescale_conn = BaseHook.get_connection("timescale_conn")

    minio_endpoint = (
        minio_conn.extra_dejson["endpoint_url"]
        .replace("http://", "")
        .replace("https://", "")
        .rstrip("/")
    )

    raw_bucket = Variable.get("RAW_BUCKET", default_var="raw-data")
    parquet_bucket = Variable.get("PARQUET_BUCKET", default_var="parquet-data")

    minio_env = {
        "MINIO_ENDPOINT": minio_endpoint,
        "MINIO_ACCESS_KEY": minio_conn.login,
        "MINIO_SECRET_KEY": minio_conn.password,
    }

    common_env = {
        **minio_env,
        "RAW_BUCKET": raw_bucket,
        "PARQUET_BUCKET": parquet_bucket,
        "DATASET_NAME": DATASET_NAME,

        # 기존 job 호환용 이름. 의미는 실행 시간이 아니라 관측 대상 시간이다.
        "BASE_DATE": OBS_BASE_DATE_TEMPLATE,
        "BASE_TIME": OBS_BASE_TIME_TEMPLATE,

        # 신규 명확한 이름. job 내부에서는 가능하면 이 값을 우선 사용한다.
        "OBS_BASE_DATE": OBS_BASE_DATE_TEMPLATE,
        "OBS_BASE_TIME": OBS_BASE_TIME_TEMPLATE,

        "TZ": "Asia/Seoul",
    }

    timescale_env = {
        "TIMESCALE_HOST": timescale_conn.host,
        "TIMESCALE_PORT": str(timescale_conn.port or 5432),
        "TIMESCALE_DB": timescale_conn.schema,
        "TIMESCALE_USER": timescale_conn.login,
        "TIMESCALE_PASSWORD": timescale_conn.password,
        "DB_SCHEMA": "ts",
    }

    extract_weather_raw = DockerOperator(
        task_id="extract_weather_raw",
        image="weather-kma-ultra-srt-ncst-extract-raw:0.1",
        environment={
            **common_env,
            "KMA_API_KEY": Variable.get("KMA_API_KEY"),
            "EXPECTED_LOCATION_COUNT": "4",
        },
        **DOCKER_COMMON_KWARGS,
    )

    normalize_weather_parquet = DockerOperator(
        task_id="normalize_weather_parquet",
        image="weather-kma-ultra-srt-ncst-normalize-parquet:0.1",
        environment={
            **common_env,
            "EXPECTED_LOCATION_COUNT": "4",
        },
        **DOCKER_COMMON_KWARGS,
    )

    load_weather_timescale = DockerOperator(
        task_id="load_weather_timescale",
        image="weather-kma-ultra-srt-ncst-load-timescale:0.1",
        environment={
            **common_env,
            **timescale_env,
            "EXPECTED_LOCATION_COUNT": "4",
        },
        **DOCKER_COMMON_KWARGS,
    )

    validate_weather_timescale = DockerOperator(
        task_id="validate_weather_timescale",
        image="weather-kma-ultra-srt-ncst-validate-timescale:0.1",
        environment={
            **common_env,
            **timescale_env,
            "EXPECTED_LOCATION_COUNT": "4",
            "MAX_NULL_RATIO": "0.05",
        },
        **DOCKER_COMMON_KWARGS,
    )

    (
        extract_weather_raw
        >> normalize_weather_parquet
        >> load_weather_timescale
        >> validate_weather_timescale
    )
