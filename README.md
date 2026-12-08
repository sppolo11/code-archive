# Code Archive

인프라 구축 및 운영 과정에서 작성한 코드와 설정 파일, 관련 기술 문서를 정리하는 저장소입니다.

실제 업무에서 사용한 기술과 구축·운영 경험을 기록하며, 개인 프로젝트와 기술 학습, 기존 구성의 개선 및 검증 내용도 함께 정리합니다.

## Projects

회사별 인프라 구축 및 운영 과정에서 사용한 기술 문서와 소스 코드를 관리합니다.

| 구분 | 내용 |
|---|---|
| [Herit](./projects/herit/) | AWS, Kubernetes, EKS, CI/CD, 모니터링, 운영 자동화 및 데이터 파이프라인 |
| [JH Solution](./projects/jh-solution/) | 서버 인프라, 컨테이너 환경, CI/CD, 모니터링 및 서비스 운영 |

## Tech Notes

Linux, AWS, Kubernetes, Terraform 등 업무 및 학습 과정에서 정리한 기술 내용을 기록합니다.

- [Tech Notes](./tech-notes/)

## Private Labs

개인 환경에서 진행한 기술 실습, 인프라 구축 및 검증 내용을 기록합니다.

- [Private Labs](./private-labs/)

## Directory Structure

```text
code-archive/
├── README.md
├── projects/
│   ├── herit/
│   │   ├── docs/
│   │   └── src/
│   └── jh-solution/
│       ├── docs/
│       └── src/
├── tech-notes/
└── private-labs/
```

| 디렉터리 | 내용 |
|---|---|
| `projects/` | 회사별 인프라 구축 및 운영 기록 |
| `docs/` | 아키텍처, 구성 및 구현 방식, 운영 및 트러블슈팅 |
| `src/` | 코드 및 설정 파일 |
| `tech-notes/` | 기술 개념 및 사용 방법 |
| `private-labs/` | 개인 프로젝트, 기술 실습 및 검증 |