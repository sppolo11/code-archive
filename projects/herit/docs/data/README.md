# AWS 기반 데이터 파이프라인 구축

## 1. 개요

서비스 운영 중 회원 VOC가 접수되면 특정 회원의 이용 내역이나 시간별 데이터를 확인하기 위해 운영 DB의 여러 테이블을 JOIN하여 조회해야했다.

그 외 타 부서 보고서 작성 지원 및 외부 기관과의 협업을 위한 데이터 추출 업무에서도 비슷한 작업이 반복되었다.

이러한 업무를 개선하기 위해 운영 데이터를 사전에 수집하고 가공하여 Amazon Athena에서 조회할 수 있는 AWS 데이터 파이프라인을 구축했다.

AWS Lambda, EventBridge, S3, Glue 및 Athena를 활용하였으며, 데이터 수집과 가공 작업은 시간 단위로 수행하도록 구성했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 데이터 소스 | Amazon RDS, MariaDB |
| 초기 데이터 적재 | RDS Snapshot Export |
| 스케줄링 | Amazon EventBridge |
| 데이터 수집 | AWS Lambda |
| 데이터 저장 | Amazon S3 |
| 데이터 형식 | Apache Parquet |
| 데이터 가공 | AWS Glue |
| 데이터 조회 | Amazon Athena |

## 2. 전체 아키텍처

```mermaid
flowchart TD
    DB[(운영 DB)]

    DB --> Snapshot[RDS Snapshot]
    Snapshot --> Export[S3 Export]

    DB --> Lambda[AWS Lambda]
    EventBridge[Amazon EventBridge] -->|매시간 실행| Lambda

    Lambda --> Incremental[직전 1시간 데이터 추출]
    Lambda --> Full[JOIN 대상 테이블 전체 추출]

    Incremental --> RawS3[(S3 시간별 데이터)]
    Export --> RawS3

    Full --> ReferenceS3[(S3 참조 데이터)]

    RawS3 --> Glue[AWS Glue Job]
    ReferenceS3 --> Glue

    Glue --> Join[테이블 JOIN 및 데이터 가공]
    Join --> ResultS3[(S3 JOIN 결과 Parquet)]

    ResultS3 --> Athena[Amazon Athena]

    Athena --> VOC[회원 VOC 대응]
    Athena --> DataExport[운영 데이터 추출]
```

기존 과거 데이터의 초기 적재와 신규 데이터의 지속적인 수집을 구분하여 과거 데이터도  분석 가능하도록 하였다.

시간별 데이터는 시간 단위로 증분 적재하고, 회원 정보 등 JOIN에 필요한 테이블은 전체 추출하여 저장했다.

AWS Glue에서는 필요한 데이터를 사전에 JOIN하여 S3에 저장하고, Amazon Athena에서 조회할 수 있도록 구성했다.

## 3. 데이터 초기 적재

### 3.1 RDS Snapshot Export

Lambda에서 매시간 신규 데이터를 수집하는 방식만으로는 운영 DB에 이미 저장되어 있던 과거 데이터를 확보할 수 없었다.

기존 시간별 데이터의 과거 이력을 확보하기 위해 RDS Snapshot을 S3로 Export 하여 확보하였다.

```mermaid
flowchart LR
    RDS[(Amazon RDS)] --> Snapshot[RDS Snapshot]
    Snapshot --> Export[Snapshot Export]
    Export --> S3[(S3 Parquet)]
```

Snapshot Export를 통해 기존 데이터를 Parquet 형식으로 저장하고, 이후 Lambda에서 수집하는 신규 데이터와 함께 활용할 수 있도록 구성했다.

그래서 초기 적재 작업과 지속적인 데이터 수집 작업을 분리하여 기존 과거 이력을 확보했다.

## 4. AWS Lambda 기반 데이터 수집

### 4.1 EventBridge 스케줄링

Amazon EventBridge를 이용하여 Lambda를 매시간 실행하도록 구성했다.

Lambda에서 운영 DB에 접속하여 데이터 유형에 따라 필요한 데이터를 추출하고, Parquet 형식으로 변환하여 S3에 저장하였다.

### 4.2 시간별 데이터 증분 적재

시간별 이용 데이터는 매시간 직전 1시간 동안 발생한 데이터만 추출하도록 하였다.

추출한 데이터를 Parquet 형식으로 변환한 뒤 S3에 누적 저장하여 과거 데이터와 신규 데이터를 한 공간에 관리했다.

```mermaid
flowchart LR
    DB[(운영 DB)] --> Query[직전 1시간 데이터 조회]
    Query --> Parquet[Parquet 변환]
    Parquet --> S3[(S3 누적 저장)]
```

전체 시간별 데이터를 매시간 다시 추출하지 않고 신규 데이터만 추가하는 방식으로 구성하였다.

### 4.3 JOIN 대상 테이블 전체 갱신

회원 정보 등 시간별 데이터와 JOIN하는 데 필요한 테이블은 매시간 전체 데이터를 추출하도록 하였다. 

Parquet 형식으로 변환한 뒤 S3에 저장된 기존 데이터를 갱신하여 Glue Job에서 최신 참조 데이터를 사용할 수 있도록 구성했다.

### 4.4 데이터 적재 방식 비교

| 구분 | 시간별 데이터 | JOIN 대상 데이터 |
|---|---|---|
| 추출 범위 | 직전 1시간 | 전체 데이터 |
| 실행 주기 | 매시간 | 매시간 |
| 저장 형식 | Parquet | Parquet |
| 저장 방식 | 신규 데이터 누적 | 기존 데이터 갱신 |
| 목적 | 과거 이력 유지 | 최신 참조 데이터 확보 |

