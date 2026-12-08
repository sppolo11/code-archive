# EKS Security 및 Secret 관리

## 1. 개요

Amazon EKS 환경에서 워크로드별 AWS 리소스 접근 권한을 관리하고, 애플리케이션에서 사용하는 Credential 및 Secret의 관리와 배포를 자동화했다.

초기에는 IRSA를 이용하여 Kubernetes ServiceAccount 단위로 AWS 접근 권한을 분리하였으며, 이후 EKS Pod Identity를 이용한 권한 관리 방식도 구성했다.

AWS Secrets Manager와 External Secrets Operator를 연동하여 Kubernetes Secret을 관리하고, Namespace Label을 이용한 공통 Secret 배포와 Reloader를 이용한 워크로드 재배포 환경을 구성했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| AWS 접근 권한 | AWS IAM, IRSA, EKS Pod Identity |
| 워크로드 인증 | OIDC, AWS STS |
| Secret 관리 | AWS Secrets Manager |
| Secret 동기화 | External Secrets Operator |
| 변경 감지 및 재배포 | Stakater Reloader |
| 배포 및 구성 관리 | Helm, Argo CD |

## 2. AWS 리소스 접근 권한 관리

### 2.1 워크로드별 권한 관리

EKS 환경에서 Jenkins, AWS Load Balancer Controller, Cluster Autoscaler, External Secrets Operator 등 AWS 리소스에 접근해야 하는 워크로드가 존재했다.

Worker Node의 IAM Role에 모든 워크로드의 권한을 부여하는 대신 Kubernetes ServiceAccount 단위로 IAM Role을 연결하여 AWS 접근 권한을 분리했다.

| 워크로드 | 접근 대상 | 사용 목적 |
|---|---|---|
| Jenkins | Amazon ECR | 컨테이너 이미지 Push/Pull |
| AWS Load Balancer Controller | ELB, EC2 | Load Balancer 관련 리소스 관리 |
| Cluster Autoscaler | EC2, Auto Scaling | Worker Node 자동 확장 및 축소 |
| External Secrets Operator | AWS Secrets Manager | Secret 조회 및 동기화 |
| S3 Log Sync DaemonSet | Amazon S3 | 서비스 로그 백업 |

워크로드의 역할에 따라 IAM Policy, IAM Role 및 ServiceAccount를 구분하고, 임시 자격증명을 이용하여 AWS 리소스에 접근하도록 구성했다.

### 2.2 IRSA 구성

초기에는 IRSA(IAM Roles for Service Accounts)를 이용하여 워크로드의 AWS 접근 권한을 관리했다.

```mermaid
flowchart LR
    A[Application Pod] --> B[ServiceAccount Token]
    B --> C[AWS STS]
    C --> D[Temporary Credentials]
    D --> A
    A --> E[AWS Resource]
```

IRSA 구성 절차는 다음과 같다.

1. EKS Cluster의 OIDC Provider를 IAM에 등록
2. 워크로드별 IAM Policy 및 IAM Role 생성
3. IAM Role의 Trust Policy에 OIDC Provider, Namespace 및 ServiceAccount 조건 설정
4. ServiceAccount Annotation에 IAM Role ARN 지정
5. 워크로드에 해당 ServiceAccount 적용

IAM Trust Policy에서 Namespace와 ServiceAccount를 명시하여 지정된 ServiceAccount를 사용하는 워크로드에 권한을 위임했다.

### 2.3 Jenkins IRSA 적용

Jenkins에서 컨테이너 이미지를 빌드하고 Amazon ECR에 업로드하기 위해 IRSA를 적용했다.

Jenkins 전용 ServiceAccount를 생성하고, ECR 접근 권한이 부여된 IAM Role을 연결했다.

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: jenkins-irsa
  namespace: jenkins
  annotations:
    eks.amazonaws.com/role-arn: <JENKINS_IAM_ROLE_ARN>
```

Jenkins 워크로드는 해당 ServiceAccount를 이용하여 AWS STS에서 임시 자격증명을 발급받고 Amazon ECR에 접근했다.

Jenkins Pipeline 및 컨테이너 이미지 빌드 구성은 CI/CD 문서에서 설명한다.

### 2.4 EKS Pod Identity 구성

IRSA 기반의 권한 관리 이후 EKS Pod Identity를 이용한 권한 관리 방식도 구성했다.

EKS Pod Identity는 클러스터별 IAM OIDC Provider를 등록하거나 ServiceAccount에 IAM Role Annotation을 추가하지 않고, EKS의 Pod Identity Association을 이용하여 IAM Role과 ServiceAccount를 연결하는 방식이다.

```mermaid
flowchart LR
    A[Application Pod] --> B[Pod Identity Agent]
    B --> C[EKS Auth API]
    C --> B
    B --> A
    A --> D[AWS Resource]
