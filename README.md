# code-archive

## Git Commit Type 정리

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
