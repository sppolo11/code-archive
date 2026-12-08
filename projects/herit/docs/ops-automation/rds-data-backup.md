# RDS 데이터 백업 및 과거 데이터 추출 자동화

## 1. 개요

Amazon RDS에서 운영 중인 서비스 데이터의 장기 보관을 위해 DB 데이터를 날짜별 CSV 파일로 추출하고 Amazon S3에 백업하는 작업을 자동화했다.

보고서 작성 및 외부 기관과의 협업 과정에서 과거 데이터가 필요한 경우에는 S3에 보관된 백업 파일을 활용하여 특정 기간과 대상의 데이터를 추출하거나 DB에 적재했다.

기존 백업 스크립트에 Slack 알림 기능을 추가하고, 반복적으로 요청되는 데이터의 JOIN 결과를 사전에 생성하여 백업하는 방식으로 개선했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 데이터베이스 | Amazon RDS, MariaDB |
| 데이터 조회 및 가공 | SQL, grep, awk |
| 운영 자동화 | Shell Script, Cron |
| 파일 형식 및 압축 | CSV, gzip |
| 백업 저장소 | Amazon S3 |
| AWS 리소스 연동 | AWS CLI |
| 알림 | Slack |

## 2. 데이터 백업 아키텍처

```mermaid
flowchart LR
    RDS[(Amazon RDS)] --> Script[Backup Script]
    Cron[Cron] --> Script

    Script --> CSV[CSV Export]
    CSV --> GZIP[gzip]
    GZIP --> S3[(Amazon S3)]

    S3 --> Check[파일 용량 조회]
    Check --> Slack[Slack 백업 알림]

    S3 --> Restore[Restore Script]
    Restore --> Raw[Raw 데이터 추출]
    Restore --> DB[(DB 테이블)]
    DB --> Join[SQL JOIN]
    Join --> Export[결과 파일]
```

데이터 백업 작업과 과거 데이터 추출 작업을 각각의 Shell Script로 구성했다.

백업 파일은 날짜별로 관리하여 필요한 기간의 데이터를 선택적으로 다운로드하고 활용할 수 있도록 했다.

## 3. RDS 데이터 백업 자동화

### 3.1 일일 데이터 백업

`rdsDataBackup-slack.sh`를 이용하여 서비스별 운영 데이터를 CSV 파일로 추출하고 Amazon S3에 백업했다.

백업 작업은 Cron을 통해 하루에 한 번 실행하도록 구성했다.

처리 과정은 다음과 같다.

1. 백업 대상 날짜 설정
2. 서비스 및 테이블별 SQL 실행
3. 조회 결과를 CSV 파일로 저장
4. gzip을 이용한 파일 압축
5. AWS CLI를 이용하여 S3 업로드
6. 업로드된 백업 파일 용량 조회
7. Slack 백업 결과 알림
8. 로컬 임시 파일 정리

테이블 및 데이터 특성에 따라 날짜 단위 또는 시간 단위로 데이터를 조회하여 백업 파일을 생성했다.

### 3.2 데이터 추출 및 파일 압축

백업 대상 테이블과 날짜 조건에 따라 SQL을 실행하여 데이터를 추출했다.

조회 결과는 테이블명과 백업 날짜를 포함한 CSV 파일로 관리했다.

```text
<TABLE_NAME>_<BACKUP_DATE>.csv
```

생성된 CSV 파일은 gzip으로 압축했다.

```bash
gzip -9 "${data_dir}/${table}_${b4_date}.csv"
```

압축된 파일을 S3에 업로드하여 장기간의 운영 데이터를 보관할 수 있도록 했다.

### 3.3 Amazon S3 백업

AWS CLI를 이용하여 압축된 CSV 파일을 S3에 업로드했다.

```bash
aws s3 cp \
    "${data_dir}/${table}_${b4_date}.csv.gz" \
    "s3://<BACKUP_BUCKET>/<BACKUP_PATH>/"
```

서비스, 테이블 및 날짜를 기준으로 백업 데이터를 구분하여 이후 특정 기간의 데이터를 추출할 때 필요한 파일을 찾을 수 있도록 구성했다.

