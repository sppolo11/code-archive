# CI/CD Pipeline

헤리트에서 사용했던 CI/CD 구성과 관련 설정 파일을 정리한 디렉터리이다.

AWS Code 시리즈를 활용한 초기(레거시 환경) CI/CD 구성부터 EKS를 도입하면서 Jenkins, Docker, Helm, Argo CD를 이용한 배포 파이프라인까지의 관련 자료를 정리하였다.

각 구성의 설치 방법보다는 실제 빌드와 배포가 어떤 흐름으로 이루어졌는지, 어떤 도구를 사용했으며 각 단계에서 어떤 작업을 수행했는지를 중심으로 정리하였다.

## 1. AWS Code 시리즈 기반 CI/CD

**사용 기술:** AWS CodeCommit, CodeBuild, CodeDeploy, CodePipeline

레거시 환경에서 AWS Code 시리즈를 활용하여 소스 코드 관리부터 빌드, 배포까지 연결하는 CI/CD 파이프라인을 구성하였다.

빌드 및 배포 과정의 자동화에 중점을 두었으며, CodePipeline을 통해 각 단계를 연결하였다.

주요 구성 요소는 다음과 같다.

- **CodeCommit:** 소스 코드 저장 및 버전 관리
- **CodeBuild:** 빌드 작업 수행
- **CodeDeploy:** 배포 작업 수행
- **CodePipeline:** 소스 변경부터 빌드·배포까지의 단계 연결


## 2. Jenkins + Helm + Argo CD 기반 CI/CD

**사용 기술:** Jenkins, AWS CodeCommit, Gitlab, Maven, Gradle, Docker, Amazon ECR, Helm, Argo CD, Kubernetes

Kubernetes 환경에서 Jenkins를 이용해 애플리케이션 빌드와 컨테이너 이미지 생성을 수행하고, Helm과 Argo CD를 통해 배포하는 파이프라인이다.

### 주요 배포 흐름

`CodeCommit(Gitlab) → Jenkins → Maven(Gradle) Test → Docker Build → Trivy Scan → ECR Push → Helm → Argo CD → Kubernetes`

**주요 구현 내용**

- AWS CodeCommit의 소스 변경 이벤트(Webhook)를 이용한 Jenkins Pipeline 실행
- Kubernetes Pod 기반 Jenkins Build Agent 사용
- Maven을 이용한 애플리케이션 테스트
- Docker 이미지 빌드 및 Amazon ECR 업로드
- 빌드한 이미지의 Commit ID를 Docker 이미지 태그로 사용
- Trivy Scan을 통한 보안성 검사
- Helm values 파일의 이미지 태그 변경 및 Git 저장소 반영
- Argo CD를 통한 애플리케이션 동기화 및 배포 상태 확인
- 단계별 빌드·배포 결과 Slack 알림

