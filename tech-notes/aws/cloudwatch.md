# AWS CloudWatch Agent

## 1. IAM Role

EC2에 연결된 IAM Role에 다음 AWS 관리형 정책을 추가한다.

- `CloudWatchAgentServerPolicy`
- `AmazonSSMManagedInstanceCore` (SSM 사용 시)

IAM Role을 사용하면 AWS Access Key 및 Secret Key를 별도로 설정할 필요가 없다.

## 2. CloudWatch Agent 설치

### Amazon Linux 2023

```bash
sudo dnf install -y amazon-cloudwatch-agent
```

### Amazon Linux 2

```bash
sudo yum install -y amazon-cloudwatch-agent
```

### Ubuntu (x86_64)

```bash
wget https://amazoncloudwatch-agent.s3.amazonaws.com/ubuntu/amd64/latest/amazon-cloudwatch-agent.deb

sudo dpkg -i amazon-cloudwatch-agent.deb
```

### Rocky Linux (x86_64)

```bash
wget https://amazoncloudwatch-agent.s3.amazonaws.com/redhat/amd64/latest/amazon-cloudwatch-agent.rpm

sudo rpm -Uvh amazon-cloudwatch-agent.rpm
```

Rocky Linux는 OS 버전에 따른 공식 지원 여부를 확인한다.

## 3. CloudWatch Agent 설정

### 설정 마법사 사용

```bash
sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-config-wizard
```

설정 파일 생성 경로

```text
/opt/aws/amazon-cloudwatch-agent/bin/config.json
```

### JSON 설정 파일 직접 작성

```bash
sudo vi /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json
```

Memory 및 Disk 사용률 수집 설정

```json
{
  "agent": {
    "metrics_collection_interval": 60,
    "run_as_user": "root"
  },
  "metrics": {
    "namespace": "CWAgent",
    "append_dimensions": {
      "InstanceId": "${aws:InstanceId}"
    },
    "metrics_collected": {
      "mem": {
        "measurement": [
          "mem_used_percent"
        ]
      },
      "disk": {
        "measurement": [
          "used_percent"
        ],
        "resources": [
          "/"
        ]
      }
    }
  }
}
```

| 설정 | 설명 |
| --- | --- |
| metrics_collection_interval | 메트릭 수집 주기 (초) |
| run_as_user | Agent 실행 사용자 |
| namespace | CloudWatch 메트릭 Namespace |
| append_dimensions | 메트릭에 EC2 Instance ID 추가 |
| mem_used_percent | 메모리 사용률 |
| disk.used_percent | 파일시스템 사용률 |
| resources | 수집 대상 마운트 경로 |

모든 마운트 경로의 Disk 사용률을 수집하려면 `resources`를 다음과 같이 설정한다.

```json
"resources": ["*"]
```

## 4. CloudWatch Agent 실행

### 설정 파일 적용 및 실행

```bash
sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config \
  -m ec2 \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json \
  -s
```

| 옵션 | 설명 |
| --- | --- |
| -a fetch-config | 설정 파일 가져오기 및 적용 |
| -m ec2 | EC2 환경 |
| -c file: | 로컬 설정 파일 지정 |
| -s | Agent 시작 |

설정 파일 변경 시 동일한 명령어로 다시 적용한다.

### 서비스 상태 확인

```bash
sudo systemctl status amazon-cloudwatch-agent
```

### Agent 상태 확인

```bash
sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a status
```

### 서비스 중지 및 재시작

```bash
sudo systemctl stop amazon-cloudwatch-agent
sudo systemctl restart amazon-cloudwatch-agent
```

### 로그 확인

```bash
sudo tail -f /opt/aws/amazon-cloudwatch-agent/logs/amazon-cloudwatch-agent.log
```

### CloudWatch 메트릭 확인

```text
AWS Console
  → CloudWatch
  → Metrics
  → All metrics
  → CWAgent
```

## 5. SSM을 이용한 CloudWatch Agent 설치

여러 EC2에 CloudWatch Agent를 설치하거나 동일한 설정을 적용할 경우 Systems Manager를 이용한다.

### 사전 준비

- EC2 IAM Role에 `CloudWatchAgentServerPolicy` 추가
- EC2 IAM Role에 `AmazonSSMManagedInstanceCore` 추가
- SSM Agent 설치 및 실행
- Systems Manager Managed Node 등록 확인
- Parameter Store 설정 조회 권한 확인

### Agent 설치

```text
Systems Manager
  → Run Command
  → AWS-ConfigureAWSPackage
```

| Parameter | Value |
| --- | --- |
| Action | Install |
| Name | AmazonCloudWatchAgent |
| Version | latest |

대상 EC2를 선택한 후 Run Command를 실행한다.

### Parameter Store 설정 등록

```text
Systems Manager
  → Parameter Store
  → Create parameter
```

| Parameter | Value |
| --- | --- |
| Name | AmazonCloudWatch-linux |
| Tier | Standard |
| Type | String |
| Data type | text |
| Value | CloudWatch Agent JSON 설정 |

`CloudWatchAgentServerPolicy`에는 `AmazonCloudWatch-`로 시작하는 Parameter를 조회할 수 있는 권한이 포함되어 있다.

다른 이름을 사용하는 경우 별도의 `ssm:GetParameter` 권한이 필요할 수 있다.

### Agent 설정 적용 및 실행

```text
Systems Manager
  → Run Command
  → AmazonCloudWatch-ManageAgent
```

| Parameter | Value |
| --- | --- |
| Action | configure |
| Mode | ec2 |
| Optional Configuration Source | ssm |
| Optional Configuration Location | AmazonCloudWatch-linux |
| Optional Restart | yes |

대상 EC2를 선택한 후 Run Command를 실행한다.

### CLI에서 Parameter Store 설정 적용

```bash
sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config \
  -m ec2 \
  -c ssm:AmazonCloudWatch-linux \
  -s
```

Parameter Store에 설정 파일을 저장하면 여러 EC2에 동일한 설정을 적용하고 관리할 수 있다.

Parameter Store의 설정을 변경한 경우 Agent에 변경된 설정을 다시 적용해야 한다.

## 6. EC2 기본 메트릭과 CloudWatch Agent 비교

| 메트릭 | EC2 기본 제공 | CloudWatch Agent |
| --- | :---: | :---: |
| CPU 사용률 | O | O |
| Network In/Out | O | O |
| EC2 Status Check | O | X |
| Memory 사용률 | X | O |
| 파일시스템 사용률 | X | O |
| Swap 사용률 | X | O |
| Process 모니터링 | X | O |
| OS / Application 로그 수집 | X | O |

## 7. 참고 사항

- CloudWatch Agent의 기본 Namespace는 `CWAgent`이다.
- Private Subnet의 EC2는 NAT Gateway 또는 필요한 VPC Endpoint를 통해 AWS API에 접근할 수 있어야 한다.
- Custom Metrics 및 CloudWatch Logs는 추가 비용이 발생할 수 있다.
- 60초 미만의 수집 주기는 High-resolution Metrics로 수집된다.
- 불필요한 메트릭 및 Dimension 수집은 비용 증가의 원인이 될 수 있다.
- Parameter Store의 설정을 변경하더라도 실행 중인 Agent에 자동으로 반영되지는 않는다.

## 8. 참고 문서

- [CloudWatch Agent 설치](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/install-CloudWatch-Agent.html)
- [CloudWatch Agent 설정 파일](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/CloudWatch-Agent-Configuration-File-Details.html)
- [CloudWatchAgentServerPolicy](https://docs.aws.amazon.com/aws-managed-policy/latest/reference/CloudWatchAgentServerPolicy.html)