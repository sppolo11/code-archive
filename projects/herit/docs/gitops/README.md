# Argo CD 기반 GitOps 구축 및 운영

## 1. 개요

Amazon EKS 환경에서 애플리케이션 배포 및 Kubernetes 리소스 관리를 위해 Argo CD를 구축했다.

애플리케이션별 Helm Chart를 Git 저장소에서 관리하고, Argo CD가 Helm Chart를 기반으로 Kubernetes 리소스를 배포하고 동기화하도록 구성했다.

초기에는 ApplicationSet을 이용하여 여러 애플리케이션을 자동 생성하고 관리하였으며, 이후 서비스별 운영 요구사항에 따라 개별 Application 방식도 적용했다.

Jenkins Pipeline과 연동하여 애플리케이션 빌드, 컨테이너 이미지 생성, Helm Chart 변경 및 Argo CD Application 동기회 맟 상태 확인까지 자동화했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| GitOps | Argo CD |
| 배포 구성 | Helm |
| 컨테이너 운영 | Kubernetes, Amazon EKS |
| CI | Jenkins |
| 형상 관리 | AWS CodeCommit, GitLab |
| 컨테이너 이미지 | Amazon ECR |
| 배포 결과 알림 | Slack |

## 2. GitOps 아키텍처

```mermaid
flowchart TD
    Developer[Developer] --> Source[Source Code Repository]
    Source -->|Webhook| Jenkins[Jenkins Pipeline]

    Jenkins --> Build[Application Build / Test]
    Build --> Image[Container Image Build]
    Image --> ECR[Amazon ECR]

    Jenkins --> Values[Helm Values 이미지 Tag 변경]
    Values --> Render[Helm Template]
    Render --> Git[Helm Chart Repository]

    Git --> ArgoCD[Argo CD]
    Jenkins -. Sync 요청 .-> ArgoCD

    ArgoCD --> EKS[Amazon EKS]
    ECR -->|Image Pull| EKS

    ArgoCD -. 배포 상태 확인 .-> Jenkins
    Jenkins --> Slack[Slack Notification]
```

Jenkins는 애플리케이션 빌드와 컨테이너 이미지 생성, Helm Chart 변경을 담당하고, Kubernetes 리소스의 실제 배포 및 상태 관리는 Argo CD에서 수행하도록 구성했다.

Git 저장소를 기준으로 배포 설정을 관리하여 애플리케이션의 이미지 버전과 설정 변경 이력을 확인할 수 있도록 했다.

## 3. Argo CD 구축

### 3.1 Helm Chart 구성

Argo CD 공식 Helm Chart를 내려받아 EKS 운영 환경에 맞게 설정하고, 변경된 Chart를 Git 저장소에서 관리했다.

주요 구성은 다음과 같다.

- Argo CD Server 및 Controller 구성
- Git Repository 연결 및 인증 설정
- RBAC 및 CLI 접근 권한 설정
- 전용 Worker Node 배치
- AWS Load Balancer Controller 기반 Ingress
- ACM 인증서를 이용한 HTTPS 접근
- Git Repository 변경 확인 주기 설정

### 3.2 Worker Node 배치

Argo CD와 일반 애플리케이션의 실행 영역을 분리하기 위해 전용 Worker Node를 구성했다.

Helm values에서 nodeSelector와 tolerations를 설정하여 Argo CD 구성 요소가 지정된 Worker Node에 배치되도록 했다.

세부 배치 정책은 [Auto Scaling 및 Scheduling](../eks/04-scaling.md) 문서에서 설명한다.

### 3.3 외부 접근 구성

AWS Load Balancer Controller를 이용하여 Argo CD Server의 Ingress를 구성하고, ACM 인증서를 적용하여 HTTPS로 접근하도록 했다.

고정 IP 접근이 필요한 환경에서는 EIP, NLB 및 ALB를 연동했다.

Load Balancer 및 Health Check 구성은 [Networking 및 Load Balancer](../eks/06-networking.md) 문서에서 설명한다.

### 3.4 Git Repository 및 인증 정보 관리

Argo CD에서 Application별 Helm Chart가 저장된 Git Repository에 접근할 수 있도록 Repository 인증 정보를 구성했다.

AWS Secrets Manager와 External Secrets Operator를 이용하여 Repository 접근에 필요한 인증 정보를 Kubernetes Secret으로 관리하는 구성도 적용했다.

