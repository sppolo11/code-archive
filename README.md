# Code Archive

인프라 구축 및 운영 과정에서 작성한 코드와 설정 파일, 관련 기술 문서를 정리하는 저장소입니다.

AWS, Kubernetes, CI/CD, 운영 자동화 등 실제 업무에서 사용했던 자료를 중심으로 관리하고 있으며, 기존 구성의 개선 사항과 추가로 검증한 내용도 함께 기록합니다.

## Projects

### 01. HERIT

AWS 및 Kubernetes 기반 인프라 구축과 운영 과정에서 사용한 코드와 기술 문서를 정리하였습니다.

**주요 내용**

- **AWS / Kubernetes** — AWS 인프라 및 EKS 환경 구성과 운영
- **CI/CD** — AWS Code 시리즈, Jenkins, Docker, Helm, Argo CD 기반 빌드 및 배포 자동화
- **Helm Chart** — Kubernetes 애플리케이션 및 운영 도구의 배포 설정 관리
- **Operations / Automation** — Shell Script를 이용한 로그 점검, 데이터 처리 및 운영 작업 자동화

[HERIT](./projects/herit/)

### 02. JH

서버 및 서비스 인프라 구축과 운영 과정에서 사용한 설정과 관련 문서를 정리합니다.

[JH](./projects/jh/)

## Directory Structure

```text
code-archive/
├── README.md
└── projects/
    ├── herit/
    │   ├── doc/
    │   └── src/
    └── jh/
        ├── doc/
        └── src/
```

프로젝트별로 문서와 소스 코드를 구분하여 관리합니다.

| 디렉터리 | 내용 |
|---|---|
| `doc/` | 아키텍처, 설계 및 구현 방식, 운영 경험, 트러블슈팅 |
| `src/` | 실제 코드 및 설정 파일 |

## Documentation

프로젝트별 상세 구현 내용은 각 디렉터리의 `doc/`에서 확인할 수 있으며, 관련 소스 코드는 `src/`에 보관합니다.

Linux, Kubernetes, Terraform 등 공통 기술 지식은 별도의 Notion Tech Notes에서 관리합니다.


---


## (참고) Git Commit Type 정리

| Type | 의미 | 사용 상황 | 예시 |
|---|---|---|---|
| feat | 기능 추가 | 새로운 기능, 스크립트, 인프라 리소스 추가 | `feat(terraform): add VPC configuration` |
| fix | 버그 수정 | 코드 오류, 설정 문제 수정 | `fix(helm): correct resource limits` |
| docs | 문서 변경 | README, 기술 문서, 운영 매뉴얼 작성 및 수정 | `docs(eks): add cluster architecture` |
| refactor | 코드 리팩터링 | 기능 변경 없이 코드 구조 개선 | `refactor(scripts): simplify backup logic` |
| chore | 기타 관리 작업 | 저장소 초기화, 디렉터리 정리, 자료 보관 | `chore: initialize repository structure` |
| style | 코드 스타일 변경 | 들여쓰기, 공백, 코드 포맷팅 | `style(terraform): format configuration files` |
| test | 테스트 관련 | 테스트 코드 추가 및 수정 | `test(scripts): add backup validation` |
| perf | 성능 개선 | 실행 속도 및 리소스 사용량 최적화 | `perf(scripts): optimize log processing` |
| build | 빌드 관련 | 빌드 도구, 의존성, 패키징 설정 변경 | `build(docker): update base image` |
| ci | CI/CD 변경 | GitHub Actions, GitLab CI 등 파이프라인 변경 | `ci(gitlab): add Trivy security scan` |
| revert | 변경 되돌리기 | 이전 커밋의 변경 사항 취소 | `revert: revert incorrect configuration` |
