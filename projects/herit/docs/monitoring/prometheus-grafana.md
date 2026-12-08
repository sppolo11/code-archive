# Prometheus & Grafana 기반 EKS Monitoring

## 1. 개요

Amazon EKS 환경에서 Worker Node와 Pod의 리소스 사용량, Kubernetes 리소스 상태 및 애플리케이션 메트릭을 모니터링하기 위해 Prometheus와 Grafana를 구축했다.

초기에는 Prometheus와 Grafana를 각각 설치하여 운영하였으나, 시스템 간 연동 및 설정 관리가 번거로워 kube-prometheus-stack 기반으로 전환했다.

Prometheus Operator, node-exporter, kube-state-metrics 등 Kubernetes 모니터링에 필요한 구성 요소를 하나의 Helm Chart로 관리하고, 애플리케이션별 ServiceMonitor를 구성하여 메트릭 수집 대상을 확장했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 메트릭 수집 및 저장 | Prometheus |
| 시각화 | Grafana |
| Kubernetes 모니터링 | kube-prometheus-stack, Prometheus Operator |
| 시스템 메트릭 | node-exporter |
| Kubernetes 리소스 상태 | kube-state-metrics |
| 메트릭 수집 대상 관리 | ServiceMonitor |
| 알림 | AWS CloudWatch, Alertmanager 연동 테스트 |
| 스토리지 | Amazon EBS |
| 배포 관리 | Helm, Argo CD |

## 2. 모니터링 아키텍처

```mermaid
flowchart TD
    subgraph EKS[Amazon EKS]
        subgraph Workers[Worker Nodes]
            NE[node-exporter]
            Kubelet[Kubelet / cAdvisor]
            App[Application Pods]
        end

        KSM[kube-state-metrics]
        SM[ServiceMonitor]
        Operator[Prometheus Operator]

        subgraph Monitoring[Monitoring Namespace]
            Prometheus[Prometheus]
            Grafana[Grafana]
            AM[Alertmanager]
        end

        Operator -. 설정 관리 .-> Prometheus
        SM -. 수집 대상 정의 .-> Prometheus

        NE --> Prometheus
        Kubelet --> Prometheus
        KSM --> Prometheus
        App --> Prometheus

        Prometheus --> Grafana
        Prometheus --> AM
    end

    Kafka[Kafka / Burrow] --> Prometheus
    Prometheus --> EBS[(Amazon EBS)]
    Loki[Loki] --> Grafana
    AM -. 연동 테스트 .-> Slack[Slack]
```

Prometheus에서 Kubernetes 및 애플리케이션 메트릭을 수집하고, Grafana를 통해 리소스 사용량과 서비스 상태를 확인하도록 구성했다.

Kubernetes 외부의 메트릭 수집 대상도 Prometheus 설정에 추가했다.

## 3. kube-prometheus-stack 구성

### 3.1 개별 설치 방식에서 통합 Chart로 전환

초기에는 Prometheus와 Grafana를 각각 설치하고 메트릭 수집 및 Datasource 연동 설정을 개별적으로 관리했다.

이후 kube-prometheus-stack을 도입하여 Kubernetes 모니터링에 필요한 구성 요소를 하나의 Helm Chart에서 관리하도록 변경했다.

| 구성 요소 | 역할 |
|---|---|
| Prometheus Operator | Prometheus 및 관련 CRD 관리 |
| Prometheus | 메트릭 수집 및 저장 |
| Grafana | 메트릭 시각화 |
| node-exporter | Worker Node 시스템 메트릭 수집 |
| kube-state-metrics | Kubernetes 리소스 상태 메트릭 제공 |
| Alertmanager | Prometheus 알림 관리 |
| ServiceMonitor | Service 기반 메트릭 수집 대상 정의 |
| PrometheusRule | Recording Rule 및 Alerting Rule 관리 |

기존 Helm Chart를 운영 환경에 맞게 수정하고 Argo CD의 Monitoring ApplicationSet을 통해 관리했다.

### 3.2 Monitoring Worker Node 구성

모니터링 구성 요소와 일반 애플리케이션의 실행 영역을 분리하기 위해 Monitoring 용도의 Worker Node를 구성했다.

Prometheus, Grafana 및 Prometheus Operator 등의 배치 설정에 nodeSelector와 tolerations를 적용했다.

```yaml
nodeSelector:
  node-role: monitoring

tolerations:
  - key: monitoring
    operator: Equal
    value: "true"
    effect: NoSchedule
```

node-exporter와 같이 각 Worker Node에서 메트릭을 수집해야 하는 구성 요소는 DaemonSet 기반으로 관리했다.

Worker Node 구성 및 배치 정책은 [Auto Scaling 및 Scheduling](../eks/04-scaling.md) 문서에서 설명한다.

## 4. Prometheus 구성

### 4.1 Kubernetes 메트릭 수집

kube-prometheus-stack에서 제공하는 메트릭 수집 구성을 이용하여 Kubernetes Cluster 및 Worker Node의 상태를 모니터링했다.

