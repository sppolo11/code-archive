# Loki & Promtail 기반 Logging

## 1. 개요

Amazon EKS에서 실행되는 애플리케이션의 로그를 중앙에서 수집하고 조회하기 위해 Loki와 Promtail을 구축했다.

Promtail을 DaemonSet으로 배포하여 Worker Node에 저장된 애플리케이션 로그를 수집하고, Loki와 Amazon S3를 이용하여 로그를 저장하도록 구성했다.

Grafana에서 Namespace, Service 및 로그 유형별로 로그를 검색할 수 있도록 구성하여 개별 서버나 Pod에 접속하지 않고도 애플리케이션 로그를 확인할 수 있도록 했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 로그 수집 | Promtail |
| 로그 저장 및 조회 | Grafana Loki |
| 시각화 | Grafana |
| 로그 조회 언어 | LogQL |
| Object Storage | Amazon S3 |
| Persistent Storage | Amazon EBS |
| 배포 관리 | Helm, Argo CD |

## 2. 로그 수집 아키텍처

```mermaid
flowchart TD
    subgraph EKS[Amazon EKS]
        subgraph AppNodes[Application Worker Nodes]
            App[Application Pods]
            Logs["hostPath /logs"]
            Promtail[Promtail DaemonSet]

            App --> Logs
            Logs --> Promtail
        end

        subgraph LokiNodes[Loki Worker Node Group]
            Gateway[Loki Gateway]
            Write[Write]
            Read[Read]
            Backend[Backend]
            Cache[Chunks / Results Cache]

            Gateway --> Write
            Gateway --> Read
            Read <--> Cache
        end

        Grafana[Grafana]
        Promtail --> Gateway
        Grafana --> Gateway
    end

    Write --> S3[(Amazon S3)]
    Read --> S3
    Read --> Write
    Backend --> S3

    Write --> EBS[(Amazon EBS)]
    Backend --> EBS
```

Promtail에서 애플리케이션 로그를 수집하여 Loki Gateway로 전달하고, Loki에서는 로그 수신 및 저장, 조회, 보관 정책 관리를 각각의 구성 요소에서 처리하도록 구성했다.

## 3. Loki 구성

### 3.1 Simple Scalable Deployment

Loki는 Simple Scalable 방식으로 구성하여 Write, Read, Backend의 역할을 분리했다.

| 구성 요소 | 역할 |
|---|---|
| Gateway | 로그 수신 및 조회 요청 라우팅 |
| Write | 로그 수신, Chunk 생성 및 저장 |
| Read | LogQL 쿼리 처리 및 로그 조회 |
| Backend | Index 관리 및 Compactor 기반 Retention 처리 |
| Chunks Cache | 로그 Chunk 캐싱 |
| Results Cache | 쿼리 결과 캐싱 |

```yaml
deploymentMode: SimpleScalable

backend:
  replicas: 1

read:
  replicas: 1

write:
  replicas: 1

singleBinary:
  replicas: 0
```

Write, Read, Backend를 각각 하나의 Replica로 구성했다.

로그 수신과 조회를 별도의 구성 요소에서 처리하고, 각 구성 요소의 리소스 설정을 개별적으로 관리했다.

### 3.2 Amazon S3 기반 로그 저장

Loki의 로그 데이터와 Index를 저장하기 위해 Amazon S3를 사용했다.

```yaml
loki:
  schemaConfig:
    configs:
      - from: 2024-04-01
        store: tsdb
        object_store: s3
        schema: v13
        index:
          prefix: index_
          period: 24h

  storage:
    type: s3
    bucketNames:
      chunks: "<LOKI_S3_BUCKET>"
    s3:
      region: ap-northeast-2
      signatureVersion: v4
      s3ForcePathStyle: false
      insecure: false
```

| 구분 | 설정 |
|---|---|
| Index Store | TSDB |
| Schema | v13 |
| Object Storage | Amazon S3 |
| Index Period | 24h |

로그 저장소를 Worker Node의 로컬 디스크와 분리하고, Loki에서 수집한 로그를 S3에 저장하도록 구성했다.

### 3.3 Persistent Volume 구성

Write 및 Backend 구성 요소의 로컬 작업 데이터를 유지하기 위해 Amazon EBS 기반 Persistent Volume을 구성했다.

```yaml
write:
  persistence:
    enabled: true
    volumeClaimsEnabled: true
    size: 20Gi
    storageClass: gp3
    accessModes:
      - ReadWriteOnce

backend:
  persistence:
    enabled: true
    volumeClaimsEnabled: true
    size: 20Gi
    storageClass: gp3
    accessModes:
      - ReadWriteOnce

read:
  persistence:
    volumeClaimsEnabled: false
```

로그 데이터의 저장소는 Amazon S3를 사용하고, Write 및 Backend에서 필요한 로컬 데이터는 EBS에 저장하도록 구성했다.

### 3.4 로그 보관 정책

Loki에서 조회하는 로그의 보관 기간은 3일로 설정했다.