```

EKS Pod Identity 구성 절차는 다음과 같다.

1. EKS Pod Identity Agent Add-on 설치
2. 워크로드별 IAM Policy 및 IAM Role 생성
3. Pod Identity용 IAM Trust Policy 설정
4. Kubernetes ServiceAccount 생성
5. Pod Identity Association 생성
6. 워크로드에 ServiceAccount 적용

IAM Role의 Trust Policy는 다음과 같이 구성한다.

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "pods.eks.amazonaws.com"
      },
      "Action": [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }
  ]
}
```

Pod Identity Association을 이용하여 Cluster, Namespace, ServiceAccount 및 IAM Role의 연결 정보를 관리한다.

```bash
aws eks create-pod-identity-association \
  --cluster-name <CLUSTER_NAME> \
  --namespace <NAMESPACE> \
  --service-account <SERVICE_ACCOUNT> \
  --role-arn <IAM_ROLE_ARN>
```

등록된 Association은 AWS CLI를 이용하여 조회하고 관리할 수 있다.

```bash
aws eks list-pod-identity-associations \
  --cluster-name <CLUSTER_NAME>
```

### 2.5 IRSA와 EKS Pod Identity 비교

| 구분 | IRSA | EKS Pod Identity |
|---|---|---|
| IAM Role 연결 | ServiceAccount Annotation | Pod Identity Association |
| IAM OIDC Provider | 필요 | 불필요 |
| 별도 Agent | 불필요 | Pod Identity Agent |
| 자격증명 요청 | AWS STS | EKS Auth API |
| IAM Trust Principal | OIDC Provider | pods.eks.amazonaws.com |
| IAM Role 재사용 | 클러스터별 Trust 설정 필요 | 클러스터별 OIDC 설정 불필요 |
| 자격증명 | 임시 자격증명 | 임시 자격증명 |

두 방식 모두 워크로드별 AWS 접근 권한을 관리하기 위한 방식이며, IAM Role 연결 및 임시 자격증명 발급 과정에서 차이가 있다.

EKS Pod Identity는 IAM OIDC Provider와 클러스터별 Trust Policy 관리 작업을 줄일 수 있으며, 기존 IRSA 방식과 함께 사용할 수 있다.

### 2.6 Cluster Autoscaler Pod Identity 적용 오류

IRSA를 이용하여 Jenkins, AWS Load Balancer Controller, Cluster Autoscaler 등 AWS 리소스 접근이 필요한 워크로드의 IAM 권한을 분리했다.

이후 EKS Pod Identity Agent 및 Pod Identity Association을 이용한 권한 관리 방식도 검토하고 구성했다.

IRSA의 OIDC 기반 인증 방식과 EKS Pod Identity의 Association 기반 인증 방식을 비교하고, 워크로드별 AWS 접근 권한을 ServiceAccount 단위로 관리했다.

## 3. AWS Secrets Manager 연동

### 3.1 구성 배경

애플리케이션에서 사용하는 Credential 및 민감정보를 Git Repository에서 직접 관리하지 않기 위해 AWS Secrets Manager를 사용했다.

External Secrets Operator를 이용하여 AWS Secrets Manager의 데이터를 Kubernetes Secret으로 동기화하고, 애플리케이션에서 해당 Secret을 참조하도록 구성했다.

```mermaid
flowchart LR
    A[AWS Secrets Manager] --> B[External Secrets Operator]
    B --> C[Kubernetes Secret]
    C --> D[Application Pod]
```

Git Repository에서는 Secret 참조 정보와 배포 설정을 관리하고, 실제 민감정보의 원본은 AWS Secrets Manager에서 관리했다.

### 3.2 External Secrets Operator 구성

External Secrets Operator를 Helm Chart로 배포하고 AWS Secrets Manager 접근에 필요한 IAM Role 및 ServiceAccount를 구성했다.

IAM Policy에서는 Secret 조회에 필요한 권한과 접근 가능한 Secret의 범위를 지정했다.

- secretsmanager:GetSecretValue
- secretsmanager:DescribeSecret

External Secrets Operator에서 사용하는 주요 Kubernetes 리소스는 다음과 같다.

| 리소스 | 역할 |
|---|---|
| ClusterSecretStore | AWS Secrets Manager 연결 정보 관리 |
| ExternalSecret | Namespace 단위 Secret 생성 및 동기화 |
| ClusterExternalSecret | 여러 Namespace에 ExternalSecret 자동 생성 |
| Secret | 애플리케이션에서 사용하는 실제 Secret 데이터 |

