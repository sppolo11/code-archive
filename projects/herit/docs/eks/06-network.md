# EKS Networking 및 Load Balancer 구성

## 1. 개요

Amazon EKS 환경에서 AWS Load Balancer Controller를 이용하여 Kubernetes 워크로드의 외부 접근 및 트래픽 라우팅 환경을 구성했다.

Elastic IP와 NLB를 이용하여 고정 IP 기반의 외부 접근 환경을 구성하고, ALB와 Kubernetes Ingress를 연동하여 서비스별 트래픽을 처리했다.

서비스가 증가하면서 발생하는 불필요한 ALB 생성 문제를 해결하기 위해 Ingress Group을 적용하고, HTTPS 인증서, Target Group 및 Health Check 설정을 관리했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| Pod 네트워크 | Amazon VPC CNI |
| 고정 IP | Elastic IP |
| Load Balancer 관리 | AWS Load Balancer Controller |
| L4 Load Balancer | Amazon NLB |
| L7 Load Balancer | Amazon ALB |
| 서비스 라우팅 | Kubernetes Ingress, Service |
| HTTPS 인증서 | AWS Certificate Manager |
| Webhook 인증서 | cert-manager |
| 접근 권한 | IRSA |
| 배포 | Helm |

## 2. AWS Load Balancer Controller 구성

AWS Load Balancer Controller를 Helm Chart로 배포하여 Kubernetes 리소스와 AWS Load Balancer를 연동했다.

Ingress 및 Service 설정을 기반으로 AWS Load Balancer 관련 리소스를 관리하고, Kubernetes 리소스 변경 사항이 AWS 환경에 반영되도록 구성했다.

### 2.1 IAM 권한 구성

AWS Load Balancer Controller가 AWS API를 호출할 수 있도록 IRSA를 구성했다.

- EKS Cluster의 OIDC Provider를 IAM에 등록
- AWS Load Balancer Controller용 IAM Policy 생성
- 전용 IAM Role 및 Kubernetes ServiceAccount 구성
- Helm Chart에서 기존 ServiceAccount 사용

Worker Node의 IAM Role과 별도로 Controller에 필요한 AWS 접근 권한을 관리했다.

### 2.2 Controller 배포

```yaml
replicaCount: 2

clusterName: <CLUSTER_NAME>

serviceAccount:
  create: false
  name: aws-load-balancer-controller

enableCertManager: true
```

Controller를 2개의 Replica로 구성하고, cert-manager를 이용하여 Webhook TLS 인증서를 관리했다.

### 2.3 Subnet 구성

AWS Load Balancer Controller가 Load Balancer 생성에 필요한 Subnet을 식별할 수 있도록 Subnet Tag를 관리했다.

| Tag | 용도 |
|---|---|
| kubernetes.io/role/elb | 외부 접근용 Load Balancer Subnet |
| kubernetes.io/role/internal-elb | 내부 접근용 Load Balancer Subnet |
| kubernetes.io/cluster/CLUSTER_NAME | 클러스터 관련 Subnet 식별 |

Worker Node는 Private Subnet에 배치하고, Load Balancer의 접근 범위에 따라 사용할 Subnet을 구분했다.

## 3. Load Balancer 및 서비스 라우팅 구성

### 3.1 EIP + NLB + ALB 구성

외부 서비스의 접근 IP를 고정하기 위해 Elastic IP가 할당된 NLB를 앞단에 배치했다.

ALB는 Elastic IP를 직접 할당할 수 없으므로 NLB에서 고정 IP 기반의 외부 접근을 처리하고, ALB에서 Host 및 Path 기반의 서비스 라우팅을 처리하는 구조로 구성했다.

```mermaid
flowchart TD
    A[Client] --> B["NLB (Elastic IP)"]
    B --> C[ALB]
    C --> D[Listener Rule]
    D --> E[Target Group A]
    D --> F[Target Group B]
    E --> G[Application Pod A]
    F --> H[Application Pod B]
```

| 구성 요소 | 역할 |
|---|---|
| Elastic IP | 고정 Public IP 제공 |
| NLB | 외부 트래픽 진입점 |
| ALB | Host 및 Path 기반 L7 라우팅 |
| Target Group | 서비스별 Pod 등록 및 Health Check |
| Kubernetes Ingress | ALB 라우팅 및 Listener 설정 |
| AWS Load Balancer Controller | Kubernetes와 AWS 리소스 연동 |

### 3.2 Ingress Annotation

ALB의 주요 설정은 Kubernetes Ingress Annotation을 이용하여 관리했다.

| Annotation | 적용 목적 |
|---|---|
| scheme | 외부 또는 내부 접근 범위 설정 |
| target-type | Target Group의 대상 유형 설정 |
| listen-ports | ALB Listener 및 포트 설정 |
| certificate-arn | ACM 인증서 연결 |
| backend-protocol | ALB와 Backend 간 통신 프로토콜 설정 |
| healthcheck-path | 서비스 Health Check 경로 설정 |
| group.name | 여러 Ingress의 ALB 공유 |
| group.order | Ingress Group 내 규칙 우선순위 설정 |
| target-group-attributes | Target Group 세부 정책 설정 |

### 3.3 Ingress Group

초기에는 서비스별 Ingress를 개별적으로 생성하면서 Ingress 리소스마다 별도의 ALB가 생성되는 문제가 있었다.

서비스가 추가될 때마다 ALB가 생성되는 구조를 개선하기 위해 Ingress Group을 적용했다.

```yaml
annotations:
  alb.ingress.kubernetes.io/group.name: shared-alb
  alb.ingress.kubernetes.io/group.order: "10"
```

- group.name을 이용한 공통 ALB 사용
- group.order를 이용한 Listener Rule 우선순위 관리
- 서비스별 Ingress 및 Target Group 관리
- Host 및 Path 기반 서비스 라우팅

