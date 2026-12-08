# EC2 기반에서 Self-managed Kubernetes로... 그리고 Amazon EKS로의 전환

## 1. 개요

기존 Amazon EC2 기반으로 운영하던 애플리케이션을 컨테이너 환경으로 전환하기 위해 kubeadm을 이용하여 Kubernetes Cluster를 직접 구축했다.

Kubernetes 환경에서 애플리케이션 배포 및 HPA 기반 자동 확장을 구성하였으며, 기존 AWS Load Balancer와 Kubernetes 워크로드를 연동하는 과정에서 서비스 접근 및 Pod 배치 구조를 검토했다.

이후 AWS 서비스와의 연동 및 Kubernetes 운영 환경을 고려하여 구성 및 운영 편의성을 위해 Amazon EKS로 전환했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 컨테이너 오케스트레이션 | Kubernetes (kubeadm, Amazon EKS) |
| 자동 확장 | HPA, Cluster Autoscaler |
| 네트워크 | ALB, NLB, AWS Load Balancer Controller |
| 배포 및 구성 관리 | Helm, Argo CD |

## 2. 기존 EC2 기반 운영 환경

기존에는 Amazon EC2 인스턴스에서 애플리케이션을 실행하고, AWS Load Balancer 및 자체 API Gateway를 이용하여 서비스 요청을 처리했다.

API Gateway는 각 애플리케이션이 실행되는 EC2의 IP와 Port를 기준으로 요청을 전달하는 구조였다.

```mermaid
flowchart TD
    Client[Client] --> LB[AWS Load Balancer]
    LB --> Gateway[API Gateway]

    Gateway --> A[EC2 - Application A]
    Gateway --> B[EC2 - Application B]
    Gateway --> C[EC2 - Application C]
```

애플리케이션 배포 및 실행 환경을 Kubernetes 기반으로 관리하고, 워크로드의 리소스 사용량에 따른 자동 확장을 적용하기 위해 컨테이너 운영 환경을 구축했다.

## 3. kubeadm 기반 Kubernetes 구축

### 3.1 Self-managed Kubernetes Cluster

Amazon EC2 인스턴스에 kubeadm을 이용하여 Kubernetes Cluster를 직접 구축했다.

Control Plane과 Worker Node를 구성하고, 기존 EC2에서 실행하던 애플리케이션을 Kubernetes 환경에서 실행할 수 있도록 배포 구성을 작성했다.

### 3.2 HPA 구성

애플리케이션의 부하에 따라 Pod Replica 수를 자동으로 조절하기 위해 HPA를 구성했다.

```mermaid
flowchart TD
    A[Application 부하 증가] --> B[HPA]
    B --> C[Deployment Replica 증가]
    C --> D[신규 Pod 생성]
    D --> E[Worker Node Scheduling]
```

Kubernetes 내부에서 HPA를 통해 Pod Replica가 증가하는 것을 확인했다.

### 3.3 AWS Load Balancer 연동

기존 AWS Load Balancer를 Kubernetes 환경과 연동하는 과정에서 새롭게 생성되는 Pod에 트래픽을 동적으로 전달하는 데 어려움이 있었다. 

당시 구성에서는 이를 우회하기 위해 애플리케이션을 특정 Worker Node에 배치하는 방식도 사용했다.

그러나 이러한 방식은 Pod의 배치 위치를 제한하기 때문에 HPA를 통한 Pod 확장과 Kubernetes의 유연한 스케줄링을 함께 활용하기 어려웠다.

애플리케이션이 특정 Worker Node에 종속되지 않고, Pod의 생성 및 삭제 그리고 변경에 따라 Load Balancer의 트래픽 전달 대상그룹도 함께 관리할 수 있는 운영 환경이 필요했다.

## 4. Amazon EKS 전환

### 4.1 전환 배경

Self-managed Kubernetes 환경에서 확인한 운영상의 요구사항을 바탕으로 Amazon EKS로 전환했다.

주요 고려 사항은 다음과 같다.

- AWS Load Balancer와 Kubernetes 워크로드 연동
- 특정 Worker Node에 종속되지 않는 Pod 배치
- HPA 기반 Pod 확장과 트래픽 분산 연계
- AWS 기반 Worker Node 자동 확장
- Kubernetes Control Plane 관리 부담 감소
- AWS IAM 및 스토리지 서비스 연동

### 4.2 AWS Load Balancer Controller 연동

EKS 환경에서는 AWS Load Balancer Controller를 구성하여 Kubernetes Service 및 Ingress와 AWS Load Balancer를 연동했다.

Pod가 생성되거나 재배치되어 IP가 변경되는 경우에도 Kubernetes 리소스를 기준으로 Load Balancer의 Target을 관리할 수 있도록 구성했다.

```mermaid
flowchart TD
    Client[Client] --> ALB[Application Load Balancer]

    Ingress[Kubernetes Ingress] -.-> LBC[AWS Load Balancer Controller]
    Service[Kubernetes Service] -.-> LBC
    LBC -.-> ALB

    subgraph EKS[Amazon EKS]
        subgraph N1[Worker Node 1]
            P1[Application Pod]
        end

        subgraph N2[Worker Node 2]
            P2[Application Pod]
            P3[Application Pod]
        end
    end

    ALB --> P1
    ALB --> P2
    ALB --> P3
```

