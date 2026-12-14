# swap disk 설정

- 현재 swap 사용중인지 아닌지 확인
```shell
free -h
df -h
swapon --show
```

- swapfile 생성할 디렉토리 생성
```shell
sudo mkdir -p /svc/swap
```

- swapfile 생성 (bs=1M 단위로 4096개, 즉 4GB)
```shell
sudo dd if=/dev/zero of=/svc/swap/swapfile bs=1M count=4096 
```

- 파일 권한 변경 
```shell
sudo chmod 600 /svc/swap/swapfile
```

- swapspace 만들기
```shell
sudo mkswap /svc/swap/swapfile
```

- swap 메모리 활성화
```shell
sudo swapon /svc/swap/swapfile
```

- 재부팅후에도 자동 활성화 되도록
```shell
vi /etc/fstab
/svc/swap/swapfile  none  swap  defaults 0 0
```

- /etc/fstab에 등록된 swap 활성화
```
sudo swapon -a
```

- swap 활성화 확인
```
swapon --show
free -h
```
