# JH Solution

JH Solution에서 근무하며 구축하고 운영했던 서버 인프라, CI/CD, 모니터링 및 로그 수집 환경과 ETL 파이프라인 PoC에 대한 내용을 정리하였다.

Linux 서버 및 Docker 기반 서비스 환경에서 사용했던 기술과 설정, 운영 중 발생한 문제 및 개선 내용을 기록한다.

## Documents

| 구분 | 내용 |
|---|---|
| [CI/CD](./docs/cicd/README.md) | GitLab Runner, Docker, Ansible 기반 빌드 및 배포 환경 |
| [Monitoring](./docs/monitoring/README.md) | Prometheus, Grafana, Alertmanager 및 Exporter 기반 모니터링 |
| [Observability](./docs/observability/README.md) | Loki, Grafana Alloy 기반 로그 수집 및 조회 |
| [Data](./docs/data/README.md) | Airflow 기반 에너지 및 기상 데이터 ETL Pipeline (PoC) |

## Source Code

| 구분 | 내용 |
|---|---|
| [CI/CD](./src/cicd/) | GitLab CI/CD Pipeline, Runner 및 Ansible 설정 |
| [Monitoring](./src/monitoring/) | Prometheus, Grafana, Alertmanager, Exporter 설정 및 운영 스크립트 |
| [Observability](./src/observability/) | Loki 및 Grafana Alloy 설정 |
| [Data](./src/data/) | Airflow DAG 및 Python, PySpark 기반 ETL 코드 |

## Directory Structure

```text
jh-solution/
├── README.md
├── docs/
│   ├── cicd/
│   ├── monitoring/
│   └── observability/
└── src/
    ├── cicd/
    ├── monitoring/
    └── observability/
```

기존 구축 및 운영 경험을 바탕으로 정리하였으며, 이후 추가하거나 개선한 내용은 기존 운영 구성과 구분하여 기록한다.