AWS Load Balancer Controller를 이용하여 Pod 배치 위치와 관계없이 서비스 트래픽을 전달할 수 있도록 구성했다.

### 4.3 기존 API Gateway 연동

기존 API Gateway는 애플리케이션의 IP와 Port를 기준으로 요청을 전달하는 구조였다.

EKS 전환 이후에는 Pod의 IP가 변경될 수 있으므로 Gateway에서 개별 Pod IP를 직접 관리하지 않도록 서비스 호출 구조를 변경했다.

Kubernetes Service와 AWS Internal NLB를 연동하고, Gateway에서는 기존 EC2 IP 대신 Internal NLB의 DNS 이름과 Port를 사용하도록 구성했다.

```mermaid
flowchart TD
    Client[Client] --> Gateway[API Gateway]
    Gateway --> NLB[Internal NLB]

    subgraph EKS[Amazon EKS]
        Service[Kubernetes Service]
        P1[Application Pod 1]
        P2[Application Pod 2]
    end

    Service -. Target 관리 .-> NLB
    NLB --> P1
    NLB --> P2
```

기존 Gateway의 서비스 호출 방식을 크게 변경하지 않고 EKS에서 실행되는 애플리케이션과 연동했다.

세부 구성은 [Networking 및 Load Balancer](./06-network.md) 문서에서 설명한다.

## 5. EKS 기반 운영 환경 구성

EKS 전환 이후에는 기존 애플리케이션의 배포 환경과 Kubernetes 운영에 필요한 플랫폼 구성 요소를 함께 구축했다.

```mermaid
flowchart TD
    A[EC2 기반 서비스 운영] --> B[kubeadm 기반 Kubernetes]
    B --> C[Amazon EKS]

    C --> D[Cluster 및 Worker Node]
    C --> E[Auto Scaling 및 Scheduling]
    C --> F[Networking 및 Storage]
    C --> G[IAM 및 Secret 관리]
    C --> H[Helm 및 GitOps]
    C --> I[Monitoring 및 Logging]
```

| 구분 | 주요 구성 |
|---|---|
| Cluster | Private EKS Cluster, Bastion |
| Worker Node | Self-managed Node, Managed Node Group, Launch Template |
| Auto Scaling | HPA, Cluster Autoscaler, Auto Scaling Group |
| Scheduling | Node Label, Affinity, Taint, Toleration |
| Networking | AWS Load Balancer Controller, ALB, NLB |
| Storage | EBS, EFS, hostPath, S3 |
| Security | IAM, IRSA, External Secrets Operator |
| 배포 관리 | Helm, Jenkins, Argo CD |
| Monitoring | Prometheus, Grafana |
| Logging | Loki, Promtail |

EKS 전환 이후에도 Worker Node 관리, 서비스 로그 저장, Auto Scaling 및 Load Balancer 연동 구조를 운영 환경에 맞게 지속적으로 개선했다.

## 6. 전환 전후 비교

| 구분 | Self-managed Kubernetes | Amazon EKS |
|---|---|---|
| Cluster 구축 | kubeadm 기반 직접 구축 | AWS 관리형 Control Plane |
| Control Plane 관리 | 직접 관리 | AWS 관리 |
| Worker Node | EC2 기반 직접 구성 | Self-managed 및 Managed Node Group |
| Pod 자동 확장 | HPA | HPA |
| Worker Node 자동 확장 | 별도 구성 필요 | ASG 및 Cluster Autoscaler 연동 |
| Load Balancer 연동 | 당시 운영 환경에 맞춘 별도 구성 | AWS Load Balancer Controller |
| 서비스 배치 | 일부 애플리케이션의 노드 배치 제한 | 워크로드별 Scheduling 정책 |
| AWS 서비스 연동 | 개별 구성 | IAM, CSI Driver 등 EKS 연동 구성 |

kubeadm 기반 Kubernetes 구축 경험을 바탕으로 AWS 환경에서 서비스 배포 및 운영에 필요한 구성 요소를 Amazon EKS에 적용했다.

이후 애플리케이션별 Helm Chart를 작성하고, Jenkins 및 Argo CD를 이용한 배포 자동화 환경과 Prometheus, Grafana, Loki 기반 모니터링 및 로그 관리 환경을 구축했다.

## 7. 관련 문서

| 문서 | 주요 내용 |
|---|---|
| [EKS Cluster 구성](./02-cluster.md) | Private Cluster, 인증 및 Add-on |
| [Worker Node 구성 및 운영](./03-worker-node.md) | Node Group, Launch Template, User Data |
| [Auto Scaling 및 Scheduling](./04-scaling.md) | HPA, Cluster Autoscaler, Pod 배치 정책 |
| [Storage 구성 및 운영](./05-storage.md) | EBS, EFS, hostPath, 로그 백업 |
| [Networking 및 Load Balancer](./06-networking.md) | ALB, NLB, Ingress, API Gateway 연동 |
| [Security 및 Secret 관리](./07-security.md) | IAM, IRSA, Secret 관리 |