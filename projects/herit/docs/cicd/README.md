# CI/CD Pipeline

기존 레거시 환경에서는 AWS Code 시리즈를 이용하여 애플리케이션 빌드와 배포를 자동화하였으며, Kubernetes(EKS) 환경에서는 Jenkins, Docker, Helm, Argo CD를 이용한 CI/CD 파이프라인을 구성함.

Kubernetes로 마이그레이션하지 않은 기존 서비스와 마이그레이션을 완료한 서비스는 각각의 환경에 맞는 배포 방식으로 관리함.

## 1. AWS Code 시리즈 기반 CI/CD

**구축 기간:** 2022.07 ~ 2022.12

**사용 기술:** AWS CodeCommit, CodeBuild, CodeDeploy, CodePipeline, Maven, Gradle, SonarQube, Shell Script, Slack

기존 레거시 환경에서는 AWS Code 시리즈를 활용하여 소스 코드 형상 관리부터 빌드, 테스트, 배포까지 연결하는 CI/CD 파이프라인을 구성함.

CodePipeline을 중심으로 각 단계를 연결하고, CodeBuild의 `buildspec.yml`과 CodeDeploy의 `appspec.yml`그리고 Shell Script를 이용하여 빌드 및 서버 배포 작업을 자동화함.

### 주요 배포 흐름

`CodePipeline (CodeCommit → CodeBuild → CodeDeploy → EC2 / On-premise)`

### 주요 구현 내용

**1. 소스 코드 및 빌드 관리**

- CodePipeline을 통한 소스 변경, 빌드, 배포 단계 연결
- AWS CodeCommit을 이용한 소스 코드 및 배포 설정 관리
- CodeBuild의 `buildspec.yml`을 이용한 빌드 과정 정의
- Maven 및 Gradle 기반 Java 애플리케이션 빌드 및 테스트
- SonarQube 연동을 통한 코드 정적 분석
- 빌드 결과물과 배포 설정 및 스크립트를 배포 Artifact로 구성

**2. 개발 및 운영 환경별 Build 구성**

개발 환경과 운영 환경에서 사용하는 애플리케이션 설정이 달랐기 때문에 CodeBuild 프로젝트를 dev/prod 환경으로 분리하여 구성.

각 환경에 필요한 설정 파일과 실행 정보를 기준으로 배포 Artifact를 생성하였으며, 최종 Artifact에는 다음 파일을 포함함.

- 애플리케이션 JAR 파일
- 환경별 config 파일
- 서비스 실행 스크립트
- 배포 및 백업 스크립트
- CodeDeploy `appspec.yml`

**3. CodeBuild 테스트 환경 처리**

사내 개발 환경에서는 DB와 Kafka 접속에 사설 IP 주소를 사용했으나, AWS CodeBuild에서는 사설IP로 접근 하지 못했음.

Maven Test 과정에서 개발 DB 및 Kafka 연결이 필요했기 때문에 빌드 시작 전 원본 config 파일을 별도로 보관하고, CodeBuild에서 접근 가능한 공인IP주소로 접속 정보를 변경.

테스트 및 빌드가 완료되면 원본 config 파일을 복원한 뒤 배포 Artifact를 생성하였음.

**4. SonarQube 연동**

개발팀에서 사용하던 SonarQube를 CodeBuild 과정에 연동하여 애플리케이션 빌드 시 코드 정적 분석을 함께 수행.

애플리케이션 빌드에 사용하는 Java 버전(Java8)과 SonarQube 분석에 필요한 Java 버전(Java11)이 달랐기 때문에 정적 코드 분석 단계에서 `JAVA_HOME`을 변경하여 실행하였음.

**5. EC2 및 On-premise 배포**

- AWS CodeDeploy를 이용한 EC2 및 On-premise 서버 배포 구성
- CodeDeploy Agent 설치 및 배포 대상 서버 등록
- `appspec.yml`을 이용한 배포 파일과 Lifecycle Hook 관리
- EC2 태그 및 배포 그룹을 이용한 배포 대상 관리

CodeDeploy Lifecycle Hook을 이용하여 배포 전 기존 파일 백업과 신규 파일 반영 이후 서비스 재시작을 수행.

```text
BeforeInstall
    ↓
Backup.sh
    ↓
신규 파일 배포
    ↓
ApplicationStart
    ↓
Restart.sh
```

**6. 배포 스크립트 자동화**