## 4. Kubernetes Secret 배포 자동화

### 4.1 ClusterSecretStore

AWS Secrets Manager와 Kubernetes 클러스터 간의 연결 정보를 ClusterSecretStore에서 관리했다.

다음은 IRSA 기반의 ClusterSecretStore 구성 예시이다.

```yaml
apiVersion: external-secrets.io/v1
kind: ClusterSecretStore
metadata:
  name: aws-secrets-manager
spec:
  provider:
    aws:
      service: SecretsManager
      region: ap-northeast-2
      auth:
        jwt:
          serviceAccountRef:
            name: external-secrets
            namespace: external-secrets
```

AWS Secrets Manager 접근에 사용할 ServiceAccount와 Region을 지정하고, 각 ExternalSecret에서 공통으로 참조하도록 구성했다.

### 4.2 ExternalSecret

ExternalSecret을 이용하여 AWS Secrets Manager의 데이터를 Kubernetes Secret으로 동기화했다.

```yaml
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  name: app-secret
spec:
  refreshInterval: 30s
  secretStoreRef:
    name: aws-secrets-manager
    kind: ClusterSecretStore
  target:
    name: app-secret
    creationPolicy: Owner
  data:
    - secretKey: DB_USERNAME
      remoteRef:
        key: db/credentials
        property: username
```

AWS Secrets Manager의 Secret 이름 및 Property와 Kubernetes Secret의 Key를 매핑하여 애플리케이션에서 필요한 값을 사용할 수 있도록 구성했다.

### 4.3 ClusterExternalSecret

여러 Namespace에서 공통으로 사용하는 Secret을 개별적으로 생성하고 관리하는 작업을 줄이기 위해 ClusterExternalSecret을 구성했다.

Namespace Label을 기준으로 Secret 배포 대상을 지정하고, 조건에 해당하는 Namespace에 ExternalSecret이 자동으로 생성되도록 했다.

```yaml
apiVersion: external-secrets.io/v1
kind: ClusterExternalSecret
metadata:
  name: cluster-aws-secret-manager
spec:
  externalSecretName: aws-secret-manager
  refreshTime: 30s

  namespaceSelector:
    matchLabels:
      access-aws-secret-manager: "true"

  externalSecretSpec:
    refreshInterval: 30s
    secretStoreRef:
      kind: ClusterSecretStore
      name: aws-secrets-manager
    target:
      name: aws-secret-manager
    data:
      - secretKey: DB_USERNAME
        remoteRef:
          key: db/credentials
          property: username
```

Secret이 필요한 Namespace에는 다음과 같이 Label을 추가했다.

```bash
kubectl label namespace <NAMESPACE> \
  access-aws-secret-manager=true
```

```mermaid
flowchart TD
    A[ClusterExternalSecret] --> B{Namespace Label}
    B -->|일치| C[ExternalSecret 생성]
    B -->|불일치| D[배포 대상 제외]
    E[AWS Secrets Manager] --> F[External Secrets Operator]
    C --> F
    F --> G[Kubernetes Secret]
    G --> H[Application Pod]
```

신규 Namespace를 생성할 때 공통 Secret을 별도로 생성하지 않고, 지정된 Label을 추가하여 Secret 배포를 처리할 수 있도록 구성했다.

### 4.4 Secret 동기화 주기

| 설정 | 설정값 | 역할 |
|---|---|---|
| refreshTime | 30s | Namespace 선택 조건 및 ExternalSecret 배포 상태 확인 |
| refreshInterval | 30s | AWS Secrets Manager와 Kubernetes Secret 간 데이터 동기화 |

ClusterExternalSecret의 배포 대상 확인 주기와 ExternalSecret의 데이터 동기화 주기를 구분하여 설정했다.

## 5. External Secrets Helm Chart 구성

External Secrets Operator의 기본 Helm Chart에 ClusterSecretStore, ExternalSecret 및 ClusterExternalSecret 관리를 위한 Custom Template을 추가했다.

관련 Kubernetes 리소스를 개별 YAML 파일로 관리하는 대신 Helm values에서 생성 여부와 세부 설정을 관리할 수 있도록 구성했다.

```yaml
ClusterSecretStore:
  create: true

ExternalSecret:
  create: false
  refreshInterval: 30s

clusterExternalSecret:
  create: true
  refreshTime: 30s
  refreshInterval: 30s
  namespaceLabel:
    key: access-aws-secret-manager
    value: "true"
```

