# Zabbix & Grafana 기반 Monitoring

## 1. 개요

Kubernetes 도입 이전의 Linux 서버 기반 서비스 환경에서 시스템 상태 및 서비스별 운영 지표를 모니터링하기 위해 Zabbix를 구축했다.

Zabbix Agent를 이용한 시스템 메트릭 수집 외에도 UserParameter와 Shell Script를 활용하여 서비스에 필요한 사용자 정의 메트릭을 수집하고, Grafana에서 시각화하도록 구성했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 모니터링 | Zabbix 5.0 |
| 메트릭 수집 | Zabbix Agent, UserParameter |
| 시각화 | Grafana |
| 데이터베이스 | MySQL |
| 웹 서버 | Nginx, PHP-FPM |
| 운영체제 | Ubuntu 20.04 |
| 운영 자동화 | Shell Script, Cron |

## 2. 모니터링 아키텍처

```mermaid
flowchart LR
    subgraph Servers[Linux Servers]
        A[Zabbix Agent]
        B[System Metrics]
        C[Custom Metrics]
        B --> A
        C --> A
    end

    A --> Z[Zabbix Server]
    Z --> DB[(MySQL)]
    Z --- Web[Nginx / PHP-FPM]
    Z --> G[Grafana]
```

Zabbix Agent를 통해 모니터링 대상 서버의 시스템 메트릭과 사용자 정의 메트릭을 수집했다.

Grafana에 Zabbix Datasource를 추가하여 수집된 메트릭을 Dashboard에서 확인하도록 구성했다.

## 3. Zabbix 구축 및 메트릭 수집

### 3.1 Zabbix Server 구성

Ubuntu 20.04 환경에서 Zabbix 5.0을 설치하고, MySQL을 이용하여 Zabbix 설정 및 수집 데이터를 저장하도록 구성했다.

Zabbix Frontend는 Nginx와 PHP-FPM을 이용하여 구성했다.

### 3.2 Zabbix Agent 구성

모니터링 대상 서버에 Zabbix Agent를 설치하고 Zabbix Server에 Host를 등록했다.

- Host Group을 이용한 모니터링 대상 분류
- Host별 Zabbix Agent 연결 설정
- Linux OS Template 적용
- Item별 메트릭 수집 주기 설정
- History 및 Trend 데이터 보관 기간 설정

기본 Linux Template을 활용하여 시스템 메트릭을 수집하고, 서비스별 추가 모니터링 항목은 Custom Item으로 구성했다.

## 4. UserParameter 기반 Custom Metric 수집

### 4.1 사용자 정의 메트릭 구성

기본 Template에서 제공하지 않는 서비스별 상태 및 운영 지표를 수집하기 위해 Zabbix Agent의 UserParameter를 활용했다.

Shell Command 또는 Script의 실행 결과를 Zabbix Item으로 등록하여 사용자 정의 메트릭을 수집하도록 구성했다.

### 4.2 E-Gateway 데이터 수신율 모니터링

IoT 기기의 데이터 수신 상태를 확인하기 위해 E-Gateway별 데이터 수신 건수 및 수신율을 사용자 정의 메트릭으로 구성했다.

Shell Script에서 DB를 조회하여 일정 시간 동안 수신된 데이터 건수와 전체 세대 수 대비 수신율을 계산하고, 결과를 파일로 저장했다.

Zabbix Agent에서는 UserParameter를 통해 해당 파일의 값을 수집하도록 구성했다.

```mermaid
flowchart TD
    DB[(Amazon RDS)] --> Script[Shell Script / Cron]
    Script --> Count[데이터 수신 건수 계산]
    Script --> Rate[데이터 수신율 계산]

    Count --> File[Result Files]
    Rate --> File

    File --> Agent[Zabbix Agent / UserParameter]
    Agent --> Zabbix[Zabbix Server]
    Zabbix --> Grafana[Grafana Dashboard]
```

### 4.3 UserParameter 설정

```ini
UserParameter=gateway01.status,cat /zabbix/result/CNT_GATEWAY01.txt
UserParameter=gateway01.rate,cat /zabbix/result/RATE_GATEWAY01.txt
```

데이터 수신 건수와 수신율을 별도의 Item으로 등록하여 수집하도록 구성했다.

DB 조회 및 수신율 계산 작업은 Cron으로 주기적으로 실행하고, Zabbix Agent에서는 계산된 결과 파일만 조회하도록 구성했다.

이를 통해 메트릭 수집 과정과 DB 조회 및 데이터 처리 작업을 분리했다.

E-Gateway 상태 점검, 데이터 수신율 계산 및 Slack 알림 자동화에 대한 세부 구현은 [E-Gateway 모니터링 자동화](../automation/gateway-monitoring.md) 문서에서 설명한다.

## 5. Grafana 연동

Grafana에 Zabbix Datasource를 추가하여 Zabbix에서 수집한 메트릭을 조회하도록 구성했다.

E-Gateway별 데이터 수신율과 마지막 데이터 수신 시각을 하나의 Grafana Dashboard에서 확인할 수 있도록 구성했다.

운영 담당자가 개별 서버에 접속하거나 DB를 직접 조회하지 않고도 데이터 수신 상태를 확인할 수 있도록 했다.

## 6. 주요 구현 및 운영 경험

- Linux 서버 기반 Zabbix 모니터링 환경 구축
- Zabbix Agent, Host Group 및 Template 구성
- UserParameter 기반 사용자 정의 메트릭 수집
- Shell Script 및 DB 조회 결과를 활용한 서비스 모니터링
- Grafana Datasource 및 Dashboard 연동
- 운영팀과 모니터링 정보 공유 및 초기 점검 업무 분담

## 7. 관련 문서

| 문서 | 주요 내용 |
|---|---|
| [Prometheus & Grafana Monitoring](./prometheus-grafana.md) | EKS 기반 모니터링 환경 구축 |
| [E-Gateway 모니터링 자동화](../automation/gateway-monitoring.md) | 데이터 수신 상태 점검 및 알림 자동화 |