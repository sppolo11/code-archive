# EKS Networking 및 Load Balancer 구성

## 1. 개요

AWS Load Balancer Controller를 이용하여 EKS에 배포된 서비스의 외부 접근 및 트래픽 라우팅을 구성했다.

고정 IP가 필요한 서비스에는 Elastic IP와 NLB를 사용하고, ALB와 Kubernetes Ingress를 연동하여 Host 및 Path 기반으로 트래픽을 처리했다.

서비스별 Ingress 생성 시 별도의 ALB가 생성되는 문제를 해결하기 위해 Ingress Group을 적용했다.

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
| AWS 접근 권한 | IRSA |
| 배포 | Helm |

## 2. AWS Load Balancer Controller 구성

AWS Load Balancer Controller를 Helm Chart로 배포하고, Kubernetes Ingress 및 Service를 통해 AWS Load Balancer를 관리했다.

### 2.1 IAM 권한 구성

AWS Load Balancer Controller의 AWS API 호출에 필요한 권한은 IRSA를 이용하여 관리했다.

- EKS Cluster의 OIDC Provider를 IAM에 등록
- AWS Load Balancer Controller용 IAM Policy 생성
- 전용 IAM Role 및 Kubernetes ServiceAccount 구성
- Helm Chart에서 기존 ServiceAccount 사용

### 2.2 Controller 배포

```yaml
replicaCount: 2

clusterName: <CLUSTER_NAME>

serviceAccount:
  create: false
  name: aws-load-balancer-controller

enableCertManager: true
```

Controller는 2개의 Replica로 구성하고, Webhook TLS 인증서는 cert-manager를 이용하여 관리했다.

### 2.3 Subnet 구성

AWS Load Balancer Controller가 Load Balancer를 생성할 Subnet을 자동으로 인식할 수 있도록 AWS Subnet에 태그를 설정했다.

**Subnet 태그 예시**

| Key | Value | 용도 |
|---|---|---|
| kubernetes.io/role/elb | 1 | 외부 접근용 Load Balancer |
| kubernetes.io/role/internal-elb | 1 | 내부 접근용 Load Balancer |
| kubernetes.io/cluster/CLUSTER_NAME | shared | 클러스터 관련 Subnet 식별 |

Worker Node는 Private Subnet에 배치하고, Load Balancer는 외부 및 내부 접근 용도에 따라 사용할 Subnet을 구분했다.

## 3. Load Balancer 및 서비스 라우팅 구성

### 3.1 EIP + NLB + ALB 구성

외부 서비스의 접근 IP를 고정하기 위해 Elastic IP가 할당된 NLB를 앞단에 배치했다.

ALB에는 Elastic IP를 직접 할당할 수 없으므로 NLB를 통해 고정 IP를 제공하고, ALB에서 Host 및 Path 기반으로 서비스별 트래픽을 처리했다.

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

### 3.2 Ingress Annotation

ALB의 주요 설정은 Kubernetes Ingress Annotation을 이용하여 관리했다.

| Annotation | 설명 |
|---|---|
| scheme | 외부 및 내부 접근 구분 |
| target-type | Target Group의 대상 유형 |
| listen-ports | ALB Listener 및 포트 설정 |
| certificate-arn | ACM 인증서 연결 |
| backend-protocol | ALB와 Backend 간 통신 프로토콜 |
| healthcheck-path | 서비스 Health Check 경로 |
| group.name | 여러 Ingress의 ALB 공유 그룹 이름 |
| group.order | Ingress Group 내 규칙 우선순위 |
| target-group-attributes | Target Group 세부 설정 |

### ### 3.3 Ingress Group

초기에는 여러 서비스에서 하나의 ALB를 사용하기 위해 각 Ingress에 동일한 ALB 이름을 설정했다.

하지만 Ingress를 추가하는 과정에서 기존 ALB가 삭제되고 새로운 ALB가 생성되는 문제가 발생했다.