Compactor를 이용하여 보관 기간이 지난 로그를 정리하도록 구성했다.

```yaml
loki:
  compactor:
    retention_enabled: true
    delete_request_store: s3
    retention_delete_delay: 2h
    retention_delete_worker_count: 20

  limits_config:
    retention_period: 3d
```

Loki의 로그 조회 환경과 별도로 장기 보관이 필요한 애플리케이션 로그는 S3 로그 백업 자동화를 통해 관리했다.

로그 백업 및 정리 방식은 [Storage 구성 및 운영](../eks/05-storage.md) 문서에서 설명한다.

### 3.5 로그 수신 및 조회 설정

로그 수신 과정에서 생성되는 Chunk의 압축 방식과 저장 주기를 설정했다.

```yaml
loki:
  ingester:
    chunk_encoding: snappy
    chunk_idle_period: 3m
    chunk_retain_period: 30s
    max_chunk_age: 1h
```

로그 조회 과정에서는 Chunks Cache와 Results Cache를 구성하고, Querier의 동시 처리 수를 설정했다.

```yaml
loki:
  querier:
    max_concurrent: 16

chunksCache:
  enabled: true
  replicas: 1
  batchSize: 16
  parallelism: 20
  defaultValidity: 10m
```

로그 수신, 조회 및 캐시 관련 설정을 Helm values에서 관리했다.

## 4. Promtail 구성

### 4.1 DaemonSet 기반 로그 수집

Promtail은 DaemonSet으로 구성하여 애플리케이션이 실행되는 Worker Node에서 로그를 수집하도록 했다.

```yaml
daemonset:
  enabled: true

deployment:
  enabled: false
```

Node Affinity를 이용하여 로그 수집이 필요한 애플리케이션 Worker Node에 Promtail을 배치했다.

### 4.2 hostPath 기반 애플리케이션 로그 수집

애플리케이션 로그는 Worker Node의 `/logs` 경로에 저장하도록 구성했다.

Promtail에서 해당 경로를 읽을 수 있도록 hostPath Volume을 추가하고 ReadOnly로 Mount했다.

```yaml
extraVolumes:
  - name: logs
    hostPath:
      path: /logs
      type: DirectoryOrCreate

extraVolumeMounts:
  - name: logs
    mountPath: /logs
    readOnly: true
```

애플리케이션 Pod와 Promtail이 Worker Node의 로그 경로를 공유하도록 구성하여, 별도의 로그 수집용 Sidecar를 애플리케이션마다 배치하지 않고도 파일 기반 로그를 수집할 수 있도록 했다.

### 4.3 로그 유형별 수집 설정

애플리케이션에서 생성하는 로그의 유형과 저장 경로에 따라 Promtail의 scrapeConfigs를 구분했다.

| 로그 유형 | 수집 경로 |
|---|---|
| OMS Log | `/logs/omsLog/*/*/oms*.log` |
| Standard Log | `/logs/std/*/*/std*.log` |
| Call Log | `/logs/callLog/*/*/call*.log` |
| Tomcat Catalina Log | `/logs/tomcat/*/*/catalina.*` |

로그 파일 경로에서 Namespace, Service 및 파일명을 추출하여 Loki Label로 등록하도록 구성했다.

```yaml
config:
  snippets:
    scrapeConfigs: |
      - job_name: std
        static_configs:
          - targets: ["localhost"]
            labels:
              log_type: std
              __path__: /logs/std/*/*/std*.log

        pipeline_stages:
          - regex:
              source: filename
              expression: "/logs/std/(?P<namespace>[^/]+)/(?P<service>[^/]+)/(?P<file_name>[^/]+)$"

          - labels:
              namespace:
              service:
              file_name:
```

파일 경로를 기반으로 Label을 구성하여 Grafana에서 서비스 및 로그 유형별로 검색할 수 있도록 했다.

### 4.4 로그 수집 위치 관리

Promtail이 로그 파일을 읽은 위치를 유지하기 위해 positions 파일을 Worker Node에 저장하도록 구성했다.

```yaml
config:
  positions:
    filename: /run/promtail/positions.yaml

defaultVolumes:
  - name: run
    hostPath:
      path: /run/promtail

defaultVolumeMounts:
  - name: run
    mountPath: /run/promtail
```

Promtail Pod가 재생성되더라도 동일한 Worker Node에서는 기존 로그 수집 위치를 참조할 수 있도록 구성했다.

## 5. Grafana 로그 조회

Grafana에 Loki Datasource를 추가하여 애플리케이션 로그를 조회하도록 구성했다.

Promtail에서 설정한 Label을 기반으로 Namespace, Service 및 로그 유형별로 조회 대상을 구분했다.

### LogQL 조회 예시

특정 서비스의 Standard Log 조회

```logql
{namespace="application", service="api-service", log_type="std"}
```

특정 서비스의 ERROR 로그 검색

```logql
{namespace="application", service="api-service"} |= "ERROR"
```