## 4. Slack 기반 백업 결과 확인

기존 백업 스크립트는 Cron을 통해 주기적으로 실행되었으나, 별도의 알림 기능이 없어 백업 결과를 직접 확인해야 했다.

이를 개선하기 위해 S3에 업로드된 백업 파일의 용량을 조회하고 Slack으로 전달하는 기능을 추가했다.

```mermaid
flowchart LR
    Backup[Backup Script] --> Upload[S3 Upload]
    Upload --> Check[백업 파일 조회]
    Check --> Size[파일 용량 확인]
    Size --> Slack[Slack 알림]
```

Slack 메시지에는 백업 대상 및 백업 파일 용량을 포함하도록 구성했다.

이를 통해 운영자가 매일 서버에 접속하거나 S3 Console에서 파일을 직접 확인하지 않고도 일일 백업 결과를 확인할 수 있도록 했다.

## 5. 과거 데이터 추출 및 복원

### 5.1 데이터 요청에 따른 처리 방식 구분

보고서 작성 및 외부 기관과의 협업 과정에서 특정 기간의 과거 운영 데이터가 필요한 경우가 있었다.

요청받은 데이터의 형태에 따라 Raw 데이터 추출과 DB 적재 후 SQL 조회 방식으로 구분했다.

| 구분 | 처리 방식 |
|---|---|
| Raw 데이터 | S3 다운로드 후 파일에서 필요한 데이터 추출 |
| JOIN 데이터 | S3 다운로드 후 DB 적재 및 SQL JOIN |

단순 Raw 데이터 추출에는 불필요한 DB 적재 작업을 수행하지 않고, 다른 테이블과의 JOIN이 필요한 경우에만 DB를 활용했다.

### 5.2 기간별 백업 파일 다운로드

조회 시작일과 종료일을 기준으로 날짜별 백업 파일을 다운로드하도록 구성했다.

날짜를 Epoch Time으로 변환하여 반복문의 종료 조건에 사용하고, 하루 단위로 필요한 백업 파일을 처리했다.

```mermaid
flowchart TD
    Start[조회 시작일 및 종료일 설정]
    Start --> Date[대상 날짜 설정]
    Date --> Download[S3 백업 파일 다운로드]
    Download --> Unzip[gzip 압축 해제]
    Unzip --> Process[데이터 추출 또는 DB 적재]
    Process --> Next[다음 날짜]
    Next --> Check{종료일 초과 여부}
    Check -->|No| Date
    Check -->|Yes| End[작업 종료]
```

이를 통해 장기간의 데이터를 요청받더라도 날짜별 파일을 직접 다운로드하고 압축을 해제하는 반복 작업을 줄였다.

### 5.3 Raw 데이터 추출

Raw 데이터가 필요한 경우에는 백업 파일을 다운로드하고 압축을 해제한 뒤, 요청받은 대상에 해당하는 데이터를 추출했다.

- 조회 대상 기간 설정
- 날짜별 S3 백업 파일 다운로드
- gzip 압축 해제
- Device ID 및 Instance ID 등 대상 데이터 필터링
- 추출 결과를 파일로 저장
- 임시 파일 정리

서비스별 데이터 구조 및 요청 조건에 따라 필요한 필터링 작업을 Shell Script로 구성했다.

### 5.4 DB 적재 및 JOIN 데이터 추출

다른 테이블의 정보와 결합된 데이터가 필요한 경우에는 백업 파일을 DB 테이블에 적재했다.

```mermaid
flowchart LR
    S3[(Amazon S3)] --> CSV[CSV 파일]
    CSV --> Filter[필요 데이터 추출]
    Filter --> Load[LOAD DATA]
    Load --> DB[(DB 테이블)]
    Reference[(참조 테이블)] --> Join[SQL JOIN]
    DB --> Join
    Join --> Export[최종 결과 파일]
```

CSV 데이터를 적재할 때는 MariaDB의 LOAD DATA 구문을 활용했다.

