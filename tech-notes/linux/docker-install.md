# docer 및 docker compose 설치

### ubuntu 24.04

- 필수 페키지 및 GPG 키 설치
```shell
sudo apt update -y
sudo apt install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
```

- Docker 공식 Repository 등록
```shell
sudo tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: noble
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF

sudo apt update
```

- Docker Engine 설치
```shell
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

- Docker 서비스 활성화
```shell
sudo systemctl enable --now docker

sudo systemctl status docker
```

- 설치 확인
```shell
# docker 버전 확인
docker --version

# docker compose 버전 확인
docker compose version

# containerd 서비스 상태 확인
sudo systemctl status containerd

# docker run 테스트
sudo docker run --rm hello-world
```

- 일반 사용자 Docker 실행 권한 부여
```shell
sudo usermod -aG docker $USER
```

---

### Rocky Linux

- 필수 패키지 설치
```shell
sudo dnf install -y dnf-plugin-core
```

- Docker 공식 repository 등록
```shell
# Rocky linux 8,9
sudo dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo

# Rocky linux 10
sudo dnf config-manager addrepo --from-repofile https://download.docker.com/linux/rhel/docker-ce.repo
```

- Repository 등록 확인 (`docker-ce-stable` 확인)
```shell
sudo dnf repolist
```

- Docker engine 설치
```shell
sudo dnf install -y \
  docker-ce \
  docker-ce-cli \
  containerd.io \
  docker-buildx-plugin \
  docker-compose-plugin
```

- Docker 서비스 활성화
```shell
sudo systemctl enable --now docker

sudo systemctl status docker
```

- 설치 확인
```shell
# docker 버전 확인
docker --version

# docker compose 버전 확인
docker compose version

# containerd 서비스 상태 확인
sudo systemctl status containerd

# docker run 테스트
sudo docker run --rm hello-world
```

- 일반 사용자 Docker 실행 권한 부여
```shell
sudo usermod -aG docker $USER
```

--- 

### Rocky Linux 버전 별 차이

| 구분 | Rocky 8 | Rocky 9 | Rocky 10 |
| --- | --- | --- | --- |
| 패키지 관리자 | DNF | DNF | DNF |
| Repository 등록 | `--add-repo` | `--add-repo` | `addrepo` |
| Docker 설치 | `docker-ce` | `docker-ce` | `docker-ce` |
| 서비스 관리 | systemctl | systemctl | systemctl |
| SELinux | 지원 | 지원 | 지원 |

