# EKS Security 및 Secret 관리

## 1. 개요

Amazon EKS 환경에서 서비스별 AWS 리소스 접근 권한을 분리하고, 애플리케이션에서 사용하는 인증 정보 및 그 외 Secret의 관리와 배포를 자동화했다.

초기에는 IRSA를 사용했으며, 이후 EKS Pod Identity를 이용한 권한 관리 방식도 구성했다.

AWS Secrets Manager와 External Secrets Operator를 연동하여 Kubernetes Secret을 관리하고, Namespace Label을 이용한 공통 Secret 배포와 Reloader를 이용한 애플리케이션 재배포를 자동화했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| AWS 접근 권한 | AWS IAM, IRSA, EKS Pod Identity |
| AWS 인증 | OIDC, AWS STS |
| Secret 관리 | AWS Secrets Manager |
| Secret 동기화 | External Secrets Operator |
| 변경 감지 및 재배포 | Stakater Reloader |
| 배포 | Helm, Argo CD |

## 2. AWS 리소스 접근 권한 관리

### 2.1 서비스별 권한 분리

Jenkins, AWS Load Balancer Controller, Cluster Autoscaler 등 AWS 리소스에 접근해야 하는 서비스의 권한을 ServiceAccount 단위로 분리했다.

Worker Node의 IAM Role에 모든 권한을 부여하지 않고, 각 서비스에 필요한 IAM Role을 별도로 구성하여 SA에 부여했다.

| 서비스 | 접근 대상 | 사용 목적 |
|---|---|---|
| Jenkins | Amazon ECR | 컨테이너 이미지 Push/Pull |
| AWS Load Balancer Controller | ELB, EC2 | Load Balancer 관련 리소스 관리 |
| Cluster Autoscaler | EC2, Auto Scaling | Worker Node 자동 확장 및 축소 |
| External Secrets Operator | AWS Secrets Manager | Secret 조회 및 동기화 |
| S3 Log Sync DaemonSet | Amazon S3 | 서비스 로그 백업 |

서비스별 IAM Policy, IAM Role 및 ServiceAccount를 구성하고, AWS Access Key를 직접 발급하여 관리하는 대신 IRSA와 EKS Pod Identity를 이용하여 AWS 리소스에 접근하도록 구성했다.

### 2.2 IRSA 구성

초기에는 IRSA(IAM Roles for Service Accounts)를 이용하여 AWS 접근 권한을 관리했다.

```mermaid
flowchart LR
    A[Application Pod] --> B[ServiceAccount Token]
    B --> C[AWS STS]
    C --> D[Temporary Credentials]
    D --> A
    A --> E[AWS Resource]
```

**IRSA 구성 절차**

1. EKS Cluster의 OIDC Provider를 IAM에 등록
2. 서비스별 IAM Policy 및 IAM Role 생성
3. IAM Role의 Trust Policy에 OIDC Provider, Namespace 및 ServiceAccount 조건 설정
4. ServiceAccount Annotation에 IAM Role ARN 지정
5. Pod에 해당 ServiceAccount 적용

IAM Role의 Trust Policy에 Namespace와 ServiceAccount를 명시하여 지정된 ServiceAccount를 사용하는 Pod만 해당 IAM Role을 사용할 수 있도록 했다.

### 2.3 Jenkins IRSA 적용

Jenkins에서 빌드한 컨테이너 이미지를 Amazon ECR에 업로드하기 위해 IRSA를 적용했다.

Jenkins 전용 ServiceAccount를 생성하고 ECR 접근 권한이 부여된 IAM Role을 연결했다.

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: jenkins-irsa
  namespace: jenkins
  annotations:
    eks.amazonaws.com/role-arn: <JENKINS_IAM_ROLE_ARN>