Argo CD에서 사용하는 Repository Secret의 Label과 인증 정보 형식에 맞춰 Secret을 구성했다.

## 4. ApplicationSet 기반 배포 관리

### 4.1 Git Directory Generator

초기에는 ApplicationSet의 Git Directory Generator를 이용하여 Git 저장소의 디렉터리 구조를 기준으로 여러 Application을 자동 생성하도록 구성했다.

서비스별 Helm Chart가 추가되면 해당 경로를 탐색하여 Application을 생성하는 방식으로 관리했다.

```mermaid
flowchart TD
    Git[Helm Chart Repository] --> AS[ApplicationSet]

    AS --> A[Application A]
    AS --> B[Application B]
    AS --> C[Application C]

    A --> HA[Helm Chart A]
    B --> HB[Helm Chart B]
    C --> HC[Helm Chart C]

    HA --> EKS[Amazon EKS]
    HB --> EKS
    HC --> EKS
```

### 4.2 ApplicationSet 구성

piggybank2 서비스의 ApplicationSet에서는 Git 저장소의 `helm-charts/piggybank2/*` 경로를 탐색하여 Application을 생성하도록 구성했다.

```yaml
apiVersion: argoproj.io/v1alpha1
kind: ApplicationSet
metadata:
  name: applicationset-piggybank2
  namespace: argocd
spec:
  generators:
    - git:
        repoURL: <HELM_CHART_REPOSITORY>
        revision: master
        directories:
          - path: helm-charts/piggybank2/*
        requeueAfterSeconds: 30

  template:
    metadata:
      name: '{{path.basename}}'
    spec:
      project: herit
      source:
        repoURL: <HELM_CHART_REPOSITORY>
        targetRevision: master
        path: '{{path}}'
        helm:
          valueFiles:
            - values.yaml
            - values-custom.yaml
      destination:
        server: https://kubernetes.default.svc
        namespace: piggybank2
      syncPolicy:
        automated:
          prune: true
          selfHeal: true
```

Git 디렉터리 이름을 Application 이름으로 사용하고, 해당 디렉터리의 Helm Chart를 배포 대상으로 지정했다.

ApplicationSet의 Git Directory Generator는 30초 간격으로 저장소를 확인하도록 설정했다.

### 4.3 업무 영역별 ApplicationSet 관리

일반 애플리케이션뿐 아니라 Kubernetes 운영에 필요한 플랫폼 구성 요소도 업무 영역별 ApplicationSet으로 구분했다.

| ApplicationSet | 관리 대상 |
|---|---|
| piggybank2 | 서비스 애플리케이션 |
| kube-system | AWS Load Balancer Controller, Cluster Autoscaler |
| monitoring | Prometheus, Grafana 및 모니터링 구성 요소 |
| observability | Loki, Promtail 등 로그 수집 및 저장 |
| logging | S3 로그 백업 및 로그 관리 |
| external-secrets | External Secrets Operator |
| reloader | Secret 및 ConfigMap 변경 반영 |

업무 영역별로 Helm Chart 디렉터리와 ApplicationSet을 구분하여 관리했다.

## 5. 개별 Application 관리 방식 적용

### 5.1 ApplicationSet 운영 시 고려 사항

ApplicationSet은 여러 Application을 동일한 정책으로 생성하고 관리하는 데 적합했다.

그러나 운영 과정에서 특정 애플리케이션의 자동 동기화를 일시적으로 중지하거나 배포 설정을 개별적으로 변경해야 하는 경우가 있었다.

ApplicationSet에서 생성한 Application은 ApplicationSet Controller의 관리 대상이므로, Application에서 직접 변경한 설정이 다시 ApplicationSet의 정의에 따라 반영될 수 있었다.

서비스별 배포 정책과 개별 제어가 필요한 환경에서는 Application을 직접 관리하는 방식으로 변경했다.

### 5.2 Application 구성

echall 서비스에서는 애플리케이션별 Application YAML을 작성하여 개별적으로 관리했다.

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: ami-service
  namespace: argocd
  finalizers:
    - resources-finalizer.argocd.argoproj.io
  labels:
    argocd.argoproj.io/instance: echall
