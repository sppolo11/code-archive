# Timezone 변경

### ubuntu & Rocky linix & AL2023

- 현재 timezone 확인
```shell
timedatectl
```

- timezone 목록 확인
```shell
timedatectl list-timezones
```

- timezone 변경
```shell
sudo timedatectl set-timezone Asia/Seoul
```

- 변경 확인
```shell
timedatectl
date
```