애플리케이션 로그를 확인하기 위해 개별 Worker Node 또는 Pod에 직접 접속해야 하는 작업을 줄이고, Grafana에서 로그를 검색할 수 있도록 했다.

## 6. Loki OOMKilled 대응 및 운영 개선

### 6.1 문제 발생

Grafana에서 장기간의 로그를 조회하거나 많은 양의 로그를 검색할 때 Loki Pod에 OOMKilled가 발생하는 문제가 있었다.

초기에는 Loki Helm Chart의 Memory Requests 및 Limits를 단계적으로 조정하며 대응했다.

### 6.2 Loki 전용 Worker Node 구성

로그 조회 시 발생하는 메모리 사용량을 고려하여 메모리 최적화 인스턴스인 r5.large 기반의 Loki 전용 EKS Node Group을 구성했다.

전용 Worker Node에 Label과 Taint를 적용하고, Loki Helm Chart에는 nodeSelector와 tolerations를 설정했다.

```yaml
nodeSelector:
  node-role: loki

tolerations:
  - key: loki
    value: "true"
    effect: NoSchedule
```

Read, Write, Backend, Gateway 및 Cache 구성 요소에 해당 배치 정책을 적용하여 일반 애플리케이션과 Loki의 실행 영역을 분리했다.

### 6.3 구성 요소별 리소스 설정

Loki 구성 요소의 역할에 따라 CPU 및 Memory Requests/Limits를 개별적으로 관리했다.

기존 Helm Chart의 주요 Memory 설정은 다음과 같다.

| 구성 요소 | Memory Request | Memory Limit |
|---|---:|---:|
| Read | 2Gi | 4Gi |
| Write | 1Gi | 2Gi |
| Backend | 2Gi | 4Gi |
| Chunks Cache | 2Gi | 4Gi |
| Results Cache | 128Mi | 256Mi |
| Gateway | 128Mi | 256Mi |

### 6.4 로그 조회 방식 개선

인프라 리소스 조정과 함께 로그 조회 방식도 개선했다.

- 필요한 시간 범위를 지정하여 로그 조회
- Namespace 및 Service Label을 이용한 조회 대상 제한
- 필요한 로그 유형 및 검색 조건 지정
- 불필요하게 긴 기간의 로그를 한 번에 조회하는 작업 최소화
- 개발자에게 로그 조회 방식 안내

단순히 메모리 용량을 늘리는 것뿐 아니라 실제 로그 조회 과정에서 불필요한 처리량을 줄이는 방향으로 운영 방식을 변경했다.

### 6.5 개선 결과 및 비용 관리

Loki 전용 Worker Node 구성, Memory Requests/Limits 조정 및 로그 조회 방식 개선 이후 OOMKilled 발생 빈도가 감소했다.

Loki 전용 Worker Node는 지속적으로 운영되는 인프라였기 때문에 r5.large 인스턴스에 대해 1년 약정 EC2 Reserved Instance를 구매하여 운영 비용을 관리했다.

## 7. 배포 및 구성 관리

Loki와 Promtail의 Helm Chart를 Git 저장소에서 관리하고, Argo CD의 Observability ApplicationSet을 통해 배포했다.

```mermaid
flowchart LR
    Git[Git Repository] --> ArgoCD[Argo CD]
    ArgoCD --> AS[Observability ApplicationSet]
    AS --> Loki[Loki Helm Chart]
    AS --> Promtail[Promtail Helm Chart]
```

Loki의 저장소, 보관 정책, 리소스 설정과 Promtail의 로그 수집 경로 및 Label 설정을 Helm values에서 관리했다.

## 8. 주요 구현 및 운영 경험

- Loki Simple Scalable 기반 로그 수집 및 조회 환경 구축
- Amazon S3 기반 로그 저장 및 TSDB Index 구성
- Compactor 기반 로그 보관 정책 관리
- Promtail DaemonSet 및 hostPath 기반 애플리케이션 로그 수집
- 파일 경로와 정규표현식을 활용한 로그 Label 구성
- Grafana 및 LogQL 기반 서비스별 로그 조회
- Loki OOMKilled 대응 및 전용 Worker Node 구성
- 구성 요소별 리소스 설정 및 로그 조회 방식 개선
- EC2 Reserved Instance를 활용한 운영 비용 관리
- Argo CD 기반 로그 수집 환경 배포 및 구성 관리

## 9. 관련 문서

| 문서 | 주요 내용 |
|---|---|
| [EKS 구축 및 운영](../eks/README.md) | Kubernetes 운영 인프라 |
| [Worker Node 구성](../eks/03-worker-node.md) | Worker Node 및 Node Group 구성 |
| [Auto Scaling 및 Scheduling](../eks/04-scaling.md) | Node Affinity, Taint 및 Toleration |
| [Storage 구성 및 운영](../eks/05-storage.md) | hostPath 및 S3 로그 백업 |
| [Monitoring](../monitoring/README.md) | Prometheus 및 Grafana 모니터링 |
| [Argo CD 기반 GitOps](../gitops/README.md) | Helm Chart 및 ApplicationSet 관리 |