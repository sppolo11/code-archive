# Prometheus & Grafana Monitoring

## 1. 개요

여러 서버에서 운영 중인 Docker 컨테이너, 데이터베이스 및 시스템 리소스를 한곳에서 확인하기 위해 Prometheus와 Grafana 기반의 모니터링 환경을 구축하였다.

각 서버에 Exporter를 설치하여 메트릭을 수집하고, Alertmanager를 통해 장애 및 복구 알림을 Google Chat으로 전송하도록 구성하였다.

서버별 리소스 사용 현황은 Python으로 주간 리포트를 생성하여 매주 금요일 Slack으로 받아볼 수 있도록 자동화하였다.

### 사용 기술

| 구분 | 기술 |
|---|---|
| Monitoring | Prometheus, Grafana |
| Exporter | Node Exporter, cAdvisor, PostgreSQL Exporter, Blackbox Exporter |
| Alert | Alertmanager, Google Chat |
| Automation | Python, Shell Script, Cron, Slack |
| Infrastructure | Docker Compose |

## 2. Architecture

각 서버에 Exporter를 설치하고 중앙 Prometheus에서 메트릭을 수집한다.

```text
Server A / B / N
 ├── Node Exporter
 ├── cAdvisor
 └── Blackbox Exporter

Database
 ├── PostgreSQL Exporter (RDB)
 └── PostgreSQL Exporter (TSDB)

              |
              v
          Prometheus
              |
              ├── Grafana
              ├── Alertmanager → Google Chat (Slack)
              └── Python Report → Slack
```

## 3. 주요 구현 내용

### 3.1 서버 및 컨테이너 모니터링

Node Exporter와 cAdvisor를 이용하여 서버 및 Docker 컨테이너의 리소스 사용량을 수집한다.

| 구분 | 수집 항목 |
|---|---|
| Node Exporter | CPU, Memory, Disk, Filesystem, Network, Load Average |
| cAdvisor | 컨테이너별 CPU, Memory, Network, Filesystem |

Node Exporter는 기본 Collector를 비활성화하고 필요한 Collector만 사용하도록 설정하였다.

서버 전체의 리소스 사용량과 개별 컨테이너의 사용량을 구분하여 확인할 수 있다.

### 3.2 PostgreSQL 모니터링

RDB와 TSDB에 대한 PostgreSQL Exporter를 각각 구성하였다.

Prometheus에서 `db_type` Label을 이용하여 RDB와 TSDB를 구분하고, 데이터베이스별 메트릭을 조회할 수 있도록 하였다.

### 3.3 Blackbox Exporter

서버별로 Blackbox Exporter를 설치하여 서비스의 TCP 포트 연결 상태를 확인한다.

Prometheus에서 각 Blackbox Exporter로 Probe를 요청하며, 모니터링 대상과 사용할 Exporter 주소는 별도 YAML 파일로 관리한다.

**관련 코드:** [blackbox.yml](../../src/monitoring/blackbox/blackbox.yml)

### 3.4 Prometheus Target 관리

모니터링 대상이 추가될 때마다 `prometheus.yml`을 수정하지 않도록 File-based Service Discovery를 적용하였다.

Exporter별 Target 파일을 분리하여 관리한다.

| 파일 | 용도 |
|---|---|
| `node.yml` | Node Exporter 대상 |
| `cadvisor.yml` | cAdvisor 대상 |
| `blackbox-tcp.yml` | TCP 점검 대상 및 Blackbox Exporter 주소 |

Target 파일의 변경 사항은 Prometheus를 재시작하지 않고 반영할 수 있다.

**관련 코드**

- [prometheus.yml](../../src/monitoring/prometheus/prometheus.yml)
- [targets/](../../src/monitoring/prometheus/targets/)

### 3.5 Grafana

Grafana를 구축하고 Prometheus를 Datasource로 연동하였다.

GitHub의 Docker Compose 구성에는 독립적으로 모니터링 환경을 구축할 수 있도록 Grafana와 Datasource Provisioning 설정을 포함한다.

