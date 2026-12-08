# EKS Worker Node 구성 및 운영

## 1. 개요

EKS Worker Node의 생성, 초기 환경 설정, 버전 업그레이드 및 노드 교체 작업을 관리했다.

초기에는 Self-managed Node와 Custom AMI를 기반으로 구성하였으며, 이후 Managed Node Group과 Launch Template 기반으로 변경하여 노드 생성 및 관리 작업을 자동화했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 노드 관리 | EKS Managed Node Group |
| 인스턴스 | Amazon EC2 |
| 인스턴스 구성 | EC2 Launch Template |
| 운영체제 | Amazon Linux 2023 |
| 노드 초기화 | nodeadm, NodeConfig |
| 환경 구성 자동화 | User Data, Shell Script |
| 노드 모니터링 | Amazon CloudWatch |

## 2. Worker Node 구성 방식

### 2.1 Self-managed Node

초기에는 EKS Optimized AMI를 기반으로 EC2 인스턴스를 생성하고, 서비스 운영에 필요한 환경을 구성한 뒤 Custom AMI를 생성하여 Worker Node 추가 시 재사용했다.

- EC2 인스턴스 생성 및 IAM Role 설정
- 운영 계정 및 서비스 실행 환경 구성
- Custom AMI 생성 및 재사용
- nodeadm을 이용한 EKS 클러스터 연결
- Worker Node 추가 및 교체 작업 수행

### 2.2 Managed Node Group

Kubernetes 버전 업그레이드와 노드 교체 과정에서 발생하는 수동 작업을 줄이기 위해 Managed Node Group 기반으로 변경했다.

- Launch Template 기반 EC2 인스턴스 생성
- 노드 그룹 단위의 Worker Node 라이프사이클 관리
- 워크로드 특성에 따른 노드 그룹 분리
- 노드 그룹별 Desired / Min / Max Size 설정
- Kubernetes Label 및 Taint 설정
- Cluster Autoscaler를 이용한 노드 자동 확장 및 축소

## 3. Launch Template 구성

노드 그룹에서 사용할 EC2 인스턴스의 AMI, Instance Type, EBS, Security Group, User Data 등을 Launch Template에서 관리했다.

| 항목 | 구성 |
|---|---|
| AMI | EKS Optimized Amazon Linux 2023 |
| Instance Type | 노드 그룹 용도에 따라 구분 |
| Security Group | EKS 클러스터 통신 및 운영 접근 정책 적용 |
| EBS | 노드 그룹 용도에 따라 용량 설정 |
| Resource Tag | EC2 인스턴스 식별 및 관리 |
| User Data | 노드 초기화 및 운영 환경 설정 |

### 3.1 Instance Type 선정

기존 Reserved Instance 구매 현황과 애플리케이션 특성 등을 고려하여 Instance Type 및 노드 그룹을 구분했다.

- 기존의 Reserved Instance를 잘 활용하기 위해서 혼합 배치
- CPU 사용량이 낮은 애플리케이션은 t 타입 인스턴스에 배치
- 지속적인 CPU 사용이 필요한 워크로드는 CPU Credit의 영향을 고려하여 t 타입이 아닌 m 타입 인스턴스에 배치
- 인스턴스 유형 및 노드 용도에 따라 Launch Template 분리
- Launch Template 버전을 이용한 인스턴스 구성 변경 관리

Instance Type을 Node Group이 아닌 Launch Template에서 지정하여 인스턴스 유형 변경 시 기존 Node Group을 유지하면서 Launch Template의 새 버전을 적용할 수 있도록 구성했다.

### 3.2 Launch Template과 Node Group의 역할 분리

Launch Template에서는 EC2 인스턴스 자체의 설정을 관리하고, Managed Node Group에서는 노드 그룹의 운영 정책을 관리했다.

| Launch Template | Managed Node Group |
|---|---|
| AMI | Subnet |
| Instance Type | Node IAM Role |
| EBS | Desired / Min / Max Size |
| Security Group | Label |
| User Data | Taint |
| Resource Tag | Launch Template Version |

## 4. Worker Node 생성 자동화

Custom AMI를 별도로 생성하여 관리하는 대신 Launch Template의 User Data를 이용하여 인스턴스 생성 시 필요한 운영 환경을 자동으로 구성했다.

### 4.1 EKS 노드 초기화

Amazon Linux 2023 기반 EKS Optimized AMI를 사용하고, nodeadm과 NodeConfig를 이용하여 Worker Node를 초기화했다.

User Data는 MIME Multipart 형식으로 구성하여 EKS 클러스터 연결 정보와 운영 환경 설정 스크립트를 함께 전달했다.

