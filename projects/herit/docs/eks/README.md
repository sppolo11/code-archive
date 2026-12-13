# Amazon EKS 구축 및 운영

## 1. 개요

EC2 기반으로 운영하던 애플리케이션을 Kubernetes 환경으로 전환했다.

초기에는 kubeadm을 이용하여 Kubernetes Cluster를 직접 구성했으며, 이후 Amazon EKS로 전환했다.

EKS 전환 이후 Cluster 및 Worker Node 구성, Auto Scaling, 서비스별 Pod 배치 관리, 네트워크, 스토리지, AWS 접근 권한 및 Secret 관리 환경을 구축했다.

운영 과정에서 Worker Node 생성 방식, 서비스 로그 저장 및 백업 구조, Load Balancer 연동 방식 등을 개선했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 컨테이너 오케스트레이션 | Kubernetes, Amazon EKS |
| Worker Node | Amazon EC2, AL2023, Managed Node Group |
| 네트워크 | Amazon VPC, ALB, NLB, AWS Load Balancer Controller |
| Auto Scaling | HPA, Cluster Autoscaler, Auto Scaling Group |
| 스토리지 | Amazon EBS, EFS, S3, hostPath |
| AWS 접근 권한 | AWS IAM, IRSA, EKS Pod Identity |
| Secret 관리 | AWS Secrets Manager, External Secrets Operator, Reloader |
| 배포 | Helm, Argo CD |

## 2. EKS 주요 구성 요소

```mermaid
flowchart TB
    Admin[Administrator] --> Bastion[Bastion Host]
    Bastion --> API[EKS Private API Endpoint]

    Client[External Client] --> ELB[ALB / NLB]
    Gateway[API Gateway] --> NLB[Internal NLB]

    subgraph EKS[Amazon EKS]
        API

        subgraph Private[Private Subnet]
            Platform[Platform Node Group]
            Service[Application Node Group]

            Platform --> ArgoCD[Argo CD]
            Platform --> Monitoring[Monitoring / Logging]

            Service --> App[Application Pods]
            Service --> Logs[Node Local Logs]
            Logs --> DaemonSet[Log Sync DaemonSet]

            HPA[HPA] --> App
            CA[Cluster Autoscaler] --> ASG[Auto Scaling Group]
            ASG --> Service

            ESO[External Secrets Operator] --> Secret[Kubernetes Secret]
            Secret --> App
        end
    end

    ELB --> App
    NLB --> App

    Platform --> Storage[EBS / EFS]
    DaemonSet --> S3[Amazon S3]
    ESO --> SM[AWS Secrets Manager]
```

## 3. 주요 구현 및 운영 경험

- kubeadm 기반 Kubernetes에서 Amazon EKS로 전환 및 Private Cluster 구성
- Managed Node Group 전환 및 Launch Template User Data 기반 Worker Node 초기화 자동화
- HPA와 Cluster Autoscaler를 이용한 자동 확장 및 Node Affinity, Taint/Toleration을 이용한 서비스별 Pod 배치 관리
- EFS → EBS → hostPath 기반 서비스 로그 저장 구조 개선 및 DaemonSet을 이용한 S3 로그 백업 자동화
- AWS Load Balancer Controller를 이용한 ALB/NLB 구성, Ingress Group 적용 및 기존 API Gateway 연동
- IRSA 및 EKS Pod Identity를 이용한 서비스별 AWS 접근 권한 관리
- AWS Secrets Manager, External Secrets Operator 및 Reloader를 이용한 Secret 관리 및 변경 사항 자동 반영

## 4. 상세 문서

| 문서 | 주요 내용 |
|---|---|
| [Kubernetes 및 EKS 마이그레이션](./01-migration.md) | EC2에서 Kubernetes 및 EKS로 전환한 과정 |
| [EKS Cluster 구성](./02-cluster.md) | Cluster 구성, Private Endpoint, 인증, Add-on |
| [Worker Node 구성 및 운영](./03-worker-node.md) | Node Group, Launch Template, User Data, 노드 교체 |
| [Auto Scaling 및 Scheduling](./04-scaling.md) | HPA, Cluster Autoscaler, Scale-down, Pod 배치 관리 |
| [Storage 구성 및 운영](./05-storage.md) | EBS, EFS, 로그 저장 구조 변경, S3 로그 백업 |
| [Network 및 Load Balancer](./06-network.md) | ALB, NLB, Ingress, 서비스 연동 및 장애 해결 |
| [Security 및 Secret 관리](./07-security.md) | IAM, IRSA, Pod Identity, External Secrets, Reloader |

CI/CD, Helm Chart, GitOps, Monitoring 및 Logging 구성은 각 업무 영역의 상세 문서에서 별도로 설명한다.