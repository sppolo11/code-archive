# EKS Auto Scaling 및 Scheduling

## 1. 개요

애플리케이션의 리소스 사용량에 따라 Pod 수를 자동으로 조절할 수 있도록 HPA를 구성하고, Pod 배치에 필요한 노드가 부족하거나 불필요한 노드가 발생하는 경우 Worker Node 수를 조절할 수 있도록 Cluster Autoscaler를 구성했다.

서비스 특성과 기존 Reserved Instance 구매 현황을 고려하여 노드 그룹을 분리하고, Node Affinity와 Taint/Toleration을 이용하여 서비스별 Pod 배치 위치를 관리했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| Pod 자동 확장 및 축소 | Horizontal Pod Autoscaler |
| Node 자동 확장 및 축소 | Cluster Autoscaler |
| 메트릭 수집 | Metrics Server |
| 노드 관리 | EKS Managed Node Group, ASG |
| Pod 배치 관리 | Label, Node Affinity, Taint, Toleration |
| 배포 | Helm |

## 2. Auto Scaling 구성

HPA를 이용하여 애플리케이션의 Pod 수를 조절하고, 기존 Worker Node의 리소스가 부족하여 Pod를 배치하지 못하는 경우 Cluster Autoscaler를 통해 노드를 추가하는 방식으로 구성했다.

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

Metrics Server를 통해 수집한 CPU 및 Memory 사용량 등의 리소스 메트릭을 기반으로 HPA가 애플리케이션의 Replica 수를 조절하도록 구성했다.

Pod 수가 증가하면서 기존 Worker Node에 새로운 Pod를 배치할 수 없는 경우 Cluster Autoscaler를 통해 노드를 추가하도록 구성했다.

### 2.2 Cluster Autoscaler

Cluster Autoscaler를 Helm Chart로 배포하고 AWS Auto Scaling Group과 연동했다.

ASG 태그 기반 Auto Discovery를 이용하여 관리 대상 노드 그룹을 자동으로 인식하도록 설정했다.

```yaml
cloudProvider: aws
awsRegion: ap-northeast-2

autoDiscovery:
  clusterName: <CLUSTER_NAME>
  tags:
    - k8s.io/cluster-autoscaler/enabled
    - k8s.io/cluster-autoscaler/{{ .Values.autoDiscovery.clusterName }}
```

노드 그룹별 최소 및 최대 노드 수는 Managed Node Group에서 설정하고, Cluster Autoscaler는 해당 범위 내에서 ASG의 Desired Capacity를 조절하도록 구성했다.

## 3. Cluster Autoscaler 운영 정책

### 3.1 Scale-out

Pod의 Resource Requests와 Node Affinity, Toleration 등의 배치 조건을 충족하는 노드가 없는 경우 Cluster Autoscaler가 확장 가능한 노드 그룹을 선택하여 Worker Node를 추가하도록 구성했다.

노드 그룹 선택 전략으로 `least-waste`를 사용하여 신규 노드에 Pod를 배치한 이후 남는 CPU 및 Memory 리소스가 적은 노드 그룹을 우선 선택하도록 설정했다.

### 3.2 Scale-in

불필요한 Worker Node를 정리하기 위해 Scale-down을 활성화하고, 노드의 Allocatable 리소스 대비 Pod의 Resource Requests 비율을 기준으로 축소 후보를 판단하도록 설정했다.

| 설정 | 적용 값 |
|---|---|
| expander | least-waste |
| scale-down-enabled | true |
| scale-down-utilization-threshold | 0.4 |
| balance-similar-node-groups | true |
| skip-nodes-with-local-storage | false |

Scale-down 후보를 판단할 때 실제 CPU 및 Memory 사용량이 아닌 Pod의 Resource Requests를 기준으로 리소스 사용률을 계산하므로 서비스별 Requests 설정도 함께 고려했다.

축소 후보로 선정된 노드의 Pod를 다른 노드에 배치할 수 있는지, Pod 이동을 제한하는 조건이 있는지에 따라 실제 노드 삭제 여부가 결정된다.

### 3.3 Scale-down 시간 정책

노드 추가 이후 Scale-down 판단을 유예하는 시간과 축소 후보로 판단된 노드의 대기 시간을 검토했다.

일시적인 Pod 수 변화로 Worker Node가 빈번하게 추가되거나 삭제되는 것을 방지하기 위해 축소 후보 상태가 일정 시간 유지된 이후 노드를 정리하는 방향으로 설정했다.

### 3.4 운영 상태 확인

Cluster Autoscaler의 동작 상태를 ConfigMap에 기록하도록 설정하고, 로그를 통해 노드 추가 및 삭제 여부와 판단 근거를 확인했다.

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

기존 Reserved Instance 구매 현황과 애플리케이션, 모니터링, 로그 처리 등 서비스별 리소스 사용 특성을 고려하여 노드 그룹을 분리했다.

- 서비스 용도별 Managed Node Group 구성
- 노드 그룹별 Instance Type 및 Launch Template 관리
- CPU 사용 특성에 따른 T 계열(Burstable) 및 M 계열(General Purpose) 인스턴스 구분
- 노드 그룹별 최소 및 최대 노드 수 관리
- 노드 그룹별 Scale-out 및 Scale-in

### 4.2 Label 및 Taint

Managed Node Group 생성 시 Kubernetes Label과 Taint를 설정하여 신규 Worker Node에도 동일한 설정이 적용되도록 구성했다.

노드가 추가될 때마다 Label과 Taint를 수동으로 설정할 필요가 없으며, Cluster Autoscaler를 통해 노드가 추가되는 경우에도 기존 Pod 배치 정책을 유지할 수 있도록 했다.

### 4.3 Node Affinity 및 Toleration

Helm Chart에서 서비스별 Node Affinity와 Toleration을 설정하여 각 서비스의 Pod가 지정된 노드 그룹에 배치되도록 구성했다.

- Node Affinity를 이용한 서비스별 Pod 배치 조건 설정
- Taint 및 Toleration을 이용한 전용 노드 그룹 관리
- 서비스별 CPU 및 Memory Resource Requests 설정
- Cluster Autoscaler의 노드 추가 시 Pod 배치 조건 반영

## 5. 운영 시 고려 사항

HPA와 Cluster Autoscaler를 운영하면서 Pod의 리소스 설정, 노드 그룹별 확장 범위, Pod 배치 조건 및 인프라 운영 비용을 함께 고려했다.

- Pod Resource Requests와 노드의 Allocatable 리소스
- 노드 그룹별 최소 및 최대 노드 수
- Pod의 Node Affinity 및 Toleration 조건
- ASG Auto Discovery 태그
- PodDisruptionBudget에 따른 노드 축소 제약
- 노드 삭제 시 로컬 스토리지 및 로그 데이터 보존
- Reserved Instance 활용과 추가 노드 생성에 따른 운영 비용