| 모니터링 대상 | 주요 항목 |
|---|---|
| Worker Node | CPU, Memory, Disk, Network |
| Pod | CPU, Memory 사용량 및 실행 상태 |
| Deployment | Replica 및 Workload 상태 |
| Namespace | 리소스 사용량 |
| Persistent Volume | 스토리지 사용량 |
| Kubernetes 구성 요소 | API Server, CoreDNS, Kubelet 등 |

Node별 시스템 리소스 사용량과 Kubernetes 워크로드 상태를 Grafana에서 함께 확인할 수 있도록 구성했다.

### 4.2 ServiceMonitor 기반 애플리케이션 메트릭 수집

애플리케이션별 메트릭을 수집하기 위해 Application Helm Chart에 ServiceMonitor Template을 추가했다.

ServiceMonitor에서 Service Label, Namespace, Port Name, Metrics Path 및 수집 주기를 지정했다.

```yaml
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: application-monitor
  namespace: application
  labels:
    release: kube-prometheus-stack
spec:
  selector:
    matchLabels:
      app.kubernetes.io/name: application
  namespaceSelector:
    matchNames:
      - application
  endpoints:
    - port: http
      path: /actuator/prometheus
      interval: 15s
```

애플리케이션별 수집 설정은 Helm values에서 관리하고, Application 배포 시 ServiceMonitor도 함께 관리하도록 구성했다.

Prometheus에서는 ServiceMonitor Selector를 이용하여 메트릭 수집 대상을 관리했다.

```yaml
prometheus:
  prometheusSpec:
    serviceMonitorSelectorNilUsesHelmValues: true
    serviceMonitorSelector: {}
```

Application Chart의 세부 구성은 [Helm 기반 Application 배포 및 구성 관리](../helm/README.md) 문서에서 설명한다.

### 4.3 Kubernetes 외부 메트릭 수집

Kubernetes Cluster 외부에서 운영되는 Kafka 관련 메트릭도 Prometheus에서 수집할 수 있도록 additionalScrapeConfigs를 구성했다.

Burrow에서 제공하는 메트릭을 수집 대상으로 추가하여 Kafka Consumer Lag를 확인할 수 있도록 구성했다.

```yaml
prometheus:
  prometheusSpec:
    additionalScrapeConfigs:
      - job_name: burrow
        static_configs:
          - targets:
              - "<BURROW_METRICS_ENDPOINT>"
            labels:
              instance: KAFKA_LAG
```

Kubernetes 내부의 ServiceMonitor 기반 수집과 외부 시스템의 Static Target 기반 수집을 함께 관리했다.

## 5. Prometheus 스토리지 구성

Prometheus의 메트릭 데이터를 영속적으로 저장하기 위해 Amazon EBS 기반 Persistent Volume을 구성했다.

```yaml
prometheus:
  prometheusSpec:
    retention: 7d

    storageSpec:
      volumeClaimTemplate:
        spec:
          storageClassName: gp3
          accessModes:
            - ReadWriteOnce
          resources:
            requests:
              storage: 30Gi
```

| 구분 | 설정 |
|---|---|
| StorageClass | gp3 |
| Access Mode | ReadWriteOnce |
| Storage Capacity | 30Gi |
| Retention | 7일 |

Prometheus Pod가 재생성되더라도 기존 Persistent Volume의 메트릭 데이터를 유지할 수 있도록 구성했다.

메트릭 보관 기간과 스토리지 용량은 운영 환경에 맞게 설정했다.

EBS 및 Persistent Volume 구성은 [Storage 구성 및 운영](../eks/05-storage.md) 문서에서 설명한다.

## 6. Grafana 구성

### 6.1 Datasource 연동

Grafana에서 Prometheus 메트릭과 Loki 로그를 함께 확인할 수 있도록 Datasource를 구성했다.

Prometheus는 kube-prometheus-stack에서 제공하는 기본 Datasource 설정을 활용했다.

```yaml
grafana:
  sidecar:
    datasources:
      enabled: true
      defaultDatasourceEnabled: true
      isDefaultDatasource: true
      name: Prometheus
      uid: Prometheus
```

Prometheus를 기본 Datasource로 사용하고, Loki를 연동하여 애플리케이션 로그도 Grafana에서 조회할 수 있도록 구성했다.

### 6.2 Kubernetes Dashboard

Grafana Dashboard를 이용하여 Kubernetes Cluster 및 Workload 상태를 확인했다.

주요 모니터링 항목은 다음과 같다.

- Cluster 전체 리소스 사용량
- Worker Node별 CPU, Memory 및 Disk 사용량
- Namespace별 리소스 사용량
- Pod 및 Workload별 리소스 사용량
- Persistent Volume 사용량
- Kubernetes 구성 요소 상태
- Prometheus 메트릭 수집 상태

Node와 Pod의 리소스 사용량을 비교하고, 애플리케이션별 리소스 설정 및 Worker Node 운영에 활용했다.

### 6.3 Dashboard 파일 관리

기본 Kubernetes Dashboard 외에도 애플리케이션 및 Kafka 모니터링에 필요한 Dashboard JSON 파일을 Helm Chart에서 관리했다.

