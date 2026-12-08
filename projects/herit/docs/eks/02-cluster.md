# Amazon EKS 클러스터 구성

## 1. 개요

서비스 운영을 위한 Amazon EKS 클러스터를 구축했다. 기존 AWS VPC를 활용하여 Private Subnet 기반으로 구성하고, Worker Node 및 Add-on을 직접 관리하는 방식을 선택했다.

### 주요 구성

| 항목 | 구성 |
|---|---|
| Kubernetes Version | v1.33 |
| EKS Auto Mode | 미사용 |
| Upgrade Policy | Standard |
| VPC | 기존 VPC 사용 |
| Subnet | Private Subnet |
| Endpoint Access | Private Only |
| 인증 모드 | EKS API 및 aws-auth ConfigMap |
| 클러스터 관리 | Bastion |
| 외부 통신 | NAT Gateway |
| 데이터 암호화 | KMS 기반 봉투 암호화 |

## 2. 클러스터 구성 방식

### 2.1 EKS Auto Mode 미사용

Kubernetes의 전반적인 관리 및 비용을 직접 제어하기 위해 EKS Auto Mode를 사용하지 않았다.

- Managed Node Group 및 Launch Template을 이용한 Worker Node 구성
- 애플리케이션 특성에 따른 노드 그룹 분리
- HPA 및 Cluster Autoscaler를 이용한 자동 확장
- 운영 환경에 필요한 Add-on 직접 선정 및 관리
- Auto Mode 사용에 따른 추가 비용 고려

### 2.2 네트워크 구성

기존 VPC를 활용하고 Worker Node를 Private Subnet에 배치했다.

- Kubernetes API Server Endpoint를 Private Only로 설정
- Bastion 서버를 통한 클러스터 접근 및 관리
- NAT Gateway를 통한 외부 네트워크 통신

Worker Node는 운영 비용과 서비스 특성을 고려하여 특정 AZ를 중심으로 배치하였으며, 필요에 따라 Multi-AZ로 확장할 수 있도록 구성했다.

### 2.3 인증 및 암호화

- EKS Cluster IAM Role을 통한 AWS 리소스 접근 권한 구성
- EKS API 및 aws-auth ConfigMap을 이용한 클러스터 인증
- 클러스터 관리자 접근 권한 설정
- KMS 기반 봉투 암호화를 통한 etcd 저장 데이터 보호

## 3. Add-on 및 주요 컴포넌트

| 구성 요소 | 용도 |
|---|---|
| Amazon VPC CNI | Pod 네트워크 구성 및 IP 할당 |
| CoreDNS | 클러스터 내부 DNS |
| kube-proxy | Kubernetes Service 네트워크 처리 |
| Amazon EBS CSI Driver | EBS 기반 Persistent Volume 관리 |
| EKS Pod Identity Agent | Pod 단위 AWS IAM 권한 관리 |
| Metrics Server | 리소스 메트릭 수집 및 HPA 연동 |
| cert-manager | Kubernetes 인증서 관리 |

운영에 필요한 구성 요소를 중심으로 설치하였으며, CloudWatch 연동 Add-on 및 ExternalDNS는 사용하지 않았다.

## 4. 모니터링 및 로그 수집

EKS 기본 CloudWatch 연계 대신 Kubernetes 환경을 중심으로 모니터링 및 로그 수집 환경을 구성했다.

- Prometheus를 이용한 메트릭 수집
- Grafana를 이용한 모니터링 대시보드 구성
- Promtail 및 Loki를 이용한 로그 수집 및 관리
- CloudWatch 로그 수집량 증가에 따른 운영 비용 고려

모니터링 및 로그 수집에 대한 상세 구성은 별도 문서에서 설명한다.