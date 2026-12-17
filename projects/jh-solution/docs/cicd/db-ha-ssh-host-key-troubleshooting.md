# DB 이중화 환경에서 Failover 발생 시 CI/CD SSH 접속 오류 해결

## 1. 작업 개요

DB 이중화 환경에서 GitLab CI/CD를 통한 Ansible 배포 중 SSH 접속 오류가 발생했다.

DB 서버의 Active 노드가 변경되면서 GitLab Runner에 등록된 SSH Host Key와 실제 접속 대상 서버의 Host Key가 일치하지 않는 문제였다.

기존 SSH 보안 검증을 유지하면서 양쪽 DB 서버의 Host Key를 등록하는 방식으로 조치했다.

## 2. 운영 환경

| 구성 요소 | 설명 |
|---|---|
| GitLab Runner | CI/CD 파이프라인 실행 |
| Ansible | DB 배포 및 운영 작업 자동화 |
| DB01 | 이중화 구성 노드 A |
| DB02 | 이중화 구성 노드 B |
| BSR | DB 서버 간 블록 스토리지 복제 |
| VIP | Active DB 서버 접속 주소 |
| SSH Port | 10022 |
| SSH User | appuser |

## 3. 장애 현상

CI/CD 파이프라인 실행 중 Ansible Task에서 SSH 접속 시도 중 오류가 발생했다.

```json
fatal: [vip-db]: UNREACHABLE! => {"changed": false, "msg": "Failed to connect to the host via ssh: @@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@\r\n@    WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED!     @\r\n@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@\r\nIT IS POSSIBLE THAT SOMEONE IS DOING SOMETHING NASTY!\r\nSomeone could be eavesdropping on you right now (man-in-the-middle attack)!\r\nIt is also possible that a host key has just been changed.\r\nThe fingerprint for the ECDSA key sent by the remote host is\nSHA256:eQy5ctwltHf2nC/4xzTF0YIin5AT5lhYT2DZyuv2ENk.\r\nPlease contact your system administrator.\r\nAdd correct host key in /home/gitlab-runner/.ssh/known_hosts to get rid of this message.\r\nOffending ECDSA key in /home/gitlab-runner/.ssh/known_hosts:9\r\nECDSA host key for [[MASKED]]:10022 has changed and you have requested strict checking.\r\nHost key verification failed.", "unreachable": true}
```

Ansible Task 자체의 실행 오류가 아니라, 대상 서버에 SSH 연결 시도하는 과정에서 Host Key 검증에 실패한 상황이었다.

## 4. 장애 원인 분석

### Failover 이전

```text
GitLab Runner
      |
      | SSH (VIP:10022)
      |
     VIP
      |
      v
    DB01 (Active)
    DB02 (Standby)
```

GitLab Runner의 `known_hosts`에는 VIP를 통해 접속했던 DB01의 SSH Host Key가 등록되어 있었다.

### Failover 이후

```text
GitLab Runner
      |
      | SSH (VIP:10022)
      |
     VIP
      |
      v
    DB02 (Active)
    DB01 (Standby)
```

VIP를 통한 접속 대상이 DB02로 변경되면서 기존에 등록된 DB01의 Host Key와 DB02의 Host Key가 일치하지 않게 되었다.

```text
접속 주소       : 동일
기존 Host Key   : DB01
현재 Host Key   : DB02
검증 결과       : 불일치
```

DB 이중화 환경에서 접속 대상 서버가 변경될 수 있다는 점이 기존 CI/CD에 반영되어 있지 않았다.

## 5. 장애 조치

### 5.1 DB02 SSH Host Key 확인

DB02 서버에서 ECDSA 공개 Host Key를 확인했다.

```bash
cat /etc/ssh/ssh_host_ecdsa_key.pub
```

Fingerprint 확인:

```bash
ssh-keygen -lf /etc/ssh/ssh_host_ecdsa_key.pub
```

CI/CD 오류 로그에 출력된 Fingerprint와 DB02 서버에서 직접 확인한 Fingerprint가 일치하는 것을 확인했다.

### 5.2 GitLab Runner의 known_hosts 확인

GitLab Runner 서버에서 기존 SSH Host Key 등록 정보를 확인했다.

```bash
sudo -u gitlab-runner cat -n \
  /home/gitlab-runner/.ssh/known_hosts
```

VIP에 대해 DB01의 Host Key만 등록되어 있는 상태였다.

```text
[VIP_IP]:10022 ecdsa-sha2-nistp256 <DB01_PUBLIC_KEY>
```

### 5.3 기존 known_hosts 백업

```bash
sudo -u gitlab-runner cp -p \
  /home/gitlab-runner/.ssh/known_hosts \
  /home/gitlab-runner/.ssh/known_hosts.bak
```

