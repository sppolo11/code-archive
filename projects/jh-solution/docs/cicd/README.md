# GitLab CI/CD 기반 애플리케이션 빌드 및 배포 자동화

## 1. 개요

GitLab CI/CD와 GitLab Runner를 기반으로 Backend 및 Frontend 애플리케이션의 테스트, 코드 품질 검사, 컨테이너 이미지 빌드, 보안 검사, 서버 배포 과정을 자동화하였다.

Docker Executor와 Shell Executor를 작업 특성에 따라 구분하고, Docker-in-Docker(DinD)를 이용한 이미지 빌드 환경과 Ansible 기반 서버 배포 환경을 구성하였다.

MinIO 기반 공유 캐시와 Docker Buildx Registry Cache를 적용하였으며, Google Chat을 통한 파이프라인 실패 알림과 수동 롤백 기능을 구성하였다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| CI/CD | GitLab CI/CD, GitLab Runner |
| Runner | Docker Executor, Shell Executor |
| Backend | Java 17, Gradle, Maven    |
| Frontend | Node.js, pnpm |
| 이미지 빌드 | Docker, Docker-in-Docker, Docker Buildx |
| 이미지 저장소 | GitLab Container Registry |
| 캐시 | MinIO, GitLab Runner Cache, Buildx Registry Cache |
| 코드 품질 | SonarQube |
| 보안 검사 | Trivy |
| 배포 자동화 | Ansible, Docker Compose |
| 실패 알림 | Google Chat Webhook |

## 2. CI/CD 파이프라인 구성

GitLab CI/CD 파이프라인은 기능별 YAML 파일로 분리하고, `include`, `extends`, `rules`를 이용하여 공통 설정과 환경별 실행 조건을 관리하였다.

```text
GitLab Repository
       |
       v
GitLab CI/CD Pipeline
       |
       +-- Prepare
       |
       +-- Test
       |    +-- Backend: Gradle
       |    +-- Frontend: pnpm
       |
       +-- Quality
       |    +-- SonarQube
       |
       +-- Secret Scan
       |    +-- Trivy
       |
       +-- Image Build
       |    +-- Docker Buildx + DinD
       |    +-- GitLab Container Registry
       |
       +-- Image Scan (stg / main)
       |    +-- Trivy
       |
       +-- Promote (stg / main)
       |    +-- Image Tag 관리
       |
       +-- Deploy
       |    +-- Shell Runner
       |    +-- Ansible
       |    +-- Docker Compose
       |
       +-- Notify (실패 시)
       |    +-- Google Chat
       |
       +-- Rollback (수동 실행)
            +-- Ansible
```

### 브랜치별 환경 구분

| 브랜치 | 배포 환경 | 주요 구성 |
|---|---|---|
| `develop` | 개발 | 테스트, 품질 검사, 이미지 빌드 및 배포 |
| `stg` | 스테이징 | 테스트, 품질 검사, 이미지 취약점 검사, 배포 |
| `main` | 운영 | 테스트, 품질 검사, 이미지 취약점 검사, 배포 |

브랜치와 변경 파일 경로에 따라 Job 실행 여부를 제어하고, 환경별 Runner Tag를 지정하여 작업 실행 대상을 구분하였다.

**관련 코드:** [Pipeline 공통 설정](../../src/cicd/.gitlab-ci/01_common.yml)

## 3. 주요 구현 내용

### 3.1 GitLab Runner 실행 환경 구성

CI/CD 작업 특성에 따라 Docker Executor와 Shell Executor를 구분하여 구성하였다.

**Docker Executor**

애플리케이션 테스트, SonarQube 분석, Trivy 검사, 컨테이너 이미지 빌드 등의 작업을 컨테이너 환경에서 실행하도록 구성하였다.

Docker 이미지 빌드에는 DinD 서비스를 사용하였으며, 이를 위해 Runner의 privileged 옵션을 활성화하였다.

**Shell Executor**

Ansible 기반 서버 배포 작업은 Shell Executor를 이용하여 실행하도록 구성하였다.

배포 Job에서 Ansible Inventory와 Playbook을 호출하고, 대상 서버에 Docker Compose 기반 애플리케이션을 배포하도록 구성하였다.

Runner Tag를 이용하여 빌드 작업과 배포 작업의 실행 환경을 구분하였다.