원인을 분석하는 과정에서 ALB 이름만 동일하게 설정해서는 하나의 ALB를 공유할 수 없다는 것을 확인했다. 이후 Ingress Group이라는 기능을 알게 되어 바로 적용했고, 문제를 해결했다.

```yaml
annotations:
  alb.ingress.kubernetes.io/group.name: shared-alb
  alb.ingress.kubernetes.io/group.order: "10"
```

동일한 `group.name`을 사용하는 Ingress는 하나의 ALB를 공유하며, `group.order`를 이용하여 Listener Rule의 우선순위를 설정할 수 있다.

Ingress Group을 적용한 이후 서비스별 Ingress와 Target Group을 개별적으로 관리하면서 하나의 ALB를 공유할 수 있었다.

```yaml
annotations:
  alb.ingress.kubernetes.io/group.name: shared-alb
  alb.ingress.kubernetes.io/group.order: "10"
```

동일한 `group.name`을 사용하는 Ingress는 하나의 ALB를 공유하며, `group.order`를 이용하여 Listener Rule의 우선순위를 설정할 수 있다.

```mermaid
flowchart TD
    A[Ingress A] --> D[공통 ALB]
    B[Ingress B] --> D
    C[Ingress C] --> D

    D --> E[Target Group A]
    D --> F[Target Group B]
    D --> G[Target Group C]

    E --> H[Application A]
    F --> I[Application B]
    G --> J[Application C]
```

서비스별 Ingress와 Target Group은 개별적으로 관리하면서 ALB를 공유하는 방식으로 변경했다.

### 3.4 IP Target 방식

ALB Target Group은 IP Target 방식을 사용했다.

Worker Node의 NodePort를 경유하지 않고 Pod IP를 Target Group에 등록하여 ALB에서 Pod로 직접 트래픽을 전달했다.

```yaml
annotations:
  alb.ingress.kubernetes.io/target-type: ip
```

Pod 생성 및 삭제에 따른 Target Group 등록 및 해제는 AWS Load Balancer Controller에서 처리한다.

### 3.5 Internal NLB 구성

기존 Gateway에서 EKS에 배포된 서비스를 호출할 수 있도록 Internal NLB를 구성했다.

기존 EC2 환경에서는 Gateway에 서비스별 EC2 IP와 Port를 등록했으나, EKS 전환 이후에는 Internal NLB의 DNS 이름과 Port를 사용했다.

```mermaid
flowchart LR
    A[Gateway] --> B[Internal NLB]
    B --> C[Target Group]
    C --> D[Application Pod]
```

Internal NLB는 Kubernetes Service를 통해 관리했다.

## 4. HTTPS 및 인증서 구성

AWS Certificate Manager에서 관리하는 인증서를 ALB의 HTTPS Listener에 연결했다.

서비스별 Backend Protocol은 Ingress Annotation을 이용하여 설정했다.

외부 서비스 접근용 인증서와 AWS Load Balancer Controller의 Webhook 인증서는 다음과 같이 구분하여 관리했다.

| 구분 | 인증서 관리 |
|---|---|
| 외부 서비스 HTTPS | AWS Certificate Manager |
| Controller Webhook TLS | cert-manager |

## 5. Argo CD Ingress 구성

### 5.1 외부 접근 구성

Argo CD의 외부 접근은 EIP + NLB + ALB 구조를 사용했다.

ACM 인증서를 ALB에 연결하고, ALB와 Argo CD Server 간 통신에도 HTTPS를 사용했다.

```yaml
ingressClassName: alb

annotations:
  alb.ingress.kubernetes.io/scheme: internet-facing
  alb.ingress.kubernetes.io/target-type: ip
  alb.ingress.kubernetes.io/backend-protocol: HTTPS
  alb.ingress.kubernetes.io/listen-ports: '[{"HTTPS":443}]'
  alb.ingress.kubernetes.io/certificate-arn: <ACM_CERTIFICATE_ARN>
  alb.ingress.kubernetes.io/healthcheck-path: /healthz
``