# RDS 스냅샷 관리 자동화

## 1. 개요

AWS에서 운영 중인 RDS 인스턴스의 스냅샷을 정기적으로 생성하고 이전 스냅샷을 정리하기 위해 AWS CLI 기반의 Shell Script를 작성했다.

매월 1일에 RDS 인스턴스별 스냅샷을 생성하고 이전 달의 스냅샷을 삭제하도록 구성하여 반복적인 백업 관리 작업을 자동화했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 데이터베이스 | Amazon RDS |
| 백업 | RDS DB Snapshot |
| AWS 리소스 관리 | AWS CLI |
| 운영 자동화 | Shell Script |

## 2. 스냅샷 관리 구성

```mermaid
flowchart TD
    Start[Snapshot Script 실행]
    Start --> List[RDS 인스턴스 목록 조회]
    List --> Date{매월 1일 여부}

    Date -->|Yes| Loop[RDS 인스턴스별 반복 처리]
    Date -->|No| End[작업 종료]

    Loop --> Name[스냅샷 이름 생성]
    Name --> Create[이번 달 스냅샷 생성 요청]
    Create --> Wait[5초 대기]
    Wait --> Delete[이전 달 스냅샷 삭제 요청]
    Delete --> Next{다음 RDS 인스턴스 존재 여부}

    Next -->|Yes| Loop
    Next -->|No| End
```

## 3. 주요 구현 내용

### 3.1 RDS 인스턴스 목록 조회

스냅샷 대상 RDS 인스턴스를 스크립트에 개별적으로 지정하지 않고 AWS CLI를 이용하여 조회했다.

```bash
aws rds describe-db-instances \
    --query 'DBInstances[*].DBInstanceIdentifier' \
    --output text
```

조회한 RDS 인스턴스 목록을 반복문으로 처리하여 인스턴스별 스냅샷 생성 및 삭제 작업을 수행했다.

### 3.2 스냅샷 생성 날짜 및 이름 관리

이전 달의 날짜를 이용하여 생성 및 삭제 대상 스냅샷의 이름을 지정했다.

```bash
date=$(date "+%Y%m%d")
yyyymm_1=$(date --date="1 month ago" +"%Y%m")
day=$(date "+%d")
```

매월 1일에만 스냅샷 관리 작업을 수행하도록 조건을 설정했다.

```bash
create_snapshot=${rds}-${date}
delete_snapshot=${rds}-${yyyymm_1}${day}
```

스냅샷 이름은 RDS 인스턴스 식별자와 날짜를 조합하여 관리했다.

| 구분 | 스냅샷 이름 예시 |
|---|---|
| RDS Instance | application-db |
| 이번 달 스냅샷 | application-db-20251201 |
| 이전 달 스냅샷 | application-db-20251101 |

### 3.3 스냅샷 생성 및 정리

AWS CLI를 이용하여 RDS 인스턴스별 DB 스냅샷을 생성했다.

```bash
aws rds create-db-snapshot \
    --db-instance-identifier "${rds}" \
    --db-snapshot-identifier "${create_snapshot}"
```

스냅샷 생성 요청 이후 이전 달에 생성한 스냅샷을 삭제하도록 구성했다.

```bash
aws rds delete-db-snapshot \
    --db-snapshot-identifier "${delete_snapshot}"
```

스냅샷 생성과 정리 작업을 하나의 스크립트에서 처리하여 월간 스냅샷을 관리했다.

## 4. 주요 구현 및 운영 경험

- AWS CLI 기반 RDS 인스턴스 목록 조회
- 인스턴스별 월간 스냅샷 생성 자동화
- 날짜 기반 스냅샷 Naming Rule 적용
- 이전 달 스냅샷 정리 자동화
- 스냅샷 생성 및 삭제 작업의 스크립트 통합

## 5. 소스 코드

| 소스 | 주요 기능 |
|---|---|
| [rdsSnapshot.sh](../../src/scripts/rdsSnapshot/rdsSnapshot.sh) | RDS 월간 스냅샷 생성 및 정리 |

## 6. 관련 문서

- [RDS 데이터 백업 및 과거 데이터 추출 자동화](./rds-data-backup.md)
- [운영 자동화](./README.md)