**관련 코드:** [GitLab Runner 설정](../../src/cicd/config.toml)

### 3.2 MinIO 기반 GitLab Runner 공유 캐시

GitLab Runner의 캐시 저장소로 MinIO를 연동하였다.

MinIO의 S3 호환 API를 이용하여 Runner Cache를 구성하고, 공유 캐시 옵션을 활성화하였다.

Backend의 Gradle 캐시와 Frontend의 pnpm 의존성 캐시를 GitLab CI Job에서 재사용할 수 있도록 설정하였다.

Docker 이미지 빌드에는 별도로 Buildx Registry Cache를 사용하여 애플리케이션 의존성 캐시와 컨테이너 이미지 빌드 캐시를 구분하였다.

### 3.3 Backend 및 Frontend 테스트와 코드 품질 검사

Backend는 Java 17 및 Gradle 기반 테스트 Job을 구성하고, 테스트 결과를 JUnit Report로 수집하도록 설정하였다.

Frontend는 Node.js 및 pnpm 기반 테스트 Job을 구성하고, 테스트 결과물을 Artifact로 보관하도록 설정하였다.

SonarQube를 이용하여 Backend와 Frontend의 정적 코드 분석을 수행하도록 구성하였다.

공통 Job Template과 `extends`를 이용하여 브랜치별 중복 설정을 줄이고, `rules:changes`를 통해 변경된 애플리케이션 영역에 따라 Job을 실행하도록 구성하였다.

**관련 코드**

- [Backend 테스트 및 SonarQube](../../src/cicd/.gitlab-ci/02_test-backend.yml)
- [Frontend 테스트 및 SonarQube](../../src/cicd/.gitlab-ci/03_test-frontend.yml)

### 3.4 Trivy 기반 보안 검사

Trivy를 이용하여 소스 코드의 Secret 노출 여부와 컨테이너 이미지 취약점을 검사하도록 구성하였다.

Secret Scan은 파일 시스템을 대상으로 실행하고, 이미지 취약점 검사는 `stg`, `main` 브랜치에서 `CRITICAL` 등급을 기준으로 수행하도록 설정하였다.

이미지 검사에 실패하면 이후 Promote 및 배포 단계가 진행되지 않도록 파이프라인을 구성하였다.

**관련 코드**

- [Secret Scan](../../src/cicd/.gitlab-ci/04_secret-scan.yml)
- [Image Scan](../../src/cicd/.gitlab-ci/06_image-scan.yml)

### 3.5 Docker Buildx 기반 이미지 빌드 및 관리

Docker Buildx와 DinD를 이용하여 Backend 및 Frontend 컨테이너 이미지를 빌드하고 GitLab Container Registry에 업로드하도록 구성하였다.

이미지 빌드 시 Registry Cache를 사용하여 빌드 레이어를 재사용할 수 있도록 설정하였다.

develop 브랜치에서는 Commit SHA와 latest 태그로 이미지를 저장하고, stg, main 브랜치에서는 scan-${CI_PIPELINE_ID} 태그로 이미지를 저장하도록 구성하였다.

stg, main 브랜치에서는 Trivy 이미지 검사를 통과한 이미지에 Commit SHA와 latest 태그를 추가하여 Registry에 저장하는 Promote 단계를 구성하였다.

`stg`, `main` 환경에는 이미지 검사 이후 Scan 태그를 Commit SHA 태그로 변환하여 배포에 사용할 이미지를 관리하는 Promote 단계를 추가하였다.

**관련 코드**

- [Docker 이미지 빌드](../../src/cicd/.gitlab-ci/05_build.yml)
- [이미지 Promote](../../src/cicd/.gitlab-ci/07_promote.yml)

### 3.6 Ansible 및 Docker Compose 기반 서버 배포

GitLab CI/CD의 Deploy Job에서 Ansible Playbook을 실행하여 대상 서버의 애플리케이션 배포를 자동화하였다.

Ansible Inventory를 개발, 스테이징, 운영 환경으로 구분하고, 브랜치에 따라 대상 서버 그룹을 선택하도록 구성하였다.

주요 배포 작업은 다음과 같다.