```

해당 ServiceAccount를 사용하는 Jenkins Pod는 별도의 AWS Access Key 설정 없이 IRSA를 통해 Amazon ECR에 접근한다.

Jenkins Pipeline 및 컨테이너 이미지 빌드 구성은 CI/CD 문서에서 설명한다.

### 2.4 EKS Pod Identity 구성

IRSA를 이용한 권한 관리 이후 EKS Pod Identity 방식도 구성했다.

EKS Pod Identity는 IAM OIDC Provider 등록이나 ServiceAccount Annotation 설정 없이 Pod Identity Association을 통해 IAM Role과 ServiceAccount를 연결하는 방식이다.

```mermaid
flowchart LR
    A[Application Pod] --> B[Pod Identity Agent]
    B --> C[EKS Auth API]
    C --> B
    B --> A
    A --> D[AWS Resource]
```

**EKS Pod Identity 구성 절차**

1. EKS Pod Identity Agent Add-on 설치
2. 서비스별 IAM Policy 및 IAM Role 생성
3. Pod Identity용 IAM Trust Policy 설정
4. Kubernetes ServiceAccount 생성
5. Pod Identity Association 생성
6. Pod에 해당 ServiceAccount 적용

**IAM Role Trust Policy**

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

Pod Identity Association에서 Cluster, Namespace, ServiceAccount 및 IAM Role을 지정한다.

**Association 생성**

```bash
aws eks create-pod-identity-association \
  --cluster-name <CLUSTER_NAME> \
  --namespace <NAMESPACE> \
  --service-account <SERVICE_ACCOUNT> \
  --role-arn <IAM_ROLE_ARN>
```

**Association 조회**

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

EKS Pod Identity는 클러스터별 OIDC Provider 등록과 IAM Role의 Trust Policy 관리 작업을 줄일 수 있으며, 기존 IRSA 방식과 함께 사용할 수 있다.

## 3. AWS Secrets Manager 연동

### 3.1 구성 배경

DB 접속 정보 등 애플리케이션에서 사용하는 민감정보를 Git Repository에 저장하지 않기 위해 AWS Secrets Manager를 사용했다.

External Secrets Operator를 이용하여 AWS Secrets Manager의 데이터를 Kubernetes Secret으로 동기화하고, 애플리케이션에서 해당 Secret을 참조하도록 구성했다.

```mermaid
flowchart LR
    A[AWS Secrets Manager] --> B[External Secrets Operator]
    B --> C[Kubernetes Secret]
    C --> D[Application Pod]