**관련 코드:** [Datasource Provisioning](../../src/monitoring/grafana/provisioning/datasources/prometheus.yml)

### 3.6 Alertmanager

Prometheus와 Alertmanager를 연동하여 서버 및 서비스 장애 발생 시 Google Chat으로 알림을 전송한다.

주요 Alert Rule은 다음과 같다.

| 항목 | 발생 조건 | 지속 시간 | 등급 |
|---|---|---|---|
| Exporter Down | Exporter 응답 실패 | 2분 | Critical |
| Root Filesystem | 사용률 80% 초과 | 10분 | Warning |
| Data Filesystem | 사용률 80% 초과 | 10분 | Warning |
| Data Filesystem | 사용률 90% 초과 | 5분 | Critical |
| Blackbox Probe | 연결 실패 | 2분 | Critical |

일시적인 사용량 증가나 연결 실패로 불필요한 알림이 발생하지 않도록 Alert Rule별로 for 지속 시간을 설정하였다.

알림은 서버와 Alert 이름을 기준으로 그룹화하며, 장애가 해소된 경우 복구 알림도 전송한다.

**관련 코드**

- [Alert Rules](../../src/monitoring/prometheus/rules/)
- [alertmanager.yml](../../src/monitoring/alertmanager/alertmanager.yml)

### 3.7 Prometheus 운영 설정

| 항목 | 설정값 |
|---|---|
| Scrape Interval | 15s |
| Scrape Timeout | 10s |
| Evaluation Interval | 15s |
| File SD Refresh Interval | 30s |
| Retention Time | 365d |
| Retention Size | 100GB |
| CPU Limit | 2 Core |
| Memory Limit | 4GB |

Prometheus의 데이터 보존 기간을 365일, 저장 용량을 100GB로 설정하여 두 조건 중 먼저 도달하는 기준에 따라 오래된 데이터를 삭제하도록 구성하였다.

Prometheus와 Alertmanager의 컨테이너 로그는 파일당 10MB, 최대 3개 파일로 제한하였다.

### 3.8 주간 인프라 리포트 자동화

서버별 리소스 사용 현황을 정기적으로 확인하기 위해 Python으로 주간 리포트 생성 스크립트를 작성하였다.

Prometheus API와 PromQL을 이용하여 최근 7일간의 CPU 및 Memory 사용량에 대한 평균, P95, MAX값을 집계하고, Disk는 파일시스템별 현재 사용량과 전체 용량을 조회하도록 구현하였다.

리소스별 임계값을 설정하고, 기준을 초과한 항목은 리포트의 Attention 영역에 별도로 표시하도록 구현하였다.

생성된 리포트는 Slack Webhook을 통해 전송한다.

```text
Cron
  └── run_weekly_report.sh
        └── weekly_report.py
              ├── Prometheus API 조회
              ├── 리소스 사용량 집계
              ├── 리포트 생성
              └── Slack 전송
```

매주 금요일 오전 9시에 리포트가 자동으로 전송되도록 Cron에 등록하였다.

```cron
0 9 * * 5 /path/to/run_weekly_report.sh
```

**관련 코드**

- [weekly_report.py](../../src/monitoring/scripts/weekly_report.py)
- [run_weekly_report.sh](../../src/monitoring/scripts/run_weekly_report.sh)

## 4. 소스 코드

| 파일 | 설명 |
|---|---|
| [docker-compose.yml](../../src/monitoring/docker-compose.yml) | 모니터링 환경 구성 |
| [prometheus/](../../src/monitoring/prometheus/) | 메트릭 수집, Target 및 Alert Rule |
| [blackbox/](../../src/monitoring/blackbox/) | 서비스 연결 점검 |
| [alertmanager/](../../src/monitoring/alertmanager/) | 장애 및 복구 알림 |
| [grafana/](../../src/monitoring/grafana/) | Datasource Provisioning |
| [scripts/](../../src/monitoring/scripts/) | 주간 리포트 자동화 |