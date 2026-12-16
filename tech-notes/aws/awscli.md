# AWS CLI v2 설치 및 인증

### Linux 설치

- Install script (Recommended)

```shell
# 현재 사용자에게만 설치
curl -fsSL https://awscli.amazonaws.com/v2/install.sh | bash

# 모든 사용자에게 설치
curl -fsSL https://awscli.amazonaws.com/v2/install.sh | sudo bash -s -- --system
```

- Command line installer (Linux x86_64)

```shell
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
sudo apt install unzip
unzip awscliv2.zip
sudo ./aws/install
```

- 설치 확인

```shell
aws --version
```


### Windows 

- MSI installer - All users
```text
https://awscli.amazonaws.com/AWSCLIV2.msi 에서 다운로드 후 설치
```

---


### AWS CLI 인증 설정

AWS CLI를 사용하기 위해 AWS 자격 증명 및 기본 리전을 설정한다.

```shell
aws configure
```

```text
AWS Access Key ID [None]: <ACCESS_KEY_ID>
AWS Secret Access Key [None]: <SECRET_ACCESS_KEY>
Default region name [None]: ap-northeast-2
Default output format [None]: json
```

| 항목 | 설명 |
| --- | --- |
| AWS Access Key ID | IAM 사용자의 Access Key ID |
| AWS Secret Access Key | IAM 사용자의 Secret Access Key |
| Default region name | 기본 리전 (서울: ap-northeast-2) |
| Default output format | 명령어 실행 결과의 출력 형식 (json, yaml, table, text 등) |

### 설정 파일 확인

`aws configure` 실행 시 자격 증명 및 설정 정보가 로컬에 저장된다.

- Linux / macOS

```shell
~/.aws/credentials
~/.aws/config
```

- Windows

```text
%USERPROFILE%\.aws\credentials
%USERPROFILE%\.aws\config
```

#### credentials

AWS 인증에 사용하는 자격 증명 정보가 저장된다.

```ini
[default]
aws_access_key_id = <ACCESS_KEY_ID>
aws_secret_access_key = <SECRET_ACCESS_KEY>
```

#### config

기본 리전 및 출력 형식 등의 설정 정보가 저장된다.

```ini
[default]
region = ap-northeast-2
output = json
```

### AWS Profile 설정

여러 AWS 계정 또는 개발·운영 환경을 구분하여 사용할 경우 Profile을 생성하여 관리할 수 있다.

```shell
# Profile 생성 및 설정
aws configure --profile dev
aws configure --profile prod

# 등록된 Profile 목록 확인
aws configure list-profiles

# 기본 Profile 설정 확인
aws configure list

# 특정 Profile 설정 확인
aws configure list --profile dev
```

Profile을 추가하면 각 설정 파일에 해당 Profile의 정보가 저장된다.

#### credentials

```ini
[default]
aws_access_key_id = <ACCESS_KEY_ID>
aws_secret_access_key = <SECRET_ACCESS_KEY>

[dev]
aws_access_key_id = <DEV_ACCESS_KEY_ID>
aws_secret_access_key = <DEV_SECRET_ACCESS_KEY>
```

#### config

```ini
[default]
region = ap-northeast-2
output = json

[profile dev]
region = ap-northeast-2
output = json
```

### Profile 사용 방법

```shell
# 기본 Profile 사용
aws s3 ls

# 특정 Profile 사용
aws s3 ls --profile dev

# 환경 변수로 사용할 Profile 지정 (Linux / macOS)
export AWS_PROFILE=dev

# 현재 지정된 Profile 확인
echo $AWS_PROFILE

# Profile 환경 변수 해제
unset AWS_PROFILE
```

### AWS 인증 정보 확인

AWS STS를 이용하여 현재 인증된 AWS 계정 및 IAM 사용자 또는 역할을 확인한다.

```shell
# 현재 인증 정보 확인
aws sts get-caller-identity

# 특정 Profile 인증 정보 확인
aws sts get-caller-identity --profile dev
```

실행 결과

```json
{
    "UserId": "<USER_ID>",
    "Account": "<ACCOUNT_ID>",
    "Arn": "arn:aws:iam::<ACCOUNT_ID>:user/<IAM_USER>"
}
```

여러 AWS 계정을 사용하는 경우 리소스를 생성하거나 삭제하기 전에
현재 인증된 계정을 확인한다.

### AWS CLI 기본 사용 방법

```shell
aws <service> <command> [options]
```

```shell
# S3 버킷 목록 조회
aws s3 ls

# EC2 인스턴스 조회
aws ec2 describe-instances

# VPC 목록 조회
aws ec2 describe-vpcs

# RDS 인스턴스 조회
aws rds describe-db-instances

# EKS 클러스터 목록 조회
aws eks list-clusters

# ECR Repository 목록 조회
aws ecr describe-repositories
```

### 주요 공통 옵션

| 옵션 | 설명 |
| --- | --- |
| --profile | 사용할 AWS Profile 지정 |
| --region | AWS 리전 지정 |
| --output | 출력 형식 지정 |
| --query | 조회 결과에서 필요한 데이터만 추출 (JMESPath) |
| --no-cli-pager | 페이지 단위 출력 비활성화 |
| --debug | 디버그 로그 출력 |

```shell
# EC2 인스턴스 ID 및 상태 조회
aws ec2 describe-instances \
  --query 'Reservations[].Instances[].[InstanceId,State.Name]' \
  --output table

# 특정 리전 및 Profile 지정
aws ec2 describe-instances \
  --region ap-northeast-2 \
  --profile dev
```

### IAM Identity Center (SSO) 인증

IAM Identity Center를 사용하는 환경에서는 장기 Access Key 대신
SSO를 이용하여 AWS CLI에 인증할 수 있다.

```shell
# SSO Profile 설정
aws configure sso

# SSO 로그인
aws sso login --profile dev-sso

# 인증 정보 확인
aws sts get-caller-identity --profile dev-sso

# AWS CLI 사용
aws s3 ls --profile dev-sso

# SSO 로그아웃
aws sso logout
```

### 보안 주의사항

- Access Key 및 Secret Access Key를 Git 저장소에 업로드하지 않는다.
- Root 계정의 Access Key는 사용하지 않는다.
- IAM 권한은 필요한 권한만 부여한다.
- 가능하면 IAM Role 또는 SSO 기반의 임시 자격 증명을 사용한다.
- 리소스 생성 및 삭제 전 AWS 계정과 리전을 확인한다.