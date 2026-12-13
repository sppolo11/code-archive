# Amazon Redshift 분석용 데이터 전달 자동화

## 1. 개요

기존 서비스 운영 AWS 계정과 별도로 Amazon Redshift를 이용한 데이터 분석 환경을 구성하기 위한 AWS 계정을 생성했다.

분석 환경에서 필요한 운영 데이터를 전달하기 위해 MariaDB에서 데이터를 추출하고, 분석에 필요한 형태로 가공하여 별도 AWS 계정의 S3 버킷에 업로드하는 작업을 Shell Script로 자동화했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 원본 데이터베이스 | Amazon RDS, MariaDB |
| 데이터 조회 및 가공 | SQL |
| 운영 자동화 | Shell Script |
| 파일 형식 및 압축 | CSV, gzip |
| 데이터 전달 | Amazon S3, AWS CLI |
| 대상 분석 환경 | Amazon Redshift |

## 2. 데이터 전달 아키텍처

```mermaid
flowchart LR
    subgraph Production[서비스 운영 AWS 계정]
        RDS[(Amazon RDS)]
        Script[Shell Script]
        Transform[SQL 데이터 가공]
        CSV[CSV Export]
        GZIP[gzip]

        RDS --> Script
        Script --> Transform
        Transform --> CSV
        CSV --> GZIP
    end

    subgraph Analytics[데이터 분석 AWS 계정]
        S3[(Amazon S3)]
        Redshift[Amazon Redshift 분석 환경]
        S3 -. 분석용 데이터 .-> Redshift
    end

    GZIP -->|AWS CLI| S3
```

서비스 운영 환경에서 데이터를 추출하고 가공한 뒤, 분석 환경의 S3 버킷으로 전달하도록 구성했다.

운영 데이터베이스에서 분석에 필요한 데이터를 파일 형태로 제공하여 운영 환경과 분석 환경 간의 데이터 전달 작업을 관리했다.

## 3. 데이터 추출 및 가공

### 3.1 테이블별 데이터 추출

분석 환경에서 필요한 데이터를 운영 MariaDB에서 조회했다.

테이블 및 데이터 특성에 따라 전체 데이터를 추출하거나 날짜 및 시간 조건을 적용하여 필요한 데이터를 조회했다.

- 테이블별 데이터 조회
- 날짜 및 시간 범위에 따른 데이터 추출
- 분석에 필요한 컬럼 선택 및 데이터 변환
- 여러 테이블의 데이터를 SQL JOIN으로 결합
- 서비스별 데이터 구분값 추가

### 3.2 서비스별 데이터 가공

서비스마다 데이터 구조와 관리 방식이 달랐기 때문에 분석 환경에서 사용할 수 있도록 필요한 데이터를 가공했다.

Shell Script에서 서비스 및 테이블별 SQL을 관리하고, 조회 대상에 따라 반복문을 이용하여 데이터를 추출했다.

여러 서비스에서 추출한 데이터를 결합할 때는 서비스 구분값을 추가하여 분석 환경에서 데이터의 출처를 구분할 수 있도록 했다.

### 3.3 시간 단위 데이터 추출

일부 데이터는 용량이 큰 관계로 하루 전체를 한 번에 조회하지 않고 시간 단위로 나누어 추출했다.

```bash
for hour in $(seq 00 23)
do
    # 시간 범위에 해당하는 데이터 조회 및 추출
done
```

테이블 및 데이터 특성에 따라 일 단위 또는 시간 단위로 조회하는 방식을 적용했다.

## 4. CSV 파일 생성 및 압축

SQL 조회 결과는 CSV 파일로 생성했다.

데이터 유형에 따라 테이블명, 날짜 및 Object 구분값을 파일명에 포함하여 관리했다.

```text
<TABLE_NAME>.csv
<REDSHIFT_TABLE>_<DATE>.csv
<REDSHIFT_TABLE>_<OBJECT>_<DATE>.csv
```

생성된 CSV 파일은 gzip을 이용하여 압축했다.

```bash
gzip -9 "${data_dir}/${redshift_table}_${b4_date}.csv"
```

압축된 파일을 분석 환경으로 전달하고, 작업 과정에서 생성된 로컬 임시 파일은 정리하도록 구성했다.

## 5. 별도 AWS 계정으로 데이터 전달

서비스 운영 AWS 계정과 데이터 분석 AWS 계정을 구분하여 관리했다.

운영 DB에서 추출하고 가공한 데이터를 AWS CLI를 이용하여 분석 계정의 S3 버킷에 업로드했다.

운영 기록상 분석 계정으로 데이터를 전달할 때 AWS CLI Profile을 전환하여 사용했다.

```mermaid
flowchart LR
    A[운영 MariaDB] --> B[SQL 데이터 추출 및 가공]
    B --> C[CSV 생성]
    C --> D[gzip 압축]
    D --> E[AWS CLI]
    E --> F[(분석 계정 S3)]
```

데이터 추출부터 가공, 파일 생성, 압축 및 S3 업로드까지 하나의 Shell Script에서 처리하도록 구성했다.

## 6. 데이터 전달 스크립트 관리

정기적인 데이터 전달 작업과 별도로 수동 실행용 스크립트를 관리했다.

| 스크립트 | 주요 기능 |
|---|---|
| herit-redshift.sh | 분석용 데이터 추출, 가공 및 S3 전달 |
| herit-redshift_manual.sh | 수동 데이터 추출 및 전달 |

테이블별 데이터 조회 및 가공 작업을 스크립트로 관리하여 반복적인 분석용 데이터 준비 작업을 자동화했다.

## 7. 주요 구현 및 운영 경험

- 서비스 운영 환경과 데이터 분석 AWS 계정 분리
- SQL 기반 분석용 데이터 추출 및 가공
- 서비스별 데이터 결합 및 구분값 관리
- 날짜 및 시간 단위 데이터 추출
- CSV 생성 및 gzip 압축
- AWS CLI 기반 별도 AWS 계정 S3 데이터 전달
- 정기 실행용 및 수동 실행용 스크립트 관리

## 8. 소스 코드

| 소스 | 주요 기능 |
|---|---|
| [herit-redshift.sh](../../src/scripts/herit-redshift/herit-redshift.sh) | 분석용 데이터 추출 및 전달 자동화 |
| [herit-redshift_manual.sh](../../src/scripts/herit-redshift/herit-redshift_manual.sh) | 수동 데이터 추출 및 전달 |

## 9. 관련 문서

- [RDS 데이터 백업 및 과거 데이터 추출 자동화](./rds-data-backup.md)
- [운영 자동화](./README.md)