spec:
  project: herit
  source:
    repoURL: <HELM_CHART_REPOSITORY>
    targetRevision: master
    path: helm-charts/echall/ami-service
    helm:
      valueFiles:
        - values.yaml
        - values-custom.yaml
  destination:
    server: https://kubernetes.default.svc
    namespace: echall
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
```

Application별 Helm Chart 경로, 배포 Namespace 및 동기화 정책을 개별적으로 지정했다.

이를 통해 특정 애플리케이션의 배포 설정과 자동 동기화 정책을 독립적으로 관리할 수 있도록 했다.

### 5.3 Application과 ApplicationSet 사용 기준

| 구분 | Application | ApplicationSet |
|---|---|---|
| Application 생성 | 개별 YAML 정의 | Generator 기반 자동 생성 |
| 관리 단위 | 개별 애플리케이션 | 여러 애플리케이션 |
| 동기화 정책 | Application별 관리 | Template 기반 관리 |
| 개별 설정 변경 | 직접 변경 가능 | ApplicationSet 정의에서 관리 |
| 주요 적용 대상 | 개별 운영 정책이 필요한 서비스 | 공통 정책으로 관리하는 서비스 및 플랫폼 구성 요소 |

여러 Application을 자동 생성하고 관리하기 위해 ApplicationSet을 사용했으며, 자동 동기화 정책이나 설정을 서비스별로 변경해야 하는 경우 개별 Application으로 관리했다.

## 6. 동기화 및 리소스 관리

### 6.1 Automated Sync

Git 저장소의 변경 사항을 Kubernetes 환경에 자동으로 반영하기 위해 Automated Sync를 구성했다.

```yaml
syncPolicy:
  automated:
    prune: true
    selfHeal: true
```

| 설정 | 역할 |
|---|---|
| automated | Git 변경 사항에 따른 자동 동기화 |
| prune | Git에서 제거된 관리 대상 리소스 삭제 |
| selfHeal | 클러스터에서 변경된 리소스를 Git에 정의된 상태로 복구 |

Git 저장소와 Kubernetes 리소스 간 Helm Chart 차이를 관리하고, Git에 저장된 Helm Chart대로  배포 상태를 유지하도록 구성했다.

### 6.2 Sync Wave

리소스별 배포 순서를 관리하기 위해 Argo CD Sync Wave Annotation을 Helm Template에 적용했다.

```yaml
metadata:
  annotations:
    argocd.argoproj.io/sync-wave: "10"
```

Application Chart에서는 다음과 같이 배포 순서를 구성했다.

| 리소스 | Sync Wave |
|---|---:|
| ConfigMap | 0 |
| Service | 1 |
| Deployment | 10 |

```mermaid
flowchart LR
    A["ConfigMap (0)"] --> B["Service (1)"]
    B --> C["Deployment (10)"]
```

애플리케이션 실행에 필요한 설정 및 서비스 리소스가 Deployment보다 먼저 적용되도록 구성했다.

### 6.3 Reloader 연동 및 Ignore Differences

Secret 변경 시 Reloader를 이용하여 애플리케이션을 재시작하도록 구성했다.

외부 Controller에서 관리하는 일부 Annotation이 Git에 정의된 상태와 다르더라도 불필요한 OutOfSync 상태로 표시되지 않도록 Application의 `ignoreDifferences` 설정을 활용했다.

```yaml
ignoreDifferences:
  - kind: Deployment
    jsonPointers:
      - /spec/template/metadata/annotations/rollme
```

Reloader 및 Secret 관리 구성은 [Security 및 Secret 관리](../eks/07-security.md) 문서에서 설명한다.

### 6.4 Application 삭제 정책

Application 삭제 시 관리 대상 Kubernetes 리소스도 함께 정리할 수 있도록 Resource Finalizer를 설정했다.

```yaml
metadata:
  finalizers:
    - resources-finalizer.argocd.argoproj.io
