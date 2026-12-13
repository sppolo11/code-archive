# 운영 자동화

## 1. 개요

AWS 기반 서비스 인프라를 운영하면서 반복적으로 수행하던 데이터 수신 상태 점검, 데이터 백업, 과거 데이터 추출 및 분석 환경으로의 데이터 전달 작업을 Shell Script와 AWS CLI를 이용하여 자동화했다.

Slack, Zabbix 및 Grafana를 연계하여 운영자가 작업 결과와 서비스 상태를 확인할 수 있도록 구성했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 운영 자동화 | Shell Script, Cron |
| AWS 리소스 관리 | AWS CLI |
| 데이터베이스 | Amazon RDS, MariaDB |
| 데이터 저장 | Amazon S3 |
| 모니터링 | Zabbix, Grafana |
| 알림 | Slack |

## 2. 주요 구현 내용

### E-Gateway 데이터 수신 모니터링

- 데이터 수신 중단 및 복구 시 Slack 자동 알림
- E-Gateway별 상태 관리를 통한 중복 알림 방지
- 서버 로그 기반 마지막 데이터 수신 시각 수집
- Zabbix UserParameter 기반 데이터 수신율 모니터링
- Grafana Dashboard 구성 및 운영팀 업무 이관

### RDS 데이터 백업 및 과거 데이터 추출

- 일일 CSV 데이터 추출, gzip 압축 및 S3 백업
- Slack 기반 백업 결과 확인
- 기간별 백업 데이터 다운로드 및 DB 적재
- 반복적인 데이터 요청에 대응하기 위한 JOIN 결과 사전 생성 및 백업

### RDS 스냅샷 관리

- AWS CLI 기반 RDS 인스턴스 목록 조회
- 월간 스냅샷 생성 및 이전 스냅샷 정리 자동화

### Redshift 분석용 데이터 전달

- SQL 기반 운영 데이터 추출 및 가공
- 서비스별 데이터 결합 및 구분값 관리
- 별도 AWS 분석 계정의 S3 버킷으로 데이터 전달

## 3. 상세 문서

| 문서 | 주요 내용 |
|---|---|
| [E-Gateway 데이터 수신 모니터링](./e-gateway-monitoring.md) | 데이터 수신 상태 감시, Slack 알림, 수신율 및 마지막 수신 시각 수집 |
| [RDS 데이터 백업 및 과거 데이터 추출](./rds-data-backup.md) | S3 백업, 데이터 복원 및 추출 작업 개선 |
| [RDS 스냅샷 관리](./rds-snapshot.md) | 월간 스냅샷 생성 및 정리 자동화 |
| [Redshift 분석용 데이터 전달](./redshift-data-export.md) | 분석용 데이터 가공 및 별도 AWS 계정으로 전달 |

## 4. 소스 코드

- [운영 자동화 Scripts](../../src/scripts/)

## 5. 관련 문서

- [Zabbix & Grafana Monitoring](../monitoring/zabbix.md)