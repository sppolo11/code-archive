# AWS CLI v2 설치 및 인증

## 1. AWS CLI 설치

### Linux

- Install script

```shell
curl -fsSL https://awscli.amazonaws.com/v2/install.sh | bash
```

- Command line installer (x86_64, Ubuntu/Debian)

```shell
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
sudo apt install unzip
unzip awscliv2.zip
sudo ./aws/install
```

### macOS

```shell
curl "https://awscli.amazonaws.com/AWSCLIV2.pkg" -o "AWSCLIV2.pkg"
sudo installer -pkg AWSCLIV2.pkg -target /
```

### Windows

MSI 설치 파일을 다운로드하여 설치한다.

- https://awscli.amazonaws.com/AWSCLIV2.msi

### 설치 확인

```shell
aws --version
```

## 2. AWS CLI 인증

| 인증 방식 | 명령어 | 설명 |
| --- | --- | --- |
| Console 로그인 | `aws login` | 브라우저 로그인 및 임시 자격 증명 사용 |
| Access Key | `aws configure` | Access Key 및 Secret Access Key 설정 |
| IAM Identity Center | `aws configure sso` | 조직의 SSO를 통한 임시 자격 증명 사용 |

### 2.1. AWS Console 로그인 (aws login)

AWS Console 로그인 정보를 이용하여 AWS CLI에 인증하는 방식이다. Access Key를 직접 발급할 필요가 없으며 AWS CLI v2.32.0 이상에서 지원한다.

```shell
# 기본 Profile 로그인
aws login

# Profile 및 리전 지정
aws login --profile devops-lab --region ap-northeast-2
```

웹 브라우저에서 AWS 로그인을 완료한 후 인증 정보를 확인한다.

```shell
aws sts get-caller-identity --profile devops-lab
```

브라우저가 없는 원격 서버에서는 `--remote` 옵션을 사용한다. 터미널에 출력되는 URL을 로컬 브라우저에서 열고 인증 절차를 진행한다.

```shell
aws login --remote --profile devops-lab --region ap-northeast-2
```

세션 만료 시 다시 로그인한다.

```shell
# 재인증
aws login --profile devops-lab

# 로그아웃
aws logout --profile devops-lab
```

### 2.2. Access Key 인증 (aws configure)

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
| Access Key ID | AWS 자격 증명 ID |
| Secret Access Key | AWS 자격 증명 비밀 키 |
| Default region name | 기본 리전 (서울: ap-northeast-2) |
| Default output format | 출력 형식 (json, yaml, table, text 등) |

별도의 Profile로 설정할 수도 있다.

```shell
aws configure --profile dev
```

### 2.3. IAM Identity Center (SSO) 인증

IAM Identity Center가 구성된 환경에서 사용하는 인증 방식이다.

```shell
# SSO Profile 설정 (Profile 이름은 dev-sso로 지정)
aws configure sso --profile dev-sso

# 로그인
aws sso login --profile dev-sso

# 인증 확인
aws sts get-caller-identity --profile dev-sso

# 로그아웃 (캐시된 SSO 세션 전체 제거)
aws sso logout
```

## 3. AWS CLI 설정 파일

| OS | credentials | config |
| --- | --- | --- |
| Linux / macOS | `~/.aws/credentials` | `~/.aws/config` |
| Windows | `%USERPROFILE%\.aws\credentials` | `%USERPROFILE%\.aws\config` |

`aws configure`로 Access Key를 설정한 경우의 파일 구성 예시이다.

**credentials**

```ini
[default]
aws_access_key_id = <ACCESS_KEY_ID>
aws_secret_access_key = <SECRET_ACCESS_KEY>

[dev]
aws_access_key_id = <DEV_ACCESS_KEY_ID>
aws_secret_access_key = <DEV_SECRET_ACCESS_KEY>
```

**config**

```ini
[default]
region = ap-northeast-2
output = json

[profile dev]
region = ap-northeast-2
output = json
```

`aws login`과 SSO는 위 Access Key 설정 방식과 달리 임시 자격 증명을 별도로 캐시한다.

## 4. Profile 관리 및 사용

```shell
# Profile 목록 조회
aws configure list-profiles

# 현재 설정 확인
aws configure list

# 특정 Profile 설정 확인
aws configure list --profile devops-lab

# 특정 Profile의 기본 리전 설정
aws configure set region ap-northeast-2 --profile devops-lab

# Profile을 지정하여 명령어 실행
aws s3 ls --profile devops-lab
```

환경 변수로 Profile을 지정하면 명령어마다 `--profile`을 입력하지 않아도 된다.

### Linux / macOS

```shell
export AWS_PROFILE=devops-lab
echo "$AWS_PROFILE"
aws sts get-caller-identity
unset AWS_PROFILE
```

### Windows PowerShell

```powershell
$env:AWS_PROFILE = "devops-lab"
$env:AWS_PROFILE
aws sts get-caller-identity
Remove-Item Env:AWS_PROFILE
```

## 5. 인증 정보 확인

```shell
aws sts get-caller-identity
aws sts get-caller-identity --profile devops-lab
```

출력 예시 (IAM 사용자 인증 기준):

```json
{
    "UserId": "<USER_ID>",
    "Account": "<ACCOUNT_ID>",
    "Arn": "arn:aws:iam::<ACCOUNT_ID>:user/<IAM_USER>"
}
```

인증 방식에 따라 ARN은 IAM Role의 세션 ARN 등으로 표시될 수 있다. 리소스 생성 및 삭제 전 현재 AWS 계정과 리전을 확인한다.

## 6. AWS CLI 기본 사용법

```shell
aws <service> <command> [options]
```

```shell
# S3 버킷 목록
aws s3 ls

# EC2 인스턴스 조회
aws ec2 describe-instances

# VPC 조회
aws ec2 describe-vpcs

# RDS 인스턴스 조회
aws rds describe-db-instances

# EKS 클러스터 목록
aws eks list-clusters

# ECR Repository 목록
aws ecr describe-repositories
```

### 공통 옵션

| 옵션 | 설명 |
| --- | --- |
| `--profile` | 사용할 Profile 지정 |
| `--region` | AWS 리전 지정 |
| `--output` | 출력 형식 지정 |
| `--query` | JMESPath를 이용한 결과 필터링 |
| `--no-cli-pager` | 출력 Pager 비활성화 |
| `--debug` | 디버그 로그 출력 |

```shell
# EC2 인스턴스 ID 및 상태 조회
aws ec2 describe-instances \
  --profile devops-lab \
  --region ap-northeast-2 \
  --query 'Reservations[].Instances[].[InstanceId,State.Name]' \
  --output table
```

## 7. 보안 주의사항

- 가능하면 `aws login`, SSO, IAM Role 등 임시 자격 증명을 사용한다.
- Root 사용자의 Access Key는 발급하지 않는다.
- Access Key, Secret Access Key 및 인증 캐시를 Git에 업로드하지 않는다.
- IAM 권한은 필요한 범위로 제한한다.
- 리소스 변경 전 AWS 계정과 리전을 확인한다.

## 참고 문서

- [AWS CLI 설치 및 업데이트](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
- [aws login](https://docs.aws.amazon.com/cli/latest/reference/login.html)
- [aws configure](https://docs.aws.amazon.com/cli/latest/reference/configure/index.html)
- [IAM Identity Center 인증](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-sso.html)
