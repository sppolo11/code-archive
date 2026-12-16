# AWS S3 CLI

AWS CLI를 이용한 S3 버킷 및 객체 관리 명령어 정리.

## 1. 버킷 및 객체 조회

```bash
# 전체 버킷 목록 조회
aws s3 ls

# 특정 버킷 조회
aws s3 ls s3://my-bucket/

# 특정 경로 하위의 모든 객체 조회
aws s3 ls s3://my-bucket/logs/ --recursive

# 전체 객체 수 및 용량 확인
aws s3 ls s3://my-bucket/ --recursive --human-readable --summarize
```

## 2. 파일 업로드 및 다운로드

```bash
# 파일 업로드
aws s3 cp ./backup.tar.gz s3://my-bucket/backup/

# 파일 다운로드
aws s3 cp s3://my-bucket/backup/backup.tar.gz ./

# 디렉토리 전체 업로드
aws s3 cp ./logs/ s3://my-bucket/logs/ --recursive

# 디렉토리 전체 다운로드
aws s3 cp s3://my-bucket/logs/ ./logs/ --recursive

# S3 버킷 간 파일 복사
aws s3 cp s3://source-bucket/ s3://target-bucket/ --recursive
```

## 3. 파일 동기화 (sync)

`cp`와 달리 `sync`는 대상에 없거나 변경된 파일을 비교하여 복사한다.
주기적인 로그 및 데이터 백업에 활용할 수 있다.

```bash
# Local → S3
aws s3 sync ./logs/ s3://my-bucket/logs/

# S3 → Local
aws s3 sync s3://my-bucket/logs/ ./logs/

# S3 → S3
aws s3 sync s3://source-bucket/ s3://target-bucket/

# 실제 실행 없이 변경 대상 확인
aws s3 sync ./logs/ s3://my-bucket/logs/ --dryrun

# 원본에 없는 파일을 대상에서도 삭제
aws s3 sync ./logs/ s3://my-bucket/logs/ --delete
```

> `--delete` 옵션 사용 시 대상 경로의 기존 파일이 삭제될 수 있으므로
> `--dryrun`으로 먼저 확인한다.

## 4. 특정 파일만 업로드 및 다운로드

`--exclude`와 `--include` 옵션을 이용하여 대상 파일을 지정할 수 있다.

```bash
# gzip 파일만 업로드
aws s3 cp ./backup/ s3://my-bucket/backup/ \
  --recursive \
  --exclude "*" \
  --include "*.gz"

# 로그 파일만 다운로드
aws s3 cp s3://my-bucket/logs/ ./logs/ \
  --recursive \
  --exclude "*" \
  --include "*.log"
```

## 5. 파일 삭제

```bash
# 특정 파일 삭제
aws s3 rm s3://my-bucket/backup/backup.tar.gz

# 특정 경로 하위의 모든 객체 삭제 대상 확인
aws s3 rm s3://my-bucket/backup/ --recursive --dryrun

# 특정 경로 하위의 모든 객체 삭제
aws s3 rm s3://my-bucket/backup/ --recursive
```

> Versioning이 활성화된 버킷에서는 일반적인 삭제 명령으로
> 이전 버전까지 영구 삭제되지는 않는다.

## 6. 버킷 생성 및 삭제

```bash
# 버킷 생성 (서울 리전)
aws s3 mb s3://my-bucket --region ap-northeast-2

# 빈 버킷 삭제
aws s3 rb s3://my-bucket
```

## 7. 버킷 설정 확인

```bash
# 버킷 리전 확인
aws s3api get-bucket-location --bucket my-bucket

# Versioning 설정 확인
aws s3api get-bucket-versioning --bucket my-bucket

# Lifecycle 설정 확인
aws s3api get-bucket-lifecycle-configuration --bucket my-bucket

# Public Access Block 설정 확인
aws s3api get-public-access-block --bucket my-bucket

# 암호화 설정 확인
aws s3api get-bucket-encryption --bucket my-bucket
```

## 8. 주요 옵션

| 옵션 | 설명 |
| --- | --- |
| `--recursive` | 하위 경로의 모든 객체를 대상으로 실행 |
| `--dryrun` | 실제 실행 없이 작업 대상 확인 |
| `--exclude` | 지정한 패턴의 파일 제외 |
| `--include` | 지정한 패턴의 파일 포함 |
| `--delete` | sync 실행 시 원본에 없는 대상 파일 삭제 |
| `--human-readable` | 용량을 읽기 쉬운 단위로 표시 |
| `--summarize` | 전체 객체 수 및 용량 표시 |
| `--profile` | 사용할 AWS CLI Profile 지정 |
| `--region` | AWS 리전 지정 |