주요 관리 항목은 다음과 같다.

- ClusterSecretStore 생성 여부
- ExternalSecret 및 ClusterExternalSecret 생성 여부
- AWS Secrets Manager 연결 정보
- Secret 동기화 주기
- Namespace Label 기반 배포 대상
- Secret Key 및 AWS Secrets Manager Property 매핑

공통 Secret은 ClusterExternalSecret을 이용하여 배포하고, 서비스별로 별도의 Secret이 필요한 경우 ExternalSecret을 사용할 수 있도록 구성했다.

## 6. Secret 및 ConfigMap 변경 관리

### 6.1 Reloader 구성 배경

External Secrets Operator를 통해 Kubernetes Secret이 갱신되더라도 환경변수로 Secret을 참조하는 기존 컨테이너에는 변경된 값이 자동으로 반영되지 않는다.

Secret 및 ConfigMap 변경 시 애플리케이션에 변경된 설정을 반영하기 위해 Stakater Reloader를 구성했다.

Reloader는 Helm Chart로 구성하고 Argo CD ApplicationSet을 이용하여 배포 및 설정을 관리했다.

### 6.2 Reloader Helm 설정

```yaml
reloader:
  watchGlobally: true
  reloadOnCreate: true
  resourceSelector:
    enabled: true
```

| 설정 | 설정값 | 역할 |
|---|---|---|
| watchGlobally | true | 클러스터 내 여러 Namespace 감시 |
| reloadOnCreate | true | Secret 및 ConfigMap 생성 이벤트 감지 |
| resourceSelector.enabled | true | Resource Selector 관련 기능 활성화 |

클러스터 내 여러 Namespace의 Secret 및 ConfigMap 변경을 감시하고, 워크로드에 설정된 재배포 조건에 따라 변경 사항을 반영하도록 구성했다.

### 6.3 Deployment Annotation

Secret 변경 시 재배포가 필요한 Deployment에 Reloader Annotation을 추가했다.

```yaml
metadata:
  annotations:
    secret.reloader.stakater.com/reload: "aws-secret-manager"
```

애플리케이션 Helm Chart에서도 Deployment Annotation을 설정할 수 있도록 관리했다.

```yaml
backend:
  annotations:
    secret.reloader.stakater.com/reload: "aws-secret-manager"
```

지정된 Secret이 변경되면 Reloader가 해당 워크로드의 Pod Template을 변경하여 Rolling Update를 유도하는 방식이다.

### 6.4 Secret 변경 및 재배포 흐름

```mermaid
flowchart TD
    A[AWS Secrets Manager 변경] --> B[External Secrets Operator]
    B --> C[Kubernetes Secret 갱신]
    C --> D[Reloader]
    D --> E{워크로드 재배포 조건}
    E -->|일치| F[Rolling Update]
    E -->|불일치| G[기존 Pod 유지]
    F --> H[변경된 Secret 적용]
```

Secret 배포 대상과 워크로드 재배포 대상을 구분하여 관리했다.

| 구분 | 관리 방식 |
|---|---|
| Secret 배포 대상 | Namespace Label |
| Secret 생성 및 동기화 | ClusterExternalSecret, ExternalSecret |
| 변경 감지 | Reloader |
| 워크로드 재배포 대상 | Deployment Annotation |

AWS Secrets Manager의 Secret 변경부터 Kubernetes Secret 동기화 및 애플리케이션 재배포까지 연계하여 구성했다.

## 7. 주요 구현 및 운영 개선 사항

| 구분 | 구현 및 개선 내용 |
|---|---|
| AWS 접근 권한 | IRSA 및 EKS Pod Identity 기반 권한 관리 |
| IAM 권한 분리 | 워크로드별 IAM Role 및 ServiceAccount 구성 |
| AWS 인증 | 임시 자격증명 사용 |
| Secret 관리 | AWS Secrets Manager 기반 중앙 관리 |
| Secret 동기화 | External Secrets Operator |
| 공통 Secret 배포 | Namespace Label 및 ClusterExternalSecret |
| Helm Chart | Secret 관리용 Custom Template 추가 |
| 변경 반영 | Reloader 기반 워크로드 재배포 |
| GitOps | Argo CD ApplicationSet 기반 배포 및 설정 관리 |

워크로드별 AWS 접근 권한을 분리하고, 애플리케이션의 Secret 관리와 배포 작업을 자동화했다.

Namespace Label을 이용하여 공통 Secret의 배포 대상을 관리하고, Deployment Annotation을 이용하여 Secret 변경 시 재배포가 필요한 워크로드를 지정했다.