`Backup.sh`에서는 신규 버전을 반영하기 전에 기존 애플리케이션의 `bin`, `config` 디렉터리를 날짜별 디렉터리에 백업.

`Restart.sh`에서는 서비스 중지 및 시작 명령을 실행하고 프로세스 상태를 확인하였다. 서비스가 정상적으로 중지되거나 시작되지 않은 경우 재시도하도록 구성함.

서비스명, 브랜치, 배포 경로, 백업 경로 등의 값을 변수로 전달하여 서비스별 배포 작업에 적용.

배포 진행 상태 및 결과는 Slack으로 전송하도록 함.

**7. Rollback**

배포 과정에서 발생하는 실패와 배포 완료 이후 발견되는 애플리케이션 문제를 구분하여 대응하도록 함.

| 구분 | 복구 방식 |
| --- | --- |
| CodeDeploy 배포 실패 | CodeDeploy Rollback 설정을 이용한 복구 |
| 배포 완료 이후 애플리케이션 문제 발생 | 기존 `bin`, `config` 백업본을 이용한 수동 복구 |

CodeDeploy 배포 자체는 성공했으나 이후 애플리케이션에서 문제가 발견되는 경우에도 이전 버전으로 복구할 수 있도록 배포 전 백업 파일을 별도로 관리.

## 2. Jenkins + Helm + Argo CD 기반 CI/CD

**구축 기간:** 2025.03 ~ 2025.10

**사용 기술:** Jenkins, AWS CodeCommit, GitLab, Maven, Gradle, Docker, Amazon ECR, Amazon S3, AWS CodeDeploy, Helm, Argo CD, Kubernetes, Trivy, Slack

Kubernetes 환경에서는 Jenkins를 이용하여 애플리케이션 빌드 및 테스트, 컨테이너 이미지 생성과 배포 설정 변경을 자동화하였다.

Jenkins는 빌드와 이미지 관리, Helm 배포 설정 변경을 담당하고, Argo CD는 Git 저장소의 설정을 기준으로 Kubernetes 리소스를 동기화하도록 역할을 구분하였다.

Kubernetes로 이관하지 않은 기존 서비스는 기존 레거시 배포용 패키지를 생성하여 S3에 업로드하는 방식을 유지하였다.

### 주요 배포 흐름

```text
CodeCommit / GitLab
    ↓
Jenkins (Kubernetes Build Agent)
    ↓
Build / Test
    ↓
JAR Artifact
    │
    ├─ 기존 서버 기반 서비스
    │     ↓
    │   배포 패키지 생성
    │     ↓
    │   Amazon S3
    │     ↓
    │   CodeDeploy
    │     ↓
    │   EC2 / On-premise
    │
    └─ Kubernetes 기반 서비스
          ↓
        Docker Build
          ↓
        Trivy Scan
          ↓
        Amazon ECR
          ↓
        Helm 설정 변경
          ↓
        Argo CD Sync
          ↓
        Amazon EKS
```

### 주요 구현 내용

**1. Jenkins Pipeline 및 Kubernetes Build Agent 구성**

Jenkins Pipeline을 코드로 관리하고, Kubernetes Pod 기반 Build Agent를 이용하여 빌드 작업을 수행하도록 구성.

- AWS CodeCommit 및 GitLab 소스 변경 이벤트를 이용한 Jenkins Pipeline 실행
- Generic Webhook Trigger를 통한 저장소, 브랜치 및 Commit ID 정보 전달
- 저장소명 및 브랜치 조건에 따른 Pipeline 실행
- Kubernetes Pod Template을 이용한 Build Agent 구성
- Jenkins Helm Chart 및 JCasC를 이용한 Jenkins 설정 관리
- Jenkins Credentials를 이용한 Git 저장소 및 외부 서비스 인증 정보 관리

**2. 애플리케이션 빌드 및 테스트**

Jenkins Pipeline에서 애플리케이션 소스 코드를 Checkout한 후 Maven 및 Gradle을 이용한 빌드와 테스트를 수행.

빌드된 JAR 파일은 Jenkins Artifact로 보관하였으며, 배포 대상에 따라 서버 배포용 패키지 또는 Docker 이미지 생성 단계로 연결함.

**3. 기존 서버 기반 서비스의 배포 패키지 관리**

Kubernetes로 마이그레이션하지 않은 서비스는 기존 레거시 서버 환경에서 사용할 수 있도록 JAR 파일, 실행 스크립트, 환경 설정 파일 등을 배포 패키지로 구성함.