### 5.4 DB02 Host Key 추가

기존 DB01의 Host Key를 삭제하지 않고, 검증된 DB02의 공개 Host Key를 추가했다.

```bash
echo '[VIP_IP]:10022 ecdsa-sha2-nistp256 <DB02_PUBLIC_KEY>' | sudo -u gitlab-runner tee -a /home/gitlab-runner/.ssh/known_hosts
```
(`DB02_PUBLIC_KEY`는 5.1 단계에서 조회 한 값에 뒤 서버 정보 제외한 값)


변경 후 구성:

```text
[VIP_IP]:10022 ecdsa-sha2-nistp256 <DB01_PUBLIC_KEY>
[VIP_IP]:10022 ecdsa-sha2-nistp256 <DB02_PUBLIC_KEY>
```

OpenSSH의 `known_hosts`는 동일한 접속 주소에 대해 복수의 Host Key를 등록할 수 있다.

이를 이용하여 어느 DB 노드로 접속하더라도 사전에 검증된 Host Key라면 SSH 연결을 허용하도록 구성했다.

### 5.5 등록 결과 확인

```bash
sudo -u gitlab-runner ssh-keygen \
  -F '[VIP_IP]:10022' \
  -f /home/gitlab-runner/.ssh/known_hosts
```

### 5.6 SSH 접속 검증

```bash
sudo -u gitlab-runner ssh \
  -o StrictHostKeyChecking=yes \
  -o BatchMode=yes \
  -p 10022 appuser@VIP_IP hostname
```

수동 SSH 접속 테스트에서는 Host Key 검증을 통과했으나 사용자 인증 오류가 발생했다.

```text
Permission denied (publickey,gssapi-keyex,gssapi-with-mic).
```

기존 CI/CD에서 `appuser` 전용 SSH Private Key를 별도로 사용하고 있었기 때문에 수동 테스트와 실제 CI/CD의 인증 환경이 달랐다.

별도의 사용자 인증 설정 변경 없이 기존 CI/CD 파이프라인을 재실행했다.

## 6. 조치 결과

CI/CD 파이프라인 재실행 결과 정상적으로 완료되었다.

| 검증 항목 | 결과 |
|---|---|
| DB02 Host Key Fingerprint 검증 | 성공 |
| 기존 DB01 Host Key 유지 | 완료 |
| DB02 Host Key 추가 | 완료 |
| SSH Host Key 검증 | 성공 |
| CI/CD 사용자 인증 | 성공 |
| Ansible 배포 | 성공 |
| DB 설정 변경 | 없음 |
| BSR 설정 변경 | 없음 |
| 서비스 재시작 | 없음 |

## 7. 변경 전후 비교

| 구분 | 변경 전 | 변경 후 |
|---|---|---|
| DB01 접속 신뢰 설정 | 등록 | 유지 |
| DB02 접속 신뢰 설정 | 미등록 | 등록 |
| Failover 대응 | Host Key 검증 실패 | 검증 가능 |
| SSH Strict Host Key Checking | 활성화 | 활성화 |
| 미등록 서버 접속 | 차단 | 차단 |

DB01로 Failback되더라도 기존 Host Key가 유지되어 있으므로 SSH Host Key 검증이 가능하도록 구성했다.

단, 실제 Failback 이후의 CI/CD 동작은 추가 검증이 필요하다.

## 8. 추가 개선 사항

장애 분석 과정에서 여러 서버의 SSH Host Key가 동일하게 등록되어 있는 것을 발견했다.

VM 이미지 복제 과정에서 SSH Host Key가 함께 복제되었을 가능성이 있으므로 추후 별도의 보안 점검이 필요하다.

- 서버별 SSH Host Key 고유성 확인
- 신규 VM 생성 시 Host Key 초기화 절차 검토
- 이중화 노드의 Host Key 사전 등록 절차 마련
- Failover 및 Failback 이후 CI/CD 검증
- GitLab Runner의 SSH 신뢰 설정 관리 자동화 검토

## 9. 작업 회고

처음에는 Ansible의 BSR 볼륨 마운트 확인 과정에서 문제가 발생한 것으로 보였으나, 로그를 확인한 결과 SSH Host Key 검증 단계에서 연결이 차단된 것이었다.

VIP를 사용하는 이중화 환경에서는 접속 주소가 동일하더라도 실제 접속 대상 서버가 변경될 수 있다는 점을 확인했다.

SSH Host Key 검증을 비활성화하는 대신 양쪽 DB 서버의 공개 Host Key를 등록하여 기존 보안 정책을 유지하면서 문제를 해결했다.

앞으로 이중화 환경의 CI/CD를 구성할 때는 서비스의 Failover뿐만 아니라 배포 도구의 SSH 인증 및 신뢰 설정도 함께 고려해야겠다.