1. 배포에 필요한 변수 및 대상 환경 확인
2. 애플리케이션 디렉터리와 Docker 네트워크 준비
3. 환경 설정 파일 및 Docker Compose 파일 배포
4. GitLab Container Registry 인증
5. 배포 대상 이미지 Pull
6. Docker Compose를 이용한 컨테이너 재생성

Ansible Playbook에는 `serial: 1`을 적용하여 대상 서버를 한 대씩 처리하도록 구성하였다.

또한 GitLab CI/CD의 `resource_group`을 이용하여 동일 리소스 그룹에 대한 배포 Job이 동시에 실행되지 않도록 제어하였다.

**관련 코드**

- [배포 Pipeline](../../src/cicd/.gitlab-ci/08_deploy.yml)
- [Ansible 배포 Playbook](../../src/cicd/ansible/deploy.yml)
- [Ansible Inventory](../../src/cicd/ansible/inventory/hosts.yml)

### 3.7 Google Chat 기반 파이프라인 실패 알림

GitLab CI/CD 파이프라인에서 작업이 실패하면 Google Chat Webhook으로 알림을 전송하도록 구성하였다.

GitLab API를 이용하여 실패한 Job의 정보를 조회하고, 프로젝트명, 브랜치, 커밋 정보, 실패 Job 및 파이프라인 링크를 메시지에 포함하도록 구현하였다.

알림 전송 실패가 기존 파이프라인의 실패 처리에 추가적인 영향을 주지 않도록 알림 Job에는 `allow_failure` 옵션을 적용하였다.

**관련 코드:** [실패 알림](../../src/cicd/.gitlab-ci/09_notify.yml)

### 3.8 수동 롤백 구성

배포된 애플리케이션을 이전 컨테이너 이미지로 전환할 수 있도록 GitLab CI/CD의 Manual Job과 Ansible Playbook을 이용한 롤백 기능을 구성하였다.

롤백 시 `TARGET_IMAGE_TAG`를 입력받아 대상 이미지 태그를 지정하고, Docker Compose를 이용하여 선택한 서비스의 컨테이너를 재생성하도록 구현하였다.

롤백 Playbook에는 대상 디렉터리와 Compose 파일 존재 여부, 서비스 이름, Compose 설정 등을 확인하는 검증 단계를 포함하였다.

**관련 코드**

- [수동 롤백 Pipeline](../../src/cicd/.gitlab-ci/10_rollback.yml)
- [Ansible 롤백 Playbook](../../src/cicd/ansible/rollback.yml)

## 4. 소스 코드

CI/CD 구성 파일은 기능별로 분리하여 관리하였다.

| 파일 | 역할 |
|---|---|
| [`.gitlab-ci.yml`](../../src/cicd/.gitlab-ci.yml) | Pipeline 설정 파일 Include |
| [`01_common.yml`](../../src/cicd/.gitlab-ci/01_common.yml) | Stage, Workflow, 공통 변수 |
| [`02_test-backend.yml`](../../src/cicd/.gitlab-ci/02_test-backend.yml) | Backend 테스트 및 품질 검사 |
| [`03_test-frontend.yml`](../../src/cicd/.gitlab-ci/03_test-frontend.yml) | Frontend 테스트 및 품질 검사 |
| [`04_secret-scan.yml`](../../src/cicd/.gitlab-ci/04_secret-scan.yml) | Secret 검사 |
| [`05_build.yml`](../../src/cicd/.gitlab-ci/05_build.yml) | 컨테이너 이미지 빌드 |
| [`06_image-scan.yml`](../../src/cicd/.gitlab-ci/06_image-scan.yml) | 이미지 취약점 검사 |
| [`07_promote.yml`](../../src/cicd/.gitlab-ci/07_promote.yml) | 이미지 태그 관리 |
| [`08_deploy.yml`](../../src/cicd/.gitlab-ci/08_deploy.yml) | 서버 배포 |
| [`09_notify.yml`](../../src/cicd/.gitlab-ci/09_notify.yml) | 실패 알림 |
| [`10_rollback.yml`](../../src/cicd/.gitlab-ci/10_rollback.yml) | 수동 롤백 |
| [`ansible/`](../../src/cicd/ansible/) | Inventory 및 배포·롤백 Playbook |
| [`config.toml`](../../src/cicd/config.toml) | GitLab Runner 및 MinIO 공유 캐시 설정 |