```text
dashboards/
├── custom/
│   ├── spring.json
│   ├── kafka_exporter.json
│   └── api.json
└── default/
    ├── cluster-total.json
    ├── k8s-resources-cluster.json
    ├── k8s-resources-namespace.json
    ├── k8s-resources-node.json
    ├── k8s-resources-pod.json
    ├── persistentvolumesusage.json
    ├── prometheus.json
    └── ...
```

기본 Dashboard와 추가 Dashboard를 구분하여 관리하고, Dashboard Provider를 이용한 파일 기반 Provisioning 설정을 작성했다.

```yaml
grafana:
  dashboardProviders:
    dashboardproviders.yaml:
      apiVersion: 1
      providers:
        - name: custom
          orgId: 1
          folder: custom-dashboards
          type: file
          disableDeletion: true
          editable: false
          options:
            path: /var/lib/grafana/dashboards/custom

  dashboards:
    custom:
      springboot:
        file: dashboards/custom/spring.json
      kafka_exporter:
        file: dashboards/custom/kafka_exporter.json
      api:
        file: dashboards/custom/api.json
```

Dashboard 설정을 JSON 파일로 관리하여 Helm Chart와 함께 버전 관리할 수 있도록 구성했다.

## 7. Alertmanager 및 알림 구성

### 7.1 Alertmanager Slack 연동 테스트

Prometheus에서 발생하는 Alert를 Slack으로 전달하기 위해 Alertmanager 연동을 테스트했다.

Alert의 Severity에 따라 Warning과 Critical 알림을 구분하고, Namespace 및 Alert Name을 기준으로 알림을 그룹화하도록 설정했다.

```yaml
route:
  group_by:
    - alertname
    - namespace
    - job

  group_wait: 30s
  group_interval: 5m
  repeat_interval: 12h

  receiver: default

  routes:
    - receiver: slack-notification-warning
      matchers:
        - severity = 'warning'

    - receiver: slack-notification-critical
      matchers:
        - severity = 'critical'
```

Slack 메시지에는 Alert Name, Pod, Namespace, Severity 및 Summary 등의 정보를 포함하도록 설정했다.

또한 동일한 Namespace 및 Alert Name에서 Critical Alert가 발생한 경우 Warning 및 Info Alert를 억제하도록 Inhibition Rule을 구성했다.

### 7.2 운영 알림 구성

Alertmanager와 Slack 연동을 테스트하였으나, 기존 AWS CloudWatch 기반 알림 환경을 유지하여 운영했다.

Worker Node의 CPU, Memory 및 Disk 사용량에 대한 알림은 EC2 기본 메트릭과 CloudWatch Agent를 이용하여 관리했다.

Prometheus와 Grafana는 Kubernetes 및 애플리케이션의 메트릭 수집과 상세 상태 확인에 활용했다.

CloudWatch Agent 및 Alarm 자동화 구성은 [Worker Node 구성 및 운영](../eks/03-worker-node.md) 문서에서 설명한다.

## 8. 배포 및 구성 관리

kube-prometheus-stack Helm Chart와 운영 환경에 맞게 수정한 values를 Git 저장소에서 관리했다.

Argo CD의 Monitoring ApplicationSet을 통해 모니터링 구성 요소를 배포하고 변경 사항을 관리했다.

```mermaid
flowchart LR
    Git[Git Repository] --> ArgoCD[Argo CD]
    ArgoCD --> AS[Monitoring ApplicationSet]
    AS --> Chart[kube-prometheus-stack]
    Chart --> Prometheus[Prometheus]
    Chart --> Grafana[Grafana]
    Chart --> Exporters[Exporters]
```

Prometheus 설정, 메트릭 수집 대상 및 Grafana Dashboard 파일을 Helm Chart와 함께 관리했다.

## 9. 주요 구현 및 운영 경험

- Prometheus 및 Grafana 개별 설치 환경에서 kube-prometheus-stack 기반으로 전환
- Monitoring 전용 Worker Node 배치
- Kubernetes Node, Pod 및 Workload 메트릭 수집
- ServiceMonitor 기반 애플리케이션 메트릭 수집
- additionalScrapeConfigs 기반 외부 시스템 메트릭 수집
- Amazon EBS 기반 Prometheus 메트릭 영속 저장
- Grafana Dashboard 및 Datasource 구성
- Dashboard JSON 파일 및 Provisioning 설정 관리
- Alertmanager 기반 Slack 알림 연동 테스트
- AWS CloudWatch 기반 운영 알림 관리
- Argo CD ApplicationSet 기반 모니터링 구성 관리

## 10. 관련 문서

| 문서 | 주요 내용 |
|---|---|
| [EKS 구축 및 운영](../eks/README.md) | Kubernetes 운영 인프라 |
| [Helm 기반 Application 배포 및 구성 관리](../helm/README.md) | Application Chart 및 ServiceMonitor Template |
| [Argo CD 기반 GitOps](../gitops/README.md) | ApplicationSet 및 배포 관리 |
| [Logging 및 Observability](../observability/README.md) | Loki, Promtail 기반 로그 수집 및 조회 |