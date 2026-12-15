# Herit

Herit에서 근무하며 구축하고 운영했던 인프라 구성, CI/CD, 모니터링, 운영 자동화 및 데이터 처리 관련 내용을 정리했다.

EC2 기반 서비스 운영 환경부터 Kubernetes 및 Amazon EKS로 전환하는 과정에서 사용했던 기술과 설정, 운영 중 발생한 문제 및 개선 내용을 기록한다.

## Documents

| 구분 | 내용 |
|---|---|
| [CI/CD](./docs/cicd/README.md) | AWS CodePipeline, Jenkins 기반 빌드 및 배포 환경 |
| [Amazon EKS](./docs/eks/README.md) | EKS 전환, 클러스터 구성, Worker Node, Scaling, Storage, Network, Security |
| [Helm](./docs/helm/README.md) | Helm Chart 작성 및 애플리케이션 배포 설정 관리 |
| [GitOps](./docs/gitops/README.md) | Argo CD 기반 배포 환경 구성 및 운영 |
| [Monitoring](./docs/monitoring/README.md) | Zabbix, Prometheus, Grafana 기반 모니터링 |
| [Observability](./docs/observability/README.md) | Loki, Promtail 기반 로그 수집 및 조회 |
| [Automation](./docs/ops-automation/README.md) | 서비스 상태 점검, 데이터 백업 및 운영 자동화 |
| [Data](./docs/data/README.md) | Lambda, S3, Glue, Athena 기반 데이터 파이프라인 |
| [Operations](./docs/operation/README.md) | 서비스 운영 및 장애 대응 기록 |

## Source Code

| 구분 | 내용 |
|---|---|
| [CI/CD](./src/cicd/) | AWS CodePipeline 및 Jenkins Pipeline 관련 코드 |
| [Helm](./src/helm/) | 애플리케이션 및 EKS 운영 환경에 사용한 Helm Chart |
| [Scripts](./src/scripts/) | 서비스 운영 및 데이터 관리에 사용한 자동화 스크립트 |

## Directory Structure

```text
herit/
├── README.md
├── docs/
│   ├── cicd/
│   ├── eks/
│   ├── helm/
│   ├── gitops/
│   ├── monitoring/
│   ├── observability/
│   ├── ops-automation/
│   ├── data/
│   └── operation/
└── src/
    ├── cicd/
    ├── helm/
    └── scripts/
```

기존 구축 및 운영 경험을 바탕으로 정리하였으며, 이후 추가하거나 개선한 내용은 기존 운영 구성과 구분하여 기록한다.