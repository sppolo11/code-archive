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

## 2. 전체 아키텍처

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

### 3.1 EKS Cluster 구성

- EC2 기반 Kubernetes 환경에서 Amazon EKS로 전환
- Private API Endpoint 및 Bastion을 이용한 Cluster 접근 구성
- IAM Role 및 Cluster 권한 관리
- EKS Add-on 구성 및 Kubernetes 버전 업그레이드

### 3.2 Worker Node 구성 및 운영

- Self-managed Node에서 Managed Node Group으로 변경
- Custom AMI에서 EKS Optimized AMI 및 Launch Template User Data 방식으로 변경
- 사용자 및 그룹 설정, 스토리지 마운트, CloudWatch Agent 설치 및 노드 초기화 자동화
- 서비스 용도 및 Reserved Instance 구매 현황에 따른 Node Group 구성
- Kubernetes 버전 업그레이드에 따른 Worker Node 교체

### 3.3 Auto Scaling 및 Scheduling

- HPA와 Cluster Autoscaler를 이용한 Pod 및 Worker Node 자동 확장 및 축소
- ASG 태그를 이용한 Auto Discovery 구성
- Node Group별 최소 및 최대 노드 수와 Scale-down 정책 설정
- Node Label, Node Affinity, Taint/Toleration을 이용한 서비스별 Pod 배치 관리
- 서비스 사용량 및 EC2 운영 비용에 따른 Auto Scaling 정책 조정

### 3.4 스토리지 및 로그 관리

- EBS gp3 StorageClass 및 EFS 공유 스토리지 구성
- EFS 로그 출력 지연 문제로 서비스 로그 저장 방식을 EBS로 변경
- CSI 컴포넌트의 메모리 사용량 증가 및 재시작 문제에 대응하여 CronJob을 DaemonSet으로 변경
- 서비스 로그 저장 방식을 CSI 기반에서 hostPath 방식으로 변경
- User Data를 이용한 Worker Node 스토리지 마운트 자동화
- DaemonSet을 이용한 S3 로그 백업 및 로컬 로그 정리 자동화

### 3.5 네트워크 및 서비스 연동

- AWS Load Balancer Controller를 이용한 ALB 및 NLB 구성
- Internal NLB를 이용한 기존 API Gateway와 EKS 서비스 연동
- Ingress Group을 이용한 서비스별 ALB 공유
- EIP + NLB + ALB 기반 Argo CD 접근 구성
- ACM 인증서 연동 및 Health Check 설정
- NLB 재생성에 따른 DNS 주소 변경 및 서비스 호출 장애 해결

### 3.6 AWS 접근 권한 및 Secret 관리

- IRSA를 이용한 서비스별 IAM Role 및 ServiceAccount 구성
- EKS Pod Identity를 이용한 AWS 접근 권한 구성
- AWS Secrets Manager와 External Secrets Operator 연동
- ClusterExternalSecret 및 Namespace Label을 이용한 공통 Secret 배포
- Secret 관리를 위한 Helm Custom Template 작성
- Reloader를 이용한 Secret 변경 시 애플리케이션 자동 재배포

## 4. 상세 문서

| 문서 | 주요 내용 |
|---|---|
| [Kubernetes 및 EKS 마이그레이션](./01-migration.md) | EC2에서 Kubernetes 및 EKS로 전환한 과정 |
| [EKS Cluster 구성](./02-cluster.md) | Cluster 구성, Private Endpoint, 인증, Add-on |
| [Worker Node 구성 및 운영](./03-worker-node.md) | Node Group, Launch Template, User Data, 노드 교체 |
| [Auto Scaling 및 Scheduling](./04-scaling.md) | HPA, Cluster Autoscaler, Scale-down, Pod 배치 관리 |
| [Storage 구성 및 운영](./05-storage.md) | EBS, EFS, 로그 저장 구조 변경, S3 로그 백업 |
| [Networking 및 Load Balancer](./06-networking.md) | ALB, NLB, Ingress, 서비스 연동 및 장애 해결 |
| [Security 및 Secret 관리](./07-security.md) | IAM, IRSA, Pod Identity, External Secrets, Reloader |

CI/CD, Helm Chart, GitOps, Monitoring 및 Logging 구성은 각 업무 영역의 상세 문서에서 별도로 설명한다.
