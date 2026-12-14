# ssh port 변경

### ubuntu 24.04

- Port 값 수정 혹은 추가 , include 설정 확인
```shell
vi /etc/ssh/sshd_config 
Port 10022
```

- 정상 변경 확인
```shell
sudo sshd -t
```

- UFW 활성화 여부 확인
```shell
sudo ufw status
```

- UFW 활성화 상태인 경우 포트 허용
```shell
sudo ufw allow 10022/tcp
```

- 변경 내용 적용하기
```shell
sudo systemctl daemon-reload
sudo systemctl restart ssh.socket
```

- 변경 적용 확인
```shell
sudo ss -lntp | grep ':10022'
```

---

###  Rocky / CentOS

- Port 값 수정 또는 추가, Include 설정 확인
```shell
sudo vi /etc/ssh/sshd_config
Port 10022
```


- SSH 설정 문법 검사
```shell
sudo sshd -t
```

- SELinux 상태 확인
```
getenforce
```

- SELinux가 Enforcing 또는 Permissive인 경우
```shell
sudo semanage port -l | grep ssh_port_t
```

- SSH 서비스의 TCP 10022 포트 사용 허용
```shell
sudo semanage port -a -t ssh_port_t -p tcp 10022
```

- Firewalld 상태 및 활성 Zone 확인
```shell
sudo firewall-cmd --state
sudo firewall-cmd --get-active-zones
```

- Firewalld 활성화 상태인 경우 (public Zone 기준)
```shell
sudo firewall-cmd --zone=public --add-port=10022/tcp
sudo firewall-cmd --zone=public --add-port=10022/tcp --permanent
```

- SSH 설정 반영
```shell
sudo systemctl reload sshd
```

- 변경 적용 확인
```shell
sudo ss -lntp | grep ':10022'
```

- semanage 명령어가 없는 경우 Rocky Linux에서는 `sudo dnf install -y policycoreutils-python-utils`로 설치.