서비스별 Ingress 설정은 독립적으로 유지하면서 ALB를 공유하여 불필요한 Load Balancer 생성을 방지하고 관리 대상을 줄였다.

### 3.4 IP Target 방식

ALB Target Group은 IP Target 방식을 사용했다.

Worker Node의 NodePort를 경유하는 대신 Pod IP를 Target Group에 등록하여 ALB에서 애플리케이션 Pod로 트래픽을 전달하도록 구성했다.

```yaml
annotations:
  alb.ingress.kubernetes.io/target-type: ip
```

AWS Load Balancer Controller를 통해 Pod 생성 및 삭제에 따른 Target Group 등록과 해제 작업을 관리했다.

## 4. HTTPS 및 인증서 구성

AWS Certificate Manager에서 관리하는 인증서를 ALB의 HTTPS Listener와 연동했다.

- ACM 인증서와 ALB Listener 연결
- HTTPS 443 기반 서비스 접근
- 서비스별 Backend Protocol 설정
- Host 및 Path 기반 트래픽 라우팅

ALB의 외부 서비스용 TLS 인증서와 AWS Load Balancer Controller의 Webhook 인증서를 구분하여 관리했다.

| 구분 | 인증서 관리 |
|---|---|
| 외부 서비스 HTTPS | AWS Certificate Manager |
| Controller Webhook TLS | cert-manager |

## 5. Argo CD Ingress 구성

### 5.1 외부 접근 구성

Argo CD의 외부 접근은 기존 EIP + NLB + ALB 구조를 활용했다.

ACM 인증서를 ALB에 연결하고, ALB에서 Argo CD Server로 HTTPS 트래픽을 전달하도록 구성했다.

```yaml
ingressClassName: alb

annotations:
  alb.ingress.kubernetes.io/scheme: internet-facing
  alb.ingress.kubernetes.io/target-type: ip
  alb.ingress.kubernetes.io/backend-protocol: HTTPS
  alb.ingress.kubernetes.io/listen-ports: '[{"HTTPS":443}]'
  alb.ingress.kubernetes.io/certificate-arn: <ACM_CERTIFICATE_ARN>
  alb.ingress.kubernetes.io/healthcheck-path: /healthz
```

### 5.2 Health Check용 Ingress 분리

NLB와 ALB를 함께 사용하는 환경에서는 NLB에서 ALB로 전달되는 Health Check 요청도 처리해야 했다.

Argo CD 서비스 접근용 Ingress와 NLB Health Check용 Ingress를 분리하여 관리했다.

```mermaid
flowchart TD
    A["Client"] --> B["NLB (Elastic IP)"]
    B --> C[ALB]
    C --> D[서비스 접근용 Listener Rule]
    C --> E[Health Check용 Listener Rule]
    D --> F[Argo CD Server]
    E --> G[Health Check 처리]
```

| 구분 | 역할 |
|---|---|
| 서비스 접근용 Ingress | Argo CD Web UI 및 API 접근 |
| Health Check용 Ingress | NLB Health Check 요청 처리 |

서비스 접근과 Health Check에 필요한 라우팅 규칙을 구분하여 관리했다.

### 5.3 ALB 단독 구조 검토

NLB와 ALB를 함께 운영하면서 Health Check, Ingress 및 Listener Rule 관리가 복잡해지는 부분이 있었다.

고정 IP가 필요하지 않은 운영 도구의 경우 ALB만으로 HTTPS 접근과 L7 라우팅 요구사항을 충족할 수 있으므로, Argo CD의 접근 경로를 ALB 단독 구조로 단순화하는 방안을 검토했다.

```mermaid
flowchart LR
    A[Client] --> B[ALB]
    B --> C[Argo CD Server]
```

고정 IP가 필요한 서비스와 일반적인 HTTP/HTTPS 서비스의 요구사항을 구분하고, 불필요한 Load Balancer 계층을 줄이는 방향으로 설계를 검토했다.

Argo CD의 상세 설치 및 GitOps 구성은 별도 문서에서 설명한다.

## 6. Istio 도입 검토

EKS 환경에서 Service Mesh 기반의 서비스 통신 및 트래픽 관리를 위해 Istio 도입을 검토했다.

다만 기존 서비스 라우팅 구조에 새로운 네트워크 계층을 추가하면서 발생할 수 있는 운영 영향과 관리 복잡도를 고려하여 실제 운영 환경에는 적용하지 않았다.

기존 AWS Load Balancer Controller와 Kubernetes Ingress 기반의 서비스 접근 구조를 유지했다.

## 7. 주요 구현 및 운영 개선 사항

| 구분 | 구현 및 개선 내용 |
|---|---|
| 외부 접근 | EIP + NLB 기반 고정 IP 구성 |
| 서비스 라우팅 | ALB 기반 Host 및 Path 라우팅 |
| ALB 관리 | Ingress Group을 이용한 공통 ALB 사용 |
| Target Group | Pod IP 기반 트래픽 전달 |
| HTTPS | ACM 인증서 및 HTTPS Listener 연동 |
| Health Check | 서비스별 Health Check 설정 및 Ingress 분리 |
| AWS 접근 권한 | IRSA 기반 Controller 권한 관리 |
| 인증서 관리 | cert-manager 기반 Webhook 인증서 관리 |

고정 IP 기반의 외부 접근 환경과 ALB 기반 서비스 라우팅을 구성하고, Kubernetes Ingress를 통해 서비스별 접근 정책을 관리했다.

Ingress Group을 적용하여 서비스 추가 시 불필요한 ALB가 생성되는 문제를 해결하고, 기존 운영 환경의 안정성을 고려하여 네트워크 구성 및 신규 기술 도입 여부를 결정했다.