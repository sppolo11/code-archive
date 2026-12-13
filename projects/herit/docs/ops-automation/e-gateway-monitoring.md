# E-Gateway 데이터 수신 모니터링 자동화

## 1. 개요

IoT 기기인 E-Gateway에서 데이터 전송이 중단되더라도 운영자가 즉시 인지하지 못하는 경우가 있었다.

기존에는 고객 VOC가 접수된 이후 관리자 페이지에서 데이터 수신 여부를 확인하거나, 서버에 직접 접속하여 로그를 조회하는 방식으로 대응했다.

이러한 반복 점검 작업을 줄이기 위해 Shell Script와 SQL을 이용하여 E-Gateway별 데이터 수신 상태를 주기적으로 확인하고, Slack, Zabbix 및 Grafana를 연계한 모니터링 환경을 구성했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 운영 자동화 | Shell Script, Cron |
| 데이터 조회 | MariaDB, SQL |
| 로그 조회 및 가공 | SSH, grep, awk, sort |
| 메트릭 수집 | Zabbix UserParameter |
| 시각화 | Grafana |
| 알림 | Slack |

## 2. 전체 구성

```mermaid
flowchart TD
    EGW[E-Gateway] --> Server[데이터 수집 서버]
    Server --> DB[(Amazon RDS)]
    Server --> Logs[Application Logs]

    DeviceList[DeviceList.dat] --> Check[egwCheck.sh]
    DeviceList --> Rate[egwDataRate.sh]
    DeviceList --> LastDate[LastDataDate.sh]

    DB --> Check
    DB --> Rate
    Logs --> LastDate

    Check --> Status[상태 관리 파일]
    Check --> Slack[Slack 중단 및 복구 알림]

    Rate --> Result[수신율 결과 파일]
    Result --> Agent[Zabbix Agent]
    Agent --> Zabbix[Zabbix Server]
    Zabbix --> Grafana[Grafana Dashboard]

    LastDate --> LastTime[(마지막 수신 시각 테이블)]
    LastTime --> Grafana

    Slack --> Operator[운영 담당자]
    Grafana --> Operator
```

데이터 수신 여부, 수신율 및 마지막 수신 시각을 각각 확인할 수 있도록 스크립트를 구성했다.

각 스크립트는 공통 E-Gateway 목록을 참조하며, Cron을 통해 주기적으로 실행하도록 구성했다.

## 3. 모니터링 대상 관리

E-Gateway별 정보를 `DeviceList.dat` 파일에서 관리했다.

| 항목 | 설명 |
|---|---|
| No | 모니터링 대상 구분 번호 |
| Device ID | 물리 E-Gateway 식별자 |
| Virtual Device ID | 서비스에서 사용하는 가상 기기 식별자 |
| Service | 서비스 유형 |
| Total Count | 전체 세대 수 또는 수집 대상 수 |
| Check | 모니터링 상태 관리 |
| Name | 설치 대상 구분명 |

스크립트마다 모니터링 대상 정보를 개별적으로 관리하지 않고 공통 목록 파일을 참조하도록 구성했다.

서비스 유형에 따라 조회할 DB 테이블 및 SQL을 구분하고, 모니터링 제외 대상은 점검 과정에서 제외했다.

## 4. 데이터 수신 중단 및 복구 알림

### 4.1 데이터 수신 상태 확인

`egwCheck.sh`에서 E-Gateway별 최근 데이터 수신 여부를 확인했다.

서비스 유형에 따라 조회 대상 테이블을 선택하고, 설정된 시간 범위 내에 갱신된 데이터 건수를 SQL로 조회했다.

```sql
SELECT COUNT(*)
FROM <SERVICE_STATUS_TABLE>
WHERE RESOURCE_URI LIKE '/300/%'
  AND DEVICE_ID = '<VDEVICE_ID>'
  AND UPDATE_TIME >= DATE_ADD(
      NOW(), INTERVAL -<INTERVAL_MINUTES> MINUTE
  );
```

데이터 조회 결과를 기반으로 E-Gateway의 수신 상태를 판단했다.

### 4.2 상태 변경 기반 Slack 알림

데이터 수신이 중단되거나 중단 상태에서 다시 수신이 시작되었을 때 Slack 알림을 전송하도록 구성했다.

E-Gateway별 이전 상태를 관리하여 동일한 상태가 지속되는 경우에는 반복적으로 알림을 전송하지 않도록 했다.

