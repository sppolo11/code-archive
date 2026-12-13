# Monitoring

## 1. 개요

Linux 서버 및 Amazon EKS 기반 서비스 환경에서 시스템 리소스, 애플리케이션 상태 및 서비스별 운영 지표를 모니터링하기 위한 환경을 구축하고 운영했다.

Linux 서버 환경에서는 Zabbix와 Grafana를 활용하였으며, Amazon EKS 환경에서는 kube-prometheus-stack 기반의 Prometheus 및 Grafana 모니터링 환경을 구성했다.

## 2. 모니터링 환경

| 구분 | Linux 서버 | Amazon EKS |
|---|---|---|
| 메트릭 수집 | Zabbix Agent | Prometheus |
| 서비스별 메트릭 수집 설정 | UserParameter | ServiceMonitor |
| 시각화 | Grafana | Grafana |
| 주요 모니터링 대상 | 서버 리소스, IoT 데이터 수신 상태 | Node, Pod, Kubernetes 리소스, 애플리케이션 |

## 3. 상세 문서

| 문서 | 주요 내용 |
|---|---|
| [Zabbix & Grafana](./zabbix.md) | Zabbix 구축, Agent, UserParameter 및 서비스 운영 지표 수집 |
| [Prometheus & Grafana](./prometheus-grafana.md) | kube-prometheus-stack, ServiceMonitor, 메트릭 저장 및 Dashboard 구성 |

## 4. 관련 문서

- [EKS 구축 및 운영](../eks/README.md)
- [Logging 및 Observability](../observability/README.md)
- [운영 자동화](../ops-automation/README.md)