적재된 데이터와 참조 테이블을 SQL로 JOIN하여 요청받은 형태의 데이터를 생성하고 파일로 추출했다.

## 6. 반복적인 데이터 추출 요청에 따른 개선

### 6.1 기존 처리 방식

초기에는 JOIN 데이터 요청이 발생할 때마다 다음 작업을 반복했다.

1. 요청 기간에 해당하는 S3 백업 파일 다운로드
2. 파일 압축 해제
3. 필요한 데이터 필터링
4. DB 테이블에 데이터 적재
5. 참조 테이블과 JOIN
6. 최종 결과 파일 생성

비슷한 형태의 데이터 요청이 반복되면서 동일한 데이터 준비 작업을 여러 차례 수행해야 했다.

특히 장기간의 데이터가 필요한 경우에는 백업 파일 다운로드 및 DB 적재 과정에도 시간이 소요되었다.

### 6.2 JOIN 결과 사전 생성 및 백업

반복적으로 요청되는 데이터의 형태를 파악하여 필요한 JOIN 결과를 미리 생성하고 S3에 백업하는 작업을 추가했다.

기존 Raw 데이터 백업은 유지하면서, 자주 요청되는 형태의 가공 데이터를 별도로 보관하도록 구성했다.

해당 작업은 Cron을 통해 하루에 한 번 실행했다.

```mermaid
flowchart TD
    subgraph Before[개선 전]
        A[데이터 요청] --> B[S3 다운로드]
        B --> C[압축 해제]
        C --> D[DB 적재]
        D --> E[SQL JOIN]
        E --> F[결과 파일 제공]
    end

    subgraph After[개선 후]
        G[Cron 일일 실행] --> H[SQL JOIN]
        H --> I[결과 파일 생성 및 압축]
        I --> J[(Amazon S3)]

        K[데이터 요청] --> L[가공 데이터 다운로드]
        J --> L
        L --> M[결과 파일 제공]
    end
```

이후 동일한 형태의 데이터 요청이 발생하면 사전에 생성된 JOIN 결과 파일을 활용할 수 있어, 매번 DB에 데이터를 적재하고 JOIN하는 반복 작업을 줄일 수 있었다.

## 7. 개선 전후 비교

| 구분 | 개선 전 | 개선 후 |
|---|---|---|
| 일일 백업 결과 확인 | 서버 및 S3 직접 확인 | Slack 백업 결과 알림 |
| 과거 데이터 다운로드 | 날짜별 파일 직접 조회 | 기간 기반 다운로드 자동화 |
| Raw 데이터 추출 | 수동 파일 처리 | 대상별 데이터 추출 스크립트 |
| JOIN 데이터 추출 | 요청 시마다 DB 적재 및 JOIN | 사전 생성된 JOIN 결과 활용 |
| 데이터 제공 | 요청마다 반복적인 데이터 준비 | 백업 및 가공 데이터 재사용 |

## 8. 주요 구현 및 운영 경험

- RDS 운영 데이터의 일일 CSV 백업 자동화
- gzip 및 AWS CLI 기반 S3 백업
- Slack 기반 백업 결과 및 파일 용량 확인
- 기간별 과거 데이터 다운로드 및 추출 자동화
- MariaDB LOAD DATA 기반 백업 데이터 적재
- Raw 데이터와 JOIN 데이터의 처리 방식 구분
- 반복적인 데이터 요청에 대응하기 위한 JOIN 결과 사전 생성 및 백업

## 9. 소스 코드

| 소스 | 주요 기능 |
|---|---|
| [rdsDataBackup](../../src/scripts/rdsDataBackup/) | RDS 데이터 추출, 압축, S3 백업 및 Slack 알림 |
| [restoreData](../../src/scripts/restoreData/) | 기간별 백업 파일 다운로드, 데이터 추출 및 DB 적재 |

## 10. 관련 문서

- [RDS 스냅샷 관리 자동화](./rds-snapshot.md)
- [Redshift 분석용 데이터 전달 자동화](./redshift-data-export.md)
- [운영 자동화](./README.md)