# SSH config 설정

- .ssh/config 파일 수정
```text
Host bastion
    HostName 192.0.2.10
    User admin
    Port 10022
    IdentityFile ~/.ssh/id_ed25519

Host app
    HostName 192.0.2.20
    User deploy
    Port 10022
    IdentityFile ~/.ssh/id_ed25519
    ProxyJump bastion
```

- ~/.ssh 디렉토리 권한 수정
```shell
chmod 700 ~/.ssh
```

- ~/.ssh/config 파일 권한 수정
```shell
chmod 600 ~/.ssh/config
```

- config를 통한 ssh 접속 테스트
```shell
ssh app
```