| 이전 상태 | 현재 상태 | 처리 |
|---|---|---|
| 정상 | 정상 | 알림 없음 |
| 정상 | 중단 | 수신 중단 알림 |
| 중단 | 중단 | 중복 알림 방지 |
| 중단 | 정상 | 수신 복구 알림 |
| 점검 제외 | - | 모니터링 제외 |

```mermaid
stateDiagram-v2
    [*] --> Normal

    Normal --> Normal: 데이터 수신 유지
    Normal --> Stopped: 데이터 수신 중단 / Slack 알림
    Stopped --> Stopped: 중단 지속 / 알림 생략
    Stopped --> Normal: 데이터 수신 재개 / 복구 알림
```

고객 VOC가 접수되기 전에도 데이터 수신 중단을 인지할 수 있도록 개선했다.

## 5. 마지막 데이터 수신 시각 자동 수집

### 5.1 DB 조회와 서버 로그 조회 분리

E-Gateway에서 서버로 데이터를 정상적으로 전송하더라도 애플리케이션의 데이터 처리 과정에서 문제가 발생하면 DB에 데이터가 저장되지 않을 수 있다.

E-Gateway의 데이터 전송 문제와 서버 내부의 데이터 처리 문제를 구분하기 위해 DB 조회와 별도로 데이터 수집 서버의 로그를 조회하도록 구성했다.

### 5.2 서버 로그 조회 자동화

`LastDataDate.sh`에서 SSH를 이용하여 데이터 수집 서버의 로그를 조회했다.

처리 과정은 다음과 같다.

1. E-Gateway 목록 조회
2. 서비스 유형에 따라 데이터 수집 서버 및 로그 경로 선택
3. 현재 call.log에서 Device ID에 해당하는 로그 검색
4. 필요한 경우 이전 로그 파일 추가 검색
5. MQTT 데이터 수신 로그 필터링
6. 로그에서 마지막 데이터 수신 시각 추출
7. DB 테이블에 결과 저장

로그 조회 과정에서는 Kafka 관련 로그 및 데이터 수신 시각 판단에 불필요한 메시지를 제외했다.

### 5.3 마지막 수신 시각 관리

추출한 마지막 데이터 수신 시각은 별도의 DB 테이블에서 관리했다.

E-Gateway별 기존 데이터 존재 여부에 따라 INSERT 또는 UPDATE를 수행했다.

```sql
INSERT INTO <LAST_DATA_TABLE>
    (DEVICE_ID, LAST_TIME)
VALUES
    ('<DEVICE_ID>', '<LAST_RECEIVED_TIME>');
```

```sql
UPDATE <LAST_DATA_TABLE>
SET LAST_TIME = '<LAST_RECEIVED_TIME>'
WHERE DEVICE_ID = '<DEVICE_ID>';
```

Grafana에서 해당 테이블을 조회하여 운영자가 서버에 직접 접속하지 않고도 E-Gateway별 마지막 데이터 수신 시각을 확인할 수 있도록 했다.

## 6. E-Gateway 데이터 수신율 모니터링

### 6.1 수신율 계산

데이터 수신 여부만으로는 E-Gateway에 연결된 전체 세대의 데이터가 정상적으로 수집되고 있는지 확인하기 어려웠다.

이를 보완하기 위해 `egwDataRate.sh`를 작성하여 일정 시간 동안 수신된 데이터 건수와 전체 수집 대상 수를 비교했다.

```text
데이터 수신율(%) = 최근 데이터 수신 건수 / 전체 수집 대상 수 × 100
```

서비스별 데이터 구조에 따라 다음과 같이 조회 방식을 구분했다.

- 서비스 유형에 따른 DB 테이블 선택
- Device ID 및 Resource URI 조건을 이용한 데이터 조회
- E-Gateway 등록 정보와 수집 데이터 JOIN
- 서비스에 따른 전체 수집 대상 수 조회
- 필요한 경우 DISTINCT를 이용한 중복 데이터 제외

조회한 데이터 건수와 전체 수집 대상 수를 이용하여 수신율을 계산했다.

```bash
echo "${data_count} ${total_count}" \
    | awk '{print $1/$2*100}'
```

계산 결과는 서비스 및 E-Gateway별 파일로 저장했다.

### 6.2 Zabbix UserParameter 연동

Zabbix Agent의 UserParameter를 이용하여 스크립트에서 생성한 수신율 결과 파일을 조회하도록 구성했다.