```

Git Repository에는 Secret 참조 정보와 배포 설정만 저장하고, 실제 민감정보의 원본은 AWS Secrets Manager에서 관리했다.

### 3.2 External Secrets Operator 구성

External Secrets Operator를 Helm Chart로 배포하고 AWS Secrets Manager 접근에 필요한 IAM Role과 ServiceAccount를 구성했다.

IAM Policy에는 Secret 조회에 필요한 권한과 접근 가능한 Secret의 범위를 지정했다.

- secretsmanager:GetSecretValue
- secretsmanager:DescribeSecret

| 리소스 | 역할 |
|---|---|
| ClusterSecretStore | AWS Secrets Manager 연결 정보 관리 |
| ExternalSecret | Namespace 단위 Secret 생성 및 동기화 |
| ClusterExternalSecret | 여러 Namespace에 ExternalSecret 자동 생성 |
| Secret | 애플리케이션에서 사용하는 Secret 데이터 |

## 4. Kubernetes Secret 배포 자동화

### 4.1 ClusterSecretStore

AWS Secrets Manager 연결 정보는 ClusterSecretStore에서 관리했다.

**IRSA 기반 ClusterSecretStore 설정 예시**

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

AWS Secrets Manager 접근에 사용할 ServiceAccount와 Region을 지정하고, 각 ExternalSecret에서 공통으로 참조하도록 했다.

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

AWS Secrets Manager의 Secret 이름 및 Property를 Kubernetes Secret의 Key와 매핑했다.

위 설정에서는 `db/credentials`의 `username` 값을 Kubernetes Secret의 `DB_USERNAME`으로 저장한다.

### 4.3 ClusterExternalSecret

여러 Namespace에서 공통으로 사용하는 Secret을 매번 생성하지 않도록 ClusterExternalSecret을 구성했다.

Namespace에 지정된 Label이 있으면 해당 Namespace에 ExternalSecret이 자동으로 생성된다.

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

공통 Secret이 필요한 Namespace에는 다음과 같이 Label을 추가했다.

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

신규 Namespace에서도 Label 추가만으로 공통 Secret을 사용할 수 있다.

### 4.4 Secret 동기화 주기

| 설정 | 설정값 | 설명 |
|---|---|---|
| refreshTime | 30s | ClusterExternalSecret의 배포 대상 확인 주기 |
| refreshInterval | 30s | AWS Secrets Manager의 Secret 동기화 주기 |

## 5. External Secrets Helm Chart 구성

External Secrets Operator의 기본 Helm Chart에 ClusterSecretStore, ExternalSecret 및 ClusterExternalSecret 생성을 위한 Custom Template을 추가했다.

각 리소스를 별도의 YAML 파일로 관리하지 않고 Helm values에서 생성 여부와 설정값을 관리했다.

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

**Helm values 관리 항목**

- ClusterSecretStore 생성 여부
- ExternalSecret 및 ClusterExternalSecret 생성 여부
- AWS Secrets Manager 연결 정보
- Secret 동기화 주기
- Secret 배포 대상 Namespace Label
- Secret Key 및 AWS Secrets Manager Property 매핑

공통 Secret은 ClusterExternalSecret을 사용하고, 서비스별로 별도의 Secret이 필요한 경우 ExternalSecret을 사용할 수 있도록 했다.

## 6. Secret 및 ConfigMap 변경 관리

### 6.1 Reloader 구성 배경

External Secrets Operator를 통해 Kubernetes Secret이 갱신되더라도 환경변수로 Secret을 참조하는 기존 컨테이너에는 변경된 값이 자동으로 반영되지 않는다.

Secret 및 ConfigMap 변경 시 애플리케이션을 자동으로 재배포하기 위해 Stakater Reloader를 사용했다.

Reloader는 Helm Chart로 구성하고 Argo CD ApplicationSet을 이용하여 배포했다.

### 6.2 Reloader Helm 설정

```yaml
reloader:
  watchGlobally: true
  reloadOnCreate: true
  resourceSelector:
    enabled: true
```

| 설정 | 설정값 | 설명 |
|---|---|---|
| watchGlobally | true | 클러스터 내 여러 Namespace 감시 |
| reloadOnCreate | true | Secret 및 ConfigMap 생성 시에도 재배포 처리 |
| resourceSelector.enabled | true | Resource Selector 기능 활성화 |

### 6.3 Deployment Annotation

Secret 변경 시 재배포가 필요한 Deployment에 Reloader Annotation을 추가했다.

```yaml
metadata:
  annotations:
    secret.reloader.stakater.com/reload: "aws-secret-manager"
```

애플리케이션 Helm Chart에서도 Annotation을 설정할 수 있도록 구성했다.

```yaml
backend:
  annotations:
    secret.reloader.stakater.com/reload: "aws-secret-manager"
```

`aws-secret-manager` Secret이 변경되면 Reloader가 해당 Deployment의 Pod Template을 변경하여 Rolling Update를 실행한다.

### 6.4 Secret 변경 및 재배포 흐름

```mermaid
flowchart TD
    A[AWS Secrets Manager 변경] --> B[External Secrets Operator]
    B --> C[Kubernetes Secret 갱신]
    C --> D[Reloader]
    D --> E{Deployment Annotation 확인}
    E -->|재배포 대상| F[Rolling Update]
    E -->|재배포 대상 아님| G[기존 Pod 유지]
    F --> H[변경된 Secret 적용]
```

| 구분 | 관리 방식 |
|---|---|
| Secret 배포 대상 | Namespace Label |
| Secret 생성 및 동기화 | ClusterExternalSecret, ExternalSecret |
| Secret 변경 감지 | Reloader |
| 애플리케이션 재배포 대상 | Deployment Annotation |
