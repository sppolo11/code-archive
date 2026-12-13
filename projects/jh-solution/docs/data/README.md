# Airflow 기반 ETL Pipeline (PoC)

## 1. 개요

건물 에너지 사용량 데이터와 기상청 API 데이터를 수집하고, 데이터 변환 및 DB 적재 과정을 자동화하기 위해 Apache Airflow 기반의 ETL 파이프라인을 PoC 형태로 구성했다.

데이터 수집, 변환, 적재 및 검증 작업을 Python으로 작성하고, 각 작업을 Docker 이미지로 구성하여 Airflow DAG에서 실행하도록 했다.

### 1.1 사용 기술

| 구분 | 기술 |
| --- | --- |
| 파이프라인 관리 | Apache Airflow 2.9.3 |
| 데이터 수집 및 처리 | Python, Pandas, PySpark |
| Object Storage | MinIO |
| 데이터 저장 형식 | JSON, CSV, Parquet |
| 데이터베이스 | TimescaleDB |
| Airflow Metadata DB | PostgreSQL 15 |
| 실행 환경 | Docker, Docker Compose |

## 2. 아키텍처

```mermaid
flowchart TD
    Excel[건물 에너지 사용량 Excel]
    API[기상청 초단기실황 API]

    subgraph Airflow
        Scheduler[Airflow Scheduler]
        REB[Energy Pipeline DAG]
        Weather[Weather Pipeline DAG]

        Scheduler --> REB
        Scheduler --> Weather
    end

    Excel --> REB
    API --> Weather

    REB --> Extract1[Excel Ingest]
    Weather --> Extract2[API Extract]

    Extract1 --> Raw
    Extract1 --> Normalized
    Extract2 --> Raw

    subgraph MinIO
        Raw[Raw Data]
        Normalized[Normalized CSV]
        Parquet[Parquet Data]
    end

    Normalized --> Transform1[PySpark Transform]
    Raw --> Transform2[PySpark Transform]

    Transform1 --> Parquet
    Transform2 --> Parquet

    Parquet --> Load[TimescaleDB Load]
    Load --> DB[(TimescaleDB)]
    DB --> Validate[Data Validation]
```

## 3. Airflow 구성

### 3.1 실행 환경

Docker Compose를 이용하여 Airflow 실행 환경을 구성했다.

| 구성 요소 | 역할 |
| --- | --- |
| PostgreSQL | Airflow Metadata 저장 |
| Airflow Init | Metadata DB 초기화 및 관리자 계정 생성 |
| Airflow Webserver | DAG 및 Task 실행 상태 확인 |
| Airflow Scheduler | DAG 스케줄링 및 Task 실행 |

PoC 환경에서는 LocalExecutor를 사용했으며, 동시 실행되는 Task 수를 제한했다.

| 설정 | 값 |
| --- | --- |
| Executor | LocalExecutor |
| Parallelism | 4 |
| Max Active Tasks per DAG | 2 |
| Max Active Runs per DAG | 1 |
| Timezone | Asia/Seoul |

### 3.2 DockerOperator 기반 ETL 작업 실행

데이터 수집, 변환, 적재 및 검증에 필요한 Python 코드와 라이브러리를 작업별 Docker 이미지로 구성했다.

Airflow 컨테이너에 Docker Socket을 마운트하고, DockerOperator를 이용하여 각 Task 실행 시 해당 Docker 컨테이너를 생성하도록 했다.

```python
docker_common_kwargs = {
    "api_version": "auto",
    "auto_remove": True,
    "docker_url": "unix://var/run/docker.sock",
    "network_mode": "<DOCKER_NETWORK>",
    "mount_tmp_dir": False,
}
```

ETL 작업에 필요한 MinIO 및 TimescaleDB 접속 정보는 Airflow Connection에서 가져오고, Bucket 이름은 Airflow Variable을 통해 관리했다.

## 4. 건물 에너지 사용량 데이터 파이프라인

### 4.1 DAG 구성

건물 에너지 사용량이 포함된 Excel 파일을 수집하여 CSV 및 Parquet으로 변환한 후 TimescaleDB에 적재하도록 구성했다.

- DAG ID: `reb_energy_pipeline`
- 실행 주기: 매시간 5분
- Retry: 1회
- Retry Delay: 1분

```mermaid
flowchart LR
    A[Excel 파일 목록 조회]
    B[Excel 수집 및 CSV 변환]
    C[Parquet 변환]
    D[TimescaleDB 적재]
    E[데이터 검증]

    A --> B --> C --> D --> E
```

### 4.2 Dynamic Task Mapping

지정된 디렉터리에서 `.xlsx` 파일 목록을 조회하고, 파일 수에 따라 DockerOperator Task가 동적으로 생성되도록 구성했다.

```python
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
```

각 Task에 처리할 Excel 파일명을 환경변수로 전달하고, Airflow Pool을 지정하여 Excel 파일의 동시 처리 수를 관리하도록 구성했다.

### 4.3 Excel 데이터 수집 및 변환

Python과 Pandas를 이용하여 Excel 파일의 Sheet별 데이터를 읽고, 데이터 형식을 정리한 후 MinIO에 저장하도록 구현했다.

| 구분 | 처리 내용 |
| --- | --- |
| Raw Data | 원본 Excel 파일 저장 |
| Normalized Data | Sheet별 데이터 정리 및 CSV 변환 |
| Manifest | 파일 처리 상태 기록 |
| Processed | 처리 완료 파일 이동 |
| Failed | 처리 실패 파일 이동 및 오류 기록 |

