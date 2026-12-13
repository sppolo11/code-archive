# Loki & Grafana Alloy

## 1. 개요

여러 서버에서 운영 중인 Docker 컨테이너의 로그를 한곳에서 조회할 수 있도록 Loki와 Grafana Alloy 기반의 로그 수집 환경을 구축하였다.

각 서버에 Alloy를 설치하여 컨테이너 로그를 수집하고, 중앙 Loki로 전송한다. 수집된 로그는 Grafana에서 서버 및 서비스별로 조회할 수 있도록 구성하였다.

### 사용 기술

| 구분 | 기술 |
|---|---|
| 로그 수집 | Grafana Alloy |
| 로그 저장 | Loki |
| 시각화 | Grafana |
| 로그 조회 | LogQL |

## 2. Architecture

```text
Server A
 ├── Docker Containers
 └── Alloy ──────────┐
                     │
Server B             │
 ├── Docker Containers
 └── Alloy ──────────┼── Loki ← Grafana
                     │
Server N             │
 ├── Docker Containers
 └── Alloy ──────────┘
```

각 서버의 Alloy에서 Docker 컨테이너 로그를 수집하고 중앙 Loki로 전송한다.

Loki와 Alloy가 동일한 서버에 있는 경우 Docker 내부 네트워크를 사용하며, 외부 서버에서는 Loki의 서버 주소와 포트를 지정하여 로그를 전송한다.

## 3. 주요 구현 내용

### 3.1 Docker 컨테이너 로그 수집

Alloy에서 Docker Socket을 통해 실행 중인 컨테이너를 탐색하고 로그를 수집한다.

```alloy
discovery.docker "containers" {
  host             = "unix:///var/run/docker.sock"
  refresh_interval = "10s"
}
```

컨테이너 탐색 주기는 10초로 설정하였다. 새로운 컨테이너가 배포되더라도 별도의 수집 대상 등록 없이 로그를 수집할 수 있다.

Loki와 Alloy 컨테이너는 로그 수집 대상에서 제외하였다.

### 3.2 로그 Label 관리

Docker 컨테이너 이름을 기준으로 `container`, `service_name` Label을 생성하고, 서버명과 환경 정보는 별도의 Label로 관리한다.

| Label | 설명 |
|---|---|
| host | 로그 수집 서버 |
| env | 운영 환경 |
| job | 로그 수집 유형 |
| container | Docker 컨테이너 이름 |
| service_name | 서비스 이름 |

Grafana에서 Label을 기준으로 조회할 서버와 서비스를 선택할 수 있다.

### 3.3 중앙 Loki 연동

각 서버에서 수집한 로그는 Loki Push API를 통해 중앙 Loki로 전송한다.

```alloy
loki.write "local" {
  endpoint {
    url = "http://loki:3100/loki/api/v1/push"
  }
}
```

외부 서버에 설치된 Alloy는 중앙 Loki의 접속 주소를 사용한다.

Alloy의 데이터 저장 경로는 호스트 디렉터리에 연결하여 컨테이너 재생성 시에도 로그 수집 위치 정보를 유지할 수 있도록 하였다.

**관련 코드:** [config.alloy](../../src/observability/alloy/config.alloy)

### 3.4 Loki 구성 및 로그 저장 정책

서비스 규모와 로그 수집량을 고려하여 Loki는 Single Binary 방식으로 구성하였다.

로그 저장소는 Object Storage 사용을 고려하였으나, 프로젝트 설계 및 견적 범위에 포함되어 있지 않아 호스트의 로컬 디스크를 사용하였다.

| 항목 | 설정 |
|---|---|
| 배포 방식 | Single Binary |
| Index | TSDB |
| Schema | v13 |
| 저장 방식 | Filesystem |
| Replication Factor | 1 |
| WAL | Enabled |
| 로그 보존 기간 | 30일 |
| Compaction 주기 | 10분 |
| 로그 삭제 지연 시간 | 2시간 |

WAL을 활성화하고 로그 데이터와 Index는 호스트 디렉터리에 저장한다.

디스크 사용량 관리를 위해 로그 보존 기간을 30일로 설정하고, Compactor를 통해 보존 기간이 지난 로그를 자동으로 삭제하도록 구성하였다.

**관련 코드:** [loki-config.yml](../../src/observability/loki/loki-config.yml)

### 3.5 Grafana 연동

Grafana에 Loki를 Datasource로 등록하여 서버 및 서비스별 로그를 조회하도록 했다.

LogQL을 이용하여 특정 컨테이너의 로그를 조회하거나 에러 메시지 검색이 가능하다.

```logql
{job="docker"}
```

```logql
{host="<SERVER_NAME>", container="<CONTAINER_NAME>"}
```

```logql
{job="docker"} |= "ERROR"
```

Loki Datasource는 Grafana Provisioning을 이용하여 YAML 파일로 관리한다.
**관련 코드:** [Loki Datasource Provisioning](../../src/monitoring/grafana/provisioning/datasources/loki.yml)

## 4. 소스 코드

| 파일 | 설명 |
|---|---|
| [docker-compose.yml](../../src/observability/docker-compose.yml) | Loki 및 Alloy 구성 |
| [config.alloy](../../src/observability/alloy/config.alloy) | Docker 로그 수집 및 전송 |
| [loki-config.yml](../../src/observability/loki/loki-config.yml) | 로그 저장 및 보존 정책 |