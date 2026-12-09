# EKS Auto Scaling 및 Scheduling

## 1. 개요

애플리케이션의 Pod 수를 자동으로 조절하기 위해 HPA를 구성하고, Worker Node의 추가 및 삭제를 자동화하기 위해 Cluster Autoscaler를 구성했다.

기존 Reserved Instance 구매 현황과 서비스별 리소스 사용 특성에 따라 노드 그룹을 분리하고, Node Affinity와 Taint/Toleration을 이용하여 서비스별 Pod 배치 위치를 관리했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| Pod 자동 확장 및 축소 | Horizontal Pod Autoscaler |
| Node 자동 확장 및 축소 | Cluster Autoscaler |
| CPU 및 Memory 사용량 수집 | Metrics Server |
| 노드 관리 | EKS Managed Node Group, ASG |
| Pod 배치 관리 | Label, Node Affinity, Taint, Toleration |
| 배포 | Helm |

## 2. Auto Scaling 구성

HPA를 이용하여 애플리케이션의 Pod 수를 조절하고, 기존 Worker Node의 리소스 부족으로 신규 Pod를 배치할 수 없는 경우 Cluster Autoscaler를 통해 노드가 자동으로 Scale-out 되도록 구성했다.

```mermaid
flowchart TD
    A[애플리케이션 리소스 사용량 증가] --> B[HPA]
    B --> C[Pod Replica 증가]
    C --> D{Pod 배치 가능 여부}
    D -->|가능| E[기존 노드에 배치]
    D -->|리소스 부족| F[Unschedulable Pod]
    F --> G[Cluster Autoscaler]
    G --> H[ASG Desired Capacity 증가]
    H --> I[Worker Node 추가]
    I --> J[Pod 배치]
```

### 2.1 Horizontal Pod Autoscaler

Metrics Server에서 수집한 리소스 메트릭을 기반으로 애플리케이션의 Replica 수를 자동으로 조절한다.

HPA는 CPU 및 Memory 사용률을 기준으로 동작할 수 있으며, Resource Utilization 방식에서는 Pod의 Requests 대비 실제 사용량을 기준으로 Replica 수를 계산한다.

### 2.2 Cluster Autoscaler

Cluster Autoscaler를 Helm Chart로 배포하고 AWS Auto Scaling Group과 연동했다.

Auto Scaling Group(ASG)에 설정된 AWS 태그를 기반으로 Cluster Autoscaler가 관리 대상 노드 그룹을 자동으로 인식하도록 구성했다.

**AWS Auto Scaling Group 태그 예시**

| Key | Value |
|---|---|
| `k8s.io/cluster-autoscaler/enabled` | `true` |
| `k8s.io/cluster-autoscaler/<CLUSTER_NAME>` | `owned` |

**Cluster Autoscaler Helm 설정**

```yaml
cloudProvider: aws
awsRegion: ap-northeast-2

autoDiscovery:
  clusterName: <CLUSTER_NAME>
  tags:
    - k8s.io/cluster-autoscaler/enabled
    - k8s.io/cluster-autoscaler/{{ .Values.autoDiscovery.clusterName }}
```

Cluster Autoscaler는 AWS API를 통해 ASG를 조회하고, 지정된 태그가 있는 ASG를 관리 대상에 포함한다.

신규 노드 그룹을 추가할 때도 해당 ASG에 태그를 설정하면 Cluster Autoscaler의 별도 설정 변경 없이 관리 대상에 포함할 수 있다.

## 3. Cluster Autoscaler 운영 정책

### 3.1 Scale-out

Pod의 Resource Requests와 Node Affinity, Toleration 등의 배치 조건을 확인하고, 해당 Pod를 배치할 수 있는 노드 그룹의 ASG Desired Capacity를 증가시킨다.

여러 노드 그룹에서 Scale-out이 가능한 경우 Pod 배치 후 남는 CPU 및 Memory 리소스가 가장 적은 노드 그룹을 우선 선택하기 위해 `least-waste` 전략을 적용했다.

```yaml
extraArgs:
  expander: least-waste
```

### 3.2 Scale-in

불필요한 Worker Node를 자동으로 정리하기 위해 Scale-down 기능을 활성화했다.

노드의 Allocatable 리소스 대비 Pod의 CPU 및 Memory Requests 비율이 각각 40% 미만인 경우 Scale-down 후보가 된다.

| 설정 | 적용 값 |
|---|---|
| expander | least-waste |
| scale-down-enabled | true |
| scale-down-utilization-threshold | 0.4 |
| balance-similar-node-groups | true |
| skip-nodes-with-local-storage | false |

Scale-down은 실제 CPU 및 Memory 사용량이 아닌 Pod의 Resource Requests를 기준으로 판단하기 때문에, Requests가 과도하게 설정되어 있으면 실제 사용량이 낮더라도 노드가 축소되지 않을 수 있다.

Scale-down 후보가 되더라도 기존 Pod를 다른 노드에 배치할 수 없거나 PodDisruptionBudget 등의 제약이 있는 경우 노드가 삭제되지 않을 수 있다.
(*PodDisruptionBudget : 노드 점검이나 교체 과정에서 서비스의 Pod가 한꺼번에 종료되는 것을 제한하는 Kubernetes 리소스)

### 3.3 Scale-down 시간 설정

노드 추가 직후 다시 삭제되거나 일시적인 Pod 수 감소로 노드가 삭제되는 것을 방지하기 위해 Scale-down 관련 시간 설정을 검토했다.

| 설정 | 설명 |
|---|---|
| `scale-down-delay-after-add` | 노드 추가 후 Scale-down 판단을 유예하는 시간 |
| `scale-down-unneeded-time` | 불필요한 노드로 판단된 이후 삭제 후보가 되기까지의 시간 |

### 3.4 운영 상태 확인

Cluster Autoscaler의 동작 상태는 ConfigMap을 통해 확인하고, 노드 추가 및 삭제 여부와 Scale-down이 제한되는 원인은 로그를 통해 확인했다.

```yaml
extraArgs:
  logtostderr: true
  stderrthreshold: info
  v: 4
  write-status-configmap: true
  status-config-map-name: cluster-autoscaler-status
```

## 4. 노드 그룹 분리 및 Scheduling

### 4.1 노드 그룹 분리

서비스 용도에 따라 Managed Node Group을 분리했다.

기존 Reserved Instance 구매 현황과 서비스별 CPU 및 Memory 사용 특성에 맞춰 Instance Type을 선택했다.

- 서비스 용도별 Managed Node Group 구성
- 노드 그룹별 Instance Type 및 Launch Template 관리
- T 계열(Burstable) 및 M 계열(General Purpose) 인스턴스 구분
- 노드 그룹별 최소 및 최대 노드 수 설정

### 4.2 Label 및 Taint

Managed Node Group에 Kubernetes Label과 Taint를 설정했다.

Cluster Autoscaler를 통해 Worker Node가 추가되더라도 동일한 Label과 Taint가 적용되므로 노드마다 별도로 설정할 필요가 없다.

### 4.3 Node Affinity 및 Toleration

서비스별 Helm Chart에 Node Affinity와 Toleration을 설정하여 Pod가 배치 할 노드를 관리했다.

- Node Affinity를 이용한 서비스별 노드 그룹 지정
- Taint를 이용한 다른 서비스의 Pod 배치 제한
- Toleration을 이용한 지정된 Taint 허용
- 서비스별 CPU 및 Memory Resource Requests 설정