서비스와 브랜치에 따라 배포 설정 및 실행 스크립트를 준비하고, 생성된 배포 패키지를 Amazon S3에 업로드하였음.

S3에는 Git Commit ID별 경로와 최신 버전 경로를 사용하여 배포 산출물을 관리.

기존 서버의 배포 방식은 AWS CodeDeploy를 유지함.

**4. Docker 이미지 빌드 및 관리**

Kubernetes로 마이그레이션한 서비스는 빌드된 애플리케이션을 Docker 이미지로 생성하고 Amazon ECR에 업로드하는 과정을 자동화함.

이미지 태그에는 Git Commit ID의 앞 8자리를 사용하여 빌드 결과물과 소스 코드 변경 이력을 매핑시킴.

빌드한 이미지에는 Commit ID와 `latest` 태그를 부여하고 Amazon ECR에 업로드하도록 구성.

**5. 컨테이너 이미지 보안 검사**

Docker 이미지 생성 이후 Trivy를 이용하여 컨테이너 이미지의 취약점을 검사하는 단계를 추가.

`HIGH`, `CRITICAL` 등급의 취약점을 검사하고, 해당 취약점이 발견되면 Pipeline이 실패하도록 설정.

보안 검사를 ECR Push 이전에 배치하여 검사 결과에 따라 이미지 업로드 여부를 결정하도록 구성.

**6. Helm 기반 배포 설정 관리**

애플리케이션 이미지 빌드와 ECR 업로드가 완료되면 Jenkins에서 Helm values 파일의 이미지 태그를 변경하도록 구성.

- `yq`를 이용하여 `values-custom.yaml`의 이미지 태그 변경
- `helm template`을 이용한 Kubernetes 매니페스트 생성
- 변경된 values 파일과 매니페스트를 Git 저장소에 Commit 및 Push

**7. Argo CD 기반 GitOps 배포**

Git 저장소의 Helm Chart를 기준으로 Argo CD를 통해 애플리케이션을 배포하고 관리.

Jenkins Pipeline에서는 Helm 설정 변경 후 Argo CD CLI를 이용하여 애플리케이션 동기화를 실행.

- `argocd app sync`를 이용한 애플리케이션 실시간 동기화
- `argocd app wait`를 이용한 배포 작업 및 Health 상태 확인
- 배포 상태가 정상으로 전환되지 않으면 Sync 및 Health 상태 조회
- 배포 확인 실패 시 Jenkins Pipeline 실패 처리

이를 통해 빌드부터 Kubernetes 배포 상태 확인까지 하나의 Pipeline에서 관리함.

**8. Slack 빌드·배포 알림**

Jenkins Pipeline의 주요 단계별 성공 및 실패 결과를 Slack으로 알림 전송하도록 함.

애플리케이션 테스트, Docker 이미지 빌드, 이미지 보안 검사, ECR 업로드, Helm 설정 변경, Argo CD 배포 각각 단계마다 알림을 적용.

알림에는 서비스명, 브랜치 및 Commit ID를 포함하여 어떤 변경 사항에 대한 빌드·배포 결과인지 확인할 수 있도록 함.

### 설치 트러블슈팅

**Jenkins JCasC Kubernetes Cloud 설정 중복**

Jenkins Helm Chart에서 `JCasC.defaultConfig: true`로 기본 Kubernetes Cloud가 생성되는 상태에서 `configScripts`를 이용하여 동일한 이름의 Kubernetes Cloud를 추가하면서 설정이 중복되는 문제가 발생.

기본 Cloud에는 필요한 Agent Pod Template이 정의되어 있지 않아 일부 빌드에서 컨테이너를 찾지 못하는 오류가 발생하였다.

원인을 확인한 뒤 `JCasC.defaultConfig: false`로 변경하고 Kubernetes Cloud 설정을 사용자 정의 JCasC로 단일화하여 문제를 해결하였다.

## 3. 관련 소스 코드

| 구분 | 관련 소스 코드 |
| --- | --- |
| AWS Code 시리즈 | [AWS CodePipeline 설정 및 배포 스크립트](../../src/cicd/aws_code_pipeline/) |
| Jenkins Pipeline | [Jenkinsfile](../../src/cicd/jenkins_pipeline/jenkinsfile) |
| Helm Chart | [Helm Charts](../../src/helm/helm-charts/) |

## 4. 추후 관련 프로젝트

- [JH Solution — GitLab Runner 기반 CI/CD](../../../jh-solution/README.md)

