# Amazon EKS 구축 및 운영

## 1. 개요

EC2 기반으로 운영하던 애플리케이션을 Kubernetes 환경으로 전환하고, Amazon EKS 기반의 컨테이너 운영 환경을 구축했다.

초기에는 kubeadm을 이용하여 Kubernetes Cluster를 직접 구성하였으며, 이후 AWS Load Balancer 연동과 워크로드 스케줄링을 고려하여 Amazon EKS로 전환했다.

EKS 전환 이후 Cluster 및 Worker Node 구성, Auto Scaling, Workload Scheduling, 네트워크, 스토리지, AWS 접근 권한 및 Secret 관리 환경을 구축했다.

운영 과정에서 Worker Node 생성 방식, 서비스 로그 저장 및 백업 구조, Load Balancer 연동 방식 등을 개선했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 컨테이너 오케스트레이션 | Kubernetes, Amazon EKS |
| Worker Node | Amazon EC2, AL2023, Managed Node Group |
| 네트워크 | Amazon VPC, ALB, NLB, AWS Load Balancer Controller |
| 자동 확장 | HPA, Cluster Autoscaler, Auto Scaling Group |
| 스토리지 | Amazon EBS, EFS, S3, hostPath |
| AWS 접근 권한 | AWS IAM, IRSA, EKS Pod Identity |
| Secret 관리 | AWS Secrets Manager, External Secrets Operator, Reloader |
| 배포 및 구성 관리 | Helm, Argo CD |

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
- Private API Endpoint 및 Bastion 기반 Cluster 접근 구성
- IAM Role 및 Cluster 인증 관리
- EKS Add-on 구성 및 Kubernetes 버전 업그레이드

### 3.2 Worker Node 구성 및 운영

- Self-managed Worker Node에서 Managed Node Group 기반 구성으로 변경
- Custom AMI 기반 노드 관리에서 EKS Optimized AMI 및 Launch Template User Data 방식으로 개선
- 사용자 및 그룹 설정, 스토리지 마운트, CloudWatch Agent 구성, Node 초기화 자동화
- 워크로드 특성과 EC2 예약 인스턴스를 고려한 Node Group 구성
- Kubernetes 버전 업그레이드에 따른 Worker Node 교체

### 3.3 Auto Scaling 및 Workload Scheduling

- HPA와 Cluster Autoscaler를 이용한 Pod 및 Worker Node 자동 확장
- Auto Discovery 기반 Auto Scaling Group 연동
- Worker Node Scale-down 정책 및 확장 범위 설정
- Node Label, Taint, Toleration을 이용한 플랫폼 및 서비스 워크로드 분리
- Node Affinity를 이용한 애플리케이션별 배치 정책 구성
- 서비스 부하 특성과 EC2 운영 비용을 고려한 Replica 및 Auto Scaling 정책 관리

### 3.4 스토리지 및 로그 관리

- EBS gp3 StorageClass 및 EFS 공유 스토리지 구성
- CronJob 기반 로그 관리 작업을 DaemonSet 방식으로 변경
- CSI 컴포넌트의 메모리 증가 및 재시작 문제에 대응하여 서비스 로그 저장 구조 개선
- hostPath 기반 노드 로컬 로그 저장 및 CSI 의존성 제거
- User Data 기반 Worker Node 스토리지 마운트 자동화
- DaemonSet 기반 S3 로그 백업 및 보관 기간에 따른 파일 정리 자동화

### 3.5 네트워크 및 서비스 연동

- AWS Load Balancer Controller 기반 ALB 및 NLB 구성
- Internal NLB를 이용한 기존 API Gateway와 EKS 서비스 연동
- Ingress Group을 이용한 ALB 공유 및 중복 생성 문제 개선
- EIP, NLB 및 ALB를 이용한 Argo CD 접근 구조 구성
- ACM 기반 HTTPS 및 Health Check 구성

### 3.6 AWS 접근 권한 및 Secret 관리

- IRSA 기반 워크로드별 IAM Role 및 ServiceAccount 구성
- EKS Pod Identity 기반 권한 관리 방식 검토 및 구성
- AWS Secrets Manager와 External Secrets Operator 연동
- ClusterExternalSecret 및 Namespace Label 기반 공통 Secret 배포
- Secret 관리용 Helm Custom Template 구성
- Reloader 및 Deployment Annotation 기반 Secret 변경 반영

## 4. 주요 운영 개선 사항

| 구분 | 기존 구성 | 개선 구성 |
|---|---|---|
| Kubernetes Cluster | kubeadm 기반 직접 구축 | Amazon EKS |
| Worker Node 관리 | Self-managed Node | Managed Node Group |
| Worker Node 초기화 | Custom AMI | EKS Optimized AMI + User Data |
| 서비스 로그 저장 | EBS/EFS CSI 기반 | hostPath 기반 |
| 로그 관리 작업 | CronJob | DaemonSet |
| 로그 백업 | 주기적 백업 Pod 생성 | 노드별 상시 실행 및 S3 백업 |
| Load Balancer 관리 | 개별 ALB 생성 | Ingress Group 기반 ALB 공유 |
| AWS 접근 권한 | 공통 권한 및 Credential 관리 | 워크로드별 IAM Role |
| Secret 관리 | 개별 Secret 관리 | AWS Secrets Manager 기반 중앙 관리 |
| Secret 변경 반영 | 개별 워크로드 재배포 | Reloader 기반 자동 반영 |

## 5. 상세 문서

| 문서 | 주요 내용 |
|---|---|
| [EKS Cluster 구성](./cluster.md) | Cluster 설계, Private Endpoint, 인증, Add-on |
| [Worker Node 구성 및 운영](./worker-node.md) | Node Group, Launch Template, User Data, 노드 교체 |
| [Auto Scaling 및 Scheduling](./scaling.md) | HPA, Cluster Autoscaler, Scale-down, Workload Scheduling |
| [Storage 구성 및 운영](./storage.md) | EBS, EFS, hostPath, DaemonSet, S3 로그 백업 |
| [Networking 및 Load Balancer](./networking.md) | ALB, NLB, Ingress, 서비스 연동 |
| [Security 및 Secret 관리](./security.md) | IAM, IRSA, Pod Identity, External Secrets, Reloader |

CI/CD, Helm Chart, GitOps, Monitoring 및 Logging 구성은 각 업무 영역의 상세 문서에서 별도로 설명한다.