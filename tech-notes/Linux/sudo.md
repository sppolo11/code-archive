# sudo 권한 부여

### 그룹 기반 부여
```shell
# ubuntu
sudo usermod -aG sudo user_id

# Rocky / CentOS
sudo usermod -aG wheel user_id
```

### 개별 권한 설정
```shell
# visudo명령어로 수정
sudo visudo -f /etc/sudoers.d/user_id
user_id  ALL=(ALL) ALL

# 파일 권한
sudo chmod 440 /etc/sudoers.d/user_id

# 설정 문법 검사
sudo visudo -c

# user_id의 sudo 권한 확인
sudo -l -U user_id
```



### sudo 응답 지연시 (Ubuntu)

hostname 이름 해석 문제로 인해 sudo가 지연될 수 있음.

```shell
# hostname 확인하기
hostname

# hostname 이름 해석 확인
getent hosts "$(hostname)"

# host 설정 확인
cat /etc/hosts

# ubuntu인 경우 아래와 같이 일치시켜줌
127.0.0.1   localhost
127.0.1.1   my-server
```