데이터 특성에 따라 증분 적재와 전체 갱신 방식을 구분하여 관리하였다.

## 5. AWS Glue 기반 데이터 가공

### 5.1 Glue 테이블 구성

S3에 저장된 Parquet 데이터를 Glue에서 활용할 수 있도록 테이블을 정의했다.

시간별 이용 데이터와 회원 정보 등 JOIN 대상 테이블을 구성하고, Glue Job에서 필요한 데이터를 조회할 수 있도록 하였다.

### 5.2 JOIN 결과 사전 생성

기존에는 회원 VOC나 데이터 추출 요청이 발생할 때마다 필요한 테이블을 확인하고 JOIN SQL을 작성하여 조회해야했다.

이러한 반복 작업을 줄이기 위해 Glue Job에서 필요한 테이블을 사전에 JOIN하고 결과를 S3에 저장하도록 구성하였다.

처리 과정은 다음과 같다.

1. S3에 저장된 시간별 데이터 조회
2. 회원 정보 및 기타 참조 데이터 조회
3. 필요한 테이블 JOIN 및 데이터 가공
4. 결과 데이터를 Parquet 형식으로 저장
5. 날짜별 파티션 구성

### 5.3 시간 단위 데이터 처리

Glue Job은 매시간 실행하도록 구성하였다.

Lambda를 통해 신규 시간별 데이터와 최신 참조 데이터를 수집하고, Glue에서 이를 활용하여 JOIN 결과를 생성했다.

실시간 스트리밍 방식이 아닌 시간 단위 배치 처리 방식으로 데이터 수집 및 가공 환경을 구축하였다.

## 6. S3 데이터 저장 구조

### 6.1 Parquet 기반 데이터 저장

Lambda에서 수집한 데이터와 Glue에서 가공한 결과는 Parquet 형식으로 S3에 저장함.

Parquet은 컬럼 기반 저장 형식으로, Athena에서 필요한 컬럼을 선택적으로 조회할 수 있게 했다.

기존 CSV 기반 데이터 백업과 달리 분석 및 조회를 목적으로 하는 데이터 저장 구조를 구성하여 저장하였다.

### 6.2 날짜별 파티션

Glue에서 생성한 JOIN 결과는 yyyy/mm/dd 기준으로 날짜별 파티션으로 구성했다.

Parquet 형식과 날짜별 파티션을 활용하여 불필요한 데이터 스캔을 줄일 수 있는 구조로 구성했다.

## 7. Amazon Athena 기반 데이터 조회

### 7.1 회원 VOC 대응

회원 VOC가 접수되면 확인이 필요한 회원과 조회 기간을 기준으로 Athena에서 데이터를 조회하였다.

기존에는 운영 DB의 여러 테이블을 확인하고 JOIN해야 했으나, 파이프라인 구축 이후에는 사전에 가공된 결과를 대상으로 조회 할 수 있도록 하였다.

### 7.2 운영 데이터 추출 업무 활용

기존에는 보고서 작성이나 외부 기관 협업을 위한 데이터 추출 요청이 발생하면 S3 백업 파일을 다운로드하고 압축을 해제, DB에 적재하여 JOIN하는 작업을 수행하였으나, 데이터 파이프라인 구축 이후에는 필요한 데이터가 Glue의 JOIN 결과에 포함되어 있는 경우 Athena에서 직접 조회할 수 있도록 하였다.

회원 VOC 대응을 위해 구축한 데이터 파이프라인을 기존 운영 데이터 추출 업무에도 활용할 수 있는 구조로 구성하였다.

## 8. 개선 전후 비교

| 구분 | 개선 전 | 개선 후 |
|---|---|---|
| 회원 VOC 조회 | 운영 DB 직접 조회 및 JOIN | Athena SQL 조회 |
| 과거 데이터 확보 | 요청에 따라 개별 추출 | Snapshot Export 기반 초기 적재 |
| 추가 시간별 데이터 | 요청 시 조회 및 추출 | Lambda 기반 매시간 증분 적재 |
| 참조 데이터 | 요청 시 테이블 조회 | 매시간 전체 갱신 |
| 데이터 가공 | 요청마다 SQL JOIN | Glue 기반 JOIN 결과 사전 생성 |
| 데이터 저장 | CSV 백업 및 개별 추출 파일 | S3 Parquet 및 날짜 파티션 |
| 반복 데이터 추출 | 파일 처리 및 DB 적재 | 사전 가공된 데이터 조회 |

## 9. 주요 구현 및 운영 경험

- RDS Snapshot Export를 이용한 과거 데이터 초기 적재
- EventBridge 기반 Lambda 시간 단위 실행
- 데이터 특성에 따른 증분 적재 및 전체 갱신
- S3 및 Parquet 기반 데이터 저장
- AWS Glue 기반 데이터 JOIN 및 가공
- 날짜별 파티션을 이용한 조회 대상 범위 관리
- Amazon Athena 기반 회원 VOC 분석 및 운영 데이터 조회
- 반복적인 데이터 추출 및 JOIN 작업 개선

## 10. 관련 문서

| 문서 | 주요 내용 |
|---|---|
| [운영 자동화](../automation/README.md) | Shell Script 기반 운영 업무 자동화 |
| [RDS 데이터 백업 및 과거 데이터 추출](../automation/rds-data-backup.md) | CSV 백업, 과거 데이터 복원 및 JOIN 결과 사전 백업 |
| [Redshift 분석용 데이터 전달](../automation/redshift-data-export.md) | 분석용 데이터 가공 및 별도 AWS 계정으로 전달 |