```yaml
MIME-Version: 1.0
Content-Type: multipart/mixed; boundary="//"

--//
Content-Type: application/node.eks.aws

---
apiVersion: node.eks.aws/v1alpha1
kind: NodeConfig
spec:
  cluster:
    apiServerEndpoint: <API_SERVER_ENDPOINT>
    certificateAuthority: <Certificate>
    cidr: 10.100.0.0/16
    name: <Cluster_Name>
  kubelet:
    config:
      maxPods: 100
      clusterDNS:
      - <CLUSTER_DNS_IP>

--//
Content-Type: text/x-shellscript

#!/bin/bash

<Script 내용>

```

초기에는 노드당 최대 Pod 수를 20개로 설정했다. 이후 모니터링, 로그 수집 등 운영에 필요한 컴포넌트가 증가하면서 Pod 수용량이 부족해져 maxPods 설정을 100으로 상향했다.

### 4.2 운영 환경 초기화

Worker Node 생성 시 반복적으로 수행하는 작업을 Shell Script로 자동화했다.

| 항목 | 자동화 내용 |
|---|---|
| Hostname | 노드 용도에 따른 Hostname 설정 |
| SSH | SSH 접속 포트 변경 및 공개키 설정 |
| 사용자 관리 | 운영 계정, UID 및 GID 설정 |
| 시간 설정 | Timezone 및 시간 동기화 설정 |
| 패키지 | 운영에 필요한 패키지 설치 |
| 로그 | 서비스 로그 디렉터리 생성 및 권한 설정 |
| EFS | Access Point 기반 마운트 및 fstab 등록 |
| CloudWatch | Agent 설치 및 Alarm 자동 등록 |
| NodeConfig | 노드 재등록에 사용할 설정 파일 생성 |

### 4.3 노드 용도별 환경 구성

User Data에 노드 용도 및 기능 활성화 여부를 변수로 정의하여 필요한 설정을 적용했다.

```bash
node_role=jenkins
efs=disabled
cloudwatch=enabled
```

- 노드 용도에 따른 디렉터리 및 실행 환경 구성
- EFS 사용 여부에 따른 마운트 설정
- CloudWatch Alarm 등록 여부 설정
- Jenkins 노드에 필요한 Docker 실행 환경 구성

공통 초기화 작업과 노드별 설정을 User Data에서 관리하여 반복적인 노드 생성 작업을 줄였다.

### 4.4 CloudWatch Agent 및 Alarm 자동화

Worker Node 생성 시 모니터링 환경도 함께 구성할 수 있도록 CloudWatch Agent 설치 및 Alarm 등록 작업을 User Data에 포함했다.

- CloudWatch Agent 자동 설치 및 실행
- CPU, Memory, Disk 사용량 모니터링
- CloudWatch Agent 설정 파일 자동 생성
- AWS CLI를 이용한 CloudWatch Alarm 자동 등록
- cloudwatch 변수에 따른 Alarm 등록 제어

EC2 인스턴스 생성 이후 별도로 모니터링 설정과 Alarm을 등록해야 하는 반복 작업을 줄였다.

Kubernetes 워크로드의 메트릭 및 로그 수집은 Prometheus와 Loki 기반으로 구성하고, EC2 Worker Node의 리소스 모니터링은 CloudWatch를 함께 활용했다.

## 5. Kubernetes 버전 업그레이드 및 노드 교체

Kubernetes v1.32에서 v1.33으로 업그레이드하는 과정에서 Worker Node 교체 작업을 수행했다.

서비스 중단을 최소화하기 위해 신규 Worker Node의 클러스터 연결 및 Ready 상태를 확인한 뒤 기존 노드에 cordon과 drain을 적용하여 워크로드를 재배치했다.

```bash
# 신규 노드 상태 확인
kubectl get nodes -o wide

# 기존 노드의 신규 Pod 스케줄링 제한
kubectl cordon <OLD_NODE>

# 기존 노드의 워크로드 제거 및 재배치
kubectl drain <OLD_NODE> \
  --ignore-daemonsets \
  --delete-emptydir-data

# 기존 노드를 클러스터에서 제거
kubectl delete node <OLD_NODE>
```

Self-managed Node에서는 신규 EC2 생성, 클러스터 연결, 워크로드 재배치 및 기존 노드 제거 작업을 직접 수행해야 했다.

이러한 반복 작업과 Kubernetes 버전 업그레이드에 따른 노드 관리 부담을 줄이기 위해 Managed Node Group 기반으로 변경했다.

## 6. 운영 개선 사항

| 구분 | 기존 구성 | 개선 구성 |
|---|---|---|
| 노드 관리 | Self-managed Node | Managed Node Group |
| 이미지 관리 | Custom AMI | EKS Optimized AMI |
| 환경 설정 | AMI 기반 환경 구성 | User Data 기반 자동화 |
| 인스턴스 설정 | 개별 EC2 구성 | Launch Template |
| 노드 교체 | 수동 생성 및 교체 | Managed Node Group 기반 관리 |

노드 생성에 필요한 설정을 Launch Template과 User Data로 관리하고, 노드 그룹별 운영 정책을 분리하여 Worker Node의 생성 및 관리 방식을 개선했다.