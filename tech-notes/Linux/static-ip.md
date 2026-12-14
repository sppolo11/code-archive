# 리눅스 고정 아이피 설정하기

### Ubuntu 24.04

- 네트워크 인터페이스 확인
```shell
# 현재 IP 및 인터페이스 확인
ip -br addr

ip route
```

- /etc/netplan/*.yaml 확인
```shell
ls -l /etc/netplan/
```

```yaml
# DHCP 설정
network:
  version: 2
  ethernets:
    eno1:
      dhcp4: true
```

```yaml
# Static IP 설정
network:
  version: 2
  ethernets:
    eno1:    # 실제 네트워크 인터페이스로 설정
      dhcp4: false
      addresses:
        - 192.168.50.234/24
      routes:
        - to: default
          via: 192.168.50.1
      nameservers:
        addresses:
          - 8.8.8.8
```

- 설정 검증 및 적용
```shell
# yaml 및 netplan 설정 검증
sudo netplan generate

# 임시 적용 (기본 120초 이내 미승인 시 롤백)
sudo netplan try

# 즉시 적용 (netplan try 대신 사용)
sudo netplan apply
```

- 변경 후 확인
```shell
# IP 확인
ip -br addr

# Routing Table 확인
ip route

# DNS 설정 확인
resolvectl status

# Gateway 통신 확인
ping -c 3 192.168.50.1

# DNS 이름 해석 확인
getent hosts google.com
```

---

### Rocky Linux 

- 현재 네트워크 설정 확인
```shell
ip -br addr
ip route

# 네트워크 인터페이스 확인
nmcli device status

# Connection 목록(이름) 확인
nmcli connection show
```

- Static IP 설정
```shell
sudo nmcli connection modify "eno1" \    
  ipv4.addresses 192.168.100.202/24 \
  ipv4.gateway 192.168.100.2 \
  ipv4.dns "8.8.8.8,8.8.4.4" \
  ipv4.method manual
```

- 설정 적용 및 확인
```shell
# 변경된 설정 적용
sudo nmcli connection up "eno1"

# 설정 확인
ip -br addr
ip route
nmcli device show eno1
```

- DHCP 변경
```shell
sudo nmcli connection modify "eno1" \
  ipv4.method auto \
  ipv4.addresses "" \
  ipv4.gateway "" \
  ipv4.dns ""

sudo nmcli connection up "eno1"
```

- `eno1`은 인터페이스 이름이 아니라 **Connection 이름**임. `nmcli connection show`로 확인 필수