```mermaid
flowchart LR
    DB[(MariaDB)] --> Script[egwDataRate.sh]
    Script --> File[수신율 결과 파일]
    File --> Agent[Zabbix UserParameter]
    Agent --> Zabbix[Zabbix Server]
    Zabbix --> Grafana[Grafana]
```

DB 조회 및 수신율 계산 작업은 Shell Script에서 수행하고, Zabbix Agent에서는 계산된 결과 파일을 읽도록 역할을 분리했다.

Zabbix 구축 및 UserParameter 설정은 [Zabbix & Grafana Monitoring](../monitoring/zabbix.md) 문서에서 설명한다.

## 7. E-Gateway 로그 점검 스크립트

자동 모니터링 외에도 운영자가 특정 E-Gateway 또는 세대의 데이터를 직접 확인해야 하는 경우를 위해 로그 점검 스크립트를 작성했다.

| 스크립트 | 주요 기능 |
|---|---|
| egwLogCheck.sh | 특정 E-Gateway의 전체 세대 데이터 수신 상태 확인 |
| egwLogExport.sh | 특정 세대의 수신 데이터 조회 및 추출 |

서버에 직접 접속하여 로그 파일을 찾고 검색 조건을 입력하는 작업을 줄이기 위해 서비스 및 E-Gateway 정보를 입력받아 필요한 로그를 조회하도록 구성했다.

현재 로그와 압축된 이전 로그를 함께 검색하고, grep, awk, sort 등을 이용하여 필요한 데이터를 추출했다.

## 8. Grafana 및 Slack 기반 운영 개선

### 8.1 데이터 수신 상태 확인

Grafana에서 E-Gateway별 데이터 수신율과 마지막 데이터 수신 시각을 함께 확인할 수 있도록 구성했다.

| 모니터링 항목 | 확인 방법 |
|---|---|
| 데이터 수신율 | Frafana (Zabbix Datasource) |
| 마지막 데이터 수신 시각 | Grafana (MariaDB Datasource) |
| 데이터 수신 중단 및 복구 | Slack 알림 |

데이터 수신율과 마지막 수신 시각을 비교하여 E-Gateway의 데이터 전송 상태 및 서버의 데이터 처리 상태를 점검할 수 있도록 했다.

### 8.2 운영팀 협업 및 업무 이관

초기에는 데이터 수신 중단 알림이 발생할 때마다 직접 로그와 DB를 조회하여 확인하는 경우가 많았다.

이후 운영팀을 Slack 알림 채널에 추가하고, Grafana에서 E-Gateway별 수신 상태를 확인하는 방법을 안내했다.

운영 담당자가 직접 데이터 수신 상태를 확인하고 초기 대응할 수 있도록 운영 방식을 개선했다.

## 9. 개선 전후 비교

| 구분 | 개선 전 | 개선 후 |
|---|---|---|
| 수신 중단 인지 | 고객 VOC 및 수동 점검 | Slack 자동 알림 |
| 수신 복구 확인 | 관리자 페이지 및 DB 조회 | Slack 복구 알림 |
| 데이터 수신율 | 개별 DB 조회 | Zabbix 및 Grafana |
| 마지막 수신 시각 | 서버 접속 및 로그 조회 | Grafana Dashboard |
| 로그 점검 | 서버별 수동 명령 실행 | 로그 점검 스크립트 |
| 초기 대응 | 인프라 담당자 중심 | 운영팀과 업무 분담 |

## 10. 소스 코드

| 소스 | 주요 기능 |
|---|---|
| [egwCheck.sh](../../src/scripts/egwCheck/egwCheck.sh) | 데이터 수신 중단 및 복구 알림 |
| [egwDataRate.sh](../../src/scripts/egwDataRate/egwDataRate.sh) | E-Gateway별 데이터 수신율 계산 |
| [LastDataDate.sh](../../src/scripts/egwLastDataDate/LastDataDate.sh) | 서버 로그 기반 마지막 수신 시각 수집 |
| [egwLogs](../../src/scripts/egwLogs/) | E-Gateway 및 세대별 로그 조회 |
| [egwDeviceList](../../src/scripts/egwDeviceList/) | 모니터링 대상 정보 관리 |

## 11. 관련 문서

- [Zabbix & Grafana Monitoring](../monitoring/zabbix.md)
- [운영 자동화](./README.md)