동일한 파일의 중복 처리를 방지하기 위해 SHA-256 Checksum을 생성하고, Manifest에 파일 처리 상태를 기록하도록 했다.

여러 Task가 동시에 Manifest를 변경하는 것을 방지하기 위해 `fcntl.flock()`을 이용한 File Lock을 적용했다.

### 4.4 Parquet 변환

MinIO에 저장된 Normalized CSV를 PySpark로 읽어 Parquet으로 변환하도록 구성했다.

데이터는 연도와 월을 기준으로 Partition을 구분하여 저장했다.

```text
parquet-data/
└── source=reb/
    └── year=YYYY/
        └── month=MM/
            └── *.parquet
```

### 4.5 TimescaleDB 적재

PySpark를 이용하여 Parquet 데이터를 읽고, 건물별 및 법정동별 에너지 사용량 데이터를 구분하여 처리하도록 구성했다.

데이터 중복 제거 후 JDBC를 이용하여 Staging Table에 적재하고, PostgreSQL의 `ON CONFLICT` 구문을 이용하여 대상 테이블에 데이터를 반영하도록 했다.

## 5. 기상청 API 데이터 파이프라인

### 5.1 DAG 구성

기상청 초단기실황 API를 이용하여 지정된 4개 지점의 기상 관측 데이터를 수집하도록 구성했다.

- DAG ID: `weather_kma_ultra_srt_ncst`
- 실행 주기: 매시간 정각
- Retry: 1회
- Retry Delay: 15분

```mermaid
flowchart LR
    A[기상청 API 호출]
    B[Raw JSON 저장]
    C[Parquet 변환]
    D[TimescaleDB 적재]
    E[데이터 검증]

    A --> B --> C --> D --> E
```

### 5.2 관측 대상 시간 관리

Airflow의 data_interval_end를 기준으로 1시간 이전의 관측 데이터를 수집하도록 구성했다.

예를 들어 data_interval_end가 18시인 경우 17시 관측 데이터를 수집한다.

Airflow의 `data_interval_end`를 이용하여 관측 대상 날짜와 시간을 계산하고, 각 DockerOperator에 환경변수로 전달했다.

```python
OBS_BASE_DATE_TEMPLATE = (
    "{{ (data_interval_end.in_timezone('Asia/Seoul') "
    "- macros.timedelta(hours=1)).strftime('%Y%m%d') }}"
)

OBS_BASE_TIME_TEMPLATE = (
    "{{ (data_interval_end.in_timezone('Asia/Seoul') "
    "- macros.timedelta(hours=1)).strftime('%H00') }}"
)
```

각 Task에서 현재 시간을 개별적으로 계산하지 않고, 동일한 관측 대상 시간을 사용하도록 했다.

### 5.3 데이터 수집 및 Parquet 변환

Python을 이용하여 기상청 API를 호출하고, 응답 데이터를 JSON 형식으로 MinIO에 저장하도록 구성했다.

수집된 JSON 데이터는 PySpark를 이용하여 변환하고, 관측 날짜, 시간 및 지점 코드를 기준으로 Partition을 구분하여 Parquet으로 저장했다.

```text
parquet-data/
└── weather-kma/
    └── ultra-srt-ncst/
        └── base_date=YYYYMMDD/
            └── base_time=HHMM/
                └── location_code=LOCATION/
                    └── *.parquet
```

### 5.4 TimescaleDB 적재

관측 대상 날짜와 시간에 해당하는 Parquet 데이터만 읽도록 구성했다.

지점 코드와 관측 시간을 기준으로 중복 데이터를 제거하고, JDBC를 이용하여 Staging Table에 적재한 후 대상 테이블에 반영하도록 했다.

동일한 지점 및 관측 시간의 데이터가 다시 적재되는 경우 `ON CONFLICT` 구문을 이용하여 처리하도록 했다.

## 6. 데이터 검증

데이터 적재 이후 별도의 Validation Task를 실행하여 TimescaleDB에 적재된 데이터를 검증하도록 구성했다.

| 검증 항목 | 에너지 데이터 | 기상 데이터 |
| --- | --- | --- |
| 데이터 건수 확인 | O | O |
| 필수 컬럼 NULL 비율 확인 | O | O |
| 중복 데이터 확인 | O | O |
| 관측 지점 수 확인 | - | O |

기상 데이터는 수집 대상인 4개 지점의 데이터가 적재되었는지 확인하고, 필수 데이터의 NULL 비율이 5%를 초과하는 경우 검증에 실패하도록 구성했다.

## 7. 소스 코드

[Airflow 및 ETL Pipeline 소스 코드](../../src/data/airflow/)

```text
airflow/
├── docker-compose.yml
├── init.sh
├── dags/
│   ├── reb_energy_pipeline_dag.py
│   └── weather_kma_ultra_srt_ncst_dag.py
└── jobs/
    └── etl/
        ├── reb/
        └── weather-kma/
```

| 파일 및 디렉터리 | 설명 |
| --- | --- |
| [docker-compose.yml](../../src/data/airflow/docker-compose.yml) | Airflow 실행 환경 |
| [reb_energy_pipeline_dag.py](../../src/data/airflow/dags/reb_energy_pipeline_dag.py) | 건물 에너지 데이터 DAG |
| [weather_kma_ultra_srt_ncst_dag.py](../../src/data/airflow/dags/weather_kma_ultra_srt_ncst_dag.py) | 기상청 API 데이터 DAG |
| [reb](../../src/data/airflow/jobs/etl/reb/) | 에너지 데이터 ETL 코드 |
| [weather-kma](../../src/data/airflow/jobs/etl/weather-kma/) | 기상 데이터 ETL 코드 |