```

Application 삭제 시 해당 Application이 관리하는 Kubernetes 리소스의 삭제 여부를 고려하여 Finalizer를 관리했다.

## 7. Jenkins Pipeline 연동

### 7.1 CI와 CD 역할 분리

Jenkins와 Argo CD의 역할을 다음과 같이 구분했다.

| 구분 | Jenkins | Argo CD |
|---|---|---|
| 소스 코드 Build 및 Test | 수행 | - |
| 컨테이너 이미지 생성 | 수행 | - |
| Amazon ECR Push | 수행 | - |
| Helm Chart 이미지 Tag 변경 | 수행 | - |
| Git 저장소 변경 반영 | 수행 | 참조 |
| Kubernetes 리소스 배포 | - | 수행 |
| Git과 클러스터 상태 비교 | - | 수행 |
| 배포 결과 확인 | CLI를 이용한 확인 | 상태 관리 |

Jenkins에서 Kubernetes Manifest를 직접 적용하지 않고, Helm Chart 저장소의 변경 사항을 기준으로 Argo CD가 배포하도록 구성했다.

### 7.2 Helm Chart 이미지 Tag 변경

Jenkins Pipeline에서 애플리케이션 빌드 및 컨테이너 이미지 생성을 완료하면 Git Commit ID를 이미지 Tag로 사용했다.

이미지를 Amazon ECR에 Push한 후 `yq`를 이용하여 Helm Chart의 `values-custom.yaml`에 새로운 이미지 Tag를 반영했다.

```yaml
image:
  tag: "<COMMIT_SHA>"
```

이후 `helm template`을 실행하여 렌더링된 Kubernetes Manifest를 생성하고, 변경된 values 파일과 함께 Git 저장소에 Commit 및 Push했다.

```mermaid
flowchart TD
    A[Container Image Build] --> B[Amazon ECR Push]
    B --> C[values-custom.yaml 수정]
    C --> D[helm template]
    D --> E[Git Commit / Push]
    E --> F[Argo CD Sync]
```

실제 배포할 컨테이너 이미지 버전과 Kubernetes 설정 변경 내역을 Git 저장소에서 관리했다.

### 7.3 Argo CD Sync

Helm Chart 저장소에 변경 사항을 반영한 후 Jenkins Pipeline에서 Argo CD CLI를 이용하여 동기화를 요청했다.

```bash
argocd app sync "${SERVICE}"
```

Argo CD의 자동 동기화와 별개로 Jenkins Pipeline에서 명시적으로 Sync를 요청하여 이미지 생성 이후 배포 반영까지의 대기 시간을 줄이도록 구성했다.

### 7.4 배포 상태 확인

Sync 요청 이후 애플리케이션의 Health 상태와 배포 작업 완료 여부를 확인했다.

```bash
argocd app wait "${SERVICE}" \
  --health \
  --operation \
  --timeout 300
```

정해진 시간 내에 배포 상태 확인이 완료되지 않으면 Application의 Sync 및 Health 상태를 조회하고 Jenkins Pipeline을 실패 처리하도록 구성했다.

컨테이너 이미지 생성 여부만으로 Pipeline 성공을 판단하지 않고, Argo CD의 배포 상태까지 확인하도록 했다.

### 7.5 배포 결과 알림

Jenkins Pipeline의 실행 결과에 따라 배포 성공 및 실패 정보를 Slack으로 전달했다.

소스 코드 변경부터 애플리케이션 빌드, 컨테이너 이미지 생성, Helm Chart 변경 및 Kubernetes 배포 상태 확인까지 하나의 Pipeline으로 연결했다.

Jenkins Pipeline의 세부 구성은 CI/CD 문서에서 별도로 설명한다.

## 8. 주요 구현 및 운영 경험

- Helm Chart 기반 Argo CD 구축 및 운영
- Git Repository 인증 정보 및 접근 권한 관리
- Git Directory Generator 기반 Application 자동 생성
- 업무 영역별 ApplicationSet 구성
- 서비스별 운영 정책을 고려한 개별 Application 관리
- Automated Sync, Prune 및 Self Heal 구성
- Sync Wave 기반 Kubernetes 리소스 배포 순서 관리
- Reloader 연동 및 외부 Controller 변경 사항 관리
- Jenkins Pipeline 기반 Helm Chart 이미지 Tag 변경 자동화
- Argo CD CLI 기반 Sync 및 배포 상태 확인
- Slack 기반 배포 결과 알림

## 9. 관련 문서

| 문서 | 주요 내용 |
|---|---|
| [EKS 구축 및 운영](../eks/README.md) | Kubernetes 운영 인프라 구성 |
| [Helm 기반 Application 배포 및 구성 관리](../helm/README.md) | Application Chart 및 배포 Template |
| [CI/CD](../cicd/README.md) | Jenkins Pipeline 및 컨테이너 이미지 빌드 |