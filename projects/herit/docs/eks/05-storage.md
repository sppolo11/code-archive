# EKS Storage 구성 및 운영

## 1. 개요

Amazon EKS 환경에서 워크로드의 특성에 따라 EBS, EFS 및 Worker Node의 로컬 스토리지를 활용했다.

영구 데이터 저장에는 EBS를 사용하고, 여러 Pod 및 Worker Node에서 공유해야 하는 데이터에는 EFS를 사용했다.

초기에는 서비스 로그도 EBS/EFS CSI 기반으로 저장하였으나, 운영 과정에서 CSI 컴포넌트의 메모리 사용량 증가 및 컨테이너 재시작 문제가 발생했다.

로그 관리 작업을 CronJob에서 DaemonSet으로 변경하고, 서비스 로그 저장 방식을 hostPath 기반으로 전환했다. 노드 로컬 스토리지 사용에 따른 로그 유실 위험을 줄이기 위해 Amazon S3 기반 로그 백업 및 파일 정리 작업을 자동화했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 블록 스토리지 | Amazon EBS (gp3) |
| 공유 스토리지 | Amazon EFS |
| 스토리지 관리 | EBS CSI Driver, EFS CSI Driver |
| Kubernetes Volume | StorageClass, PV, PVC, hostPath |
| 로그 백업 | Amazon S3 |
| 운영 자동화 | CronJob, DaemonSet, Shell Script |
| AWS 접근 권한 | IRSA |
| 배포 및 구성 관리 | Helm |

## 2. EBS 스토리지 구성

### 2.1 StorageClass

Amazon EBS CSI Driver를 이용하여 Persistent Volume을 동적으로 생성하고, 영구 데이터 저장이 필요한 워크로드에서 사용할 수 있도록 구성했다.

EBS Volume Type은 gp3를 사용했다.

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: gp3
provisioner: ebs.csi.aws.com
parameters:
  type: gp3
reclaimPolicy: Retain
volumeBindingMode: WaitForFirstConsumer
allowVolumeExpansion: true
```

주요 설정은 다음과 같다.

| 설정 | 설정값 | 구성 목적 |
|---|---|---|
| type | gp3 | EBS Volume Type 지정 |
| reclaimPolicy | Retain | PVC 삭제 시 PV 및 데이터 보존 |
| volumeBindingMode | WaitForFirstConsumer | Pod의 스케줄링 위치를 고려한 볼륨 생성 |
| allowVolumeExpansion | true | 스토리지 용량 확장 지원 |

EBS Volume은 Availability Zone에 종속되므로 `WaitForFirstConsumer`를 사용하여 Pod가 배치될 노드의 위치를 고려해 볼륨을 생성하도록 구성했다.

### 2.2 Prometheus 영구 스토리지

Prometheus의 메트릭 데이터를 영구적으로 저장하기 위해 gp3 StorageClass를 적용했다.

kube-prometheus-stack의 Helm values에서 Prometheus의 Persistent Volume Claim 설정을 관리했다.

```yaml
prometheus:
  prometheusSpec:
    storageSpec:
      volumeClaimTemplate:
        spec:
          storageClassName: gp3
          accessModes:
            - ReadWriteOnce
          resources:
            requests:
              storage: 30Gi
```

Prometheus Pod가 재시작되거나 재배포되더라도 기존 Persistent Volume을 재사용할 수 있도록 구성했다.

Prometheus의 메트릭 수집 및 보관 정책은 Monitoring 문서에서 설명한다.

## 3. EFS 스토리지 구성

### 3.1 공유 스토리지

여러 Pod 및 Worker Node에서 동일한 파일시스템에 접근해야 하는 환경에는 Amazon EFS를 사용했다.

EFS CSI Driver를 이용하여 Kubernetes Persistent Volume을 구성하고, ReadWriteMany 방식으로 공유 스토리지에 접근할 수 있도록 했다.

```mermaid
flowchart TD
    subgraph N1[Worker Node 1]
        A[Application Pod]
    end

    subgraph N2[Worker Node 2]
        B[Application Pod]
    end

    A --> C[PVC]
    B --> C
    C --> D[Persistent Volume]
    D --> E[Amazon EFS]
```

### 3.2 Static Provisioning

기존 EFS 파일시스템을 Kubernetes Persistent Volume으로 등록하고 PVC에서 참조하는 방식을 구성했다.

```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: efs-shared-pv
  labels:
    purpose: shared
spec:
  capacity:
    storage: 20Gi
  volumeMode: Filesystem
  accessModes:
    - ReadWriteMany
  persistentVolumeReclaimPolicy: Retain
  storageClassName: ""
  csi:
    driver: efs.csi.aws.com
    volumeHandle: <EFS_FILE_SYSTEM_ID>
```

PVC에서는 Label Selector를 이용하여 사용할 Persistent Volume을 지정했다.

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: efs-shared-pvc
spec:
  accessModes:
    - ReadWriteMany
  storageClassName: ""
  resources:
    requests:
      storage: 20Gi
  selector:
    matchLabels:
      purpose: shared
```

기존 EFS 파일시스템을 재사용하거나 특정 Persistent Volume을 지정해야 하는 경우 Static Provisioning 방식을 활용했다.

EFS의 PV/PVC 용량 설정은 Kubernetes의 바인딩 조건으로 사용되며, 실제 EFS 파일시스템의 사용량을 해당 용량으로 제한하는 것은 아니다.

### 3.3 Dynamic Provisioning

EFS Access Point를 이용한 Dynamic Provisioning용 StorageClass도 구성했다.

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: efs-logs-sc-dynamic
provisioner: efs.csi.aws.com
parameters:
  provisioningMode: efs-ap
  fileSystemId: <EFS_FILE_SYSTEM_ID>
  directoryPerms: "0775"
reclaimPolicy: Retain
volumeBindingMode: Immediate
allowVolumeExpansion: true
```

EFS Access Point를 이용하여 PVC별로 사용할 디렉터리와 접근 환경을 구성할 수 있도록 했다.

### 3.4 파일시스템 권한 관리

컨테이너 실행 사용자와 EFS 디렉터리의 소유권이 일치하지 않는 경우 파일 접근 및 쓰기 권한 문제가 발생할 수 있다.

필요한 디렉터리를 생성하고 애플리케이션 실행 사용자의 UID/GID에 맞춰 권한을 설정하기 위해 initContainer를 활용했다.

```yaml
initContainers:
  - name: init-permissions
    image: busybox
    command:
      - sh
      - -c
      - mkdir -p /logs && chown -R 1010:1010 /logs
    securityContext:
      runAsUser: 0
    volumeMounts:
      - name: logs
        mountPath: /logs
```

Worker Node의 사용자 및 그룹 설정과 애플리케이션 컨테이너의 실행 권한을 고려하여 파일시스템 접근 권한을 관리했다.

## 4. 서비스 로그 스토리지 구조 개선

### 4.1 기존 구성 및 운영 문제

초기에는 EBS/EFS CSI 기반으로 서비스 로그를 저장하고, CronJob을 이용하여 주기적인 로그 정리 작업을 수행했다.

CronJob이 실행될 때마다 Job과 Pod가 생성되고, 로그 정리 대상 볼륨을 연결하여 작업을 수행한 뒤 종료되는 구조였다.

```mermaid
flowchart TD
    A[CronJob 실행] --> B[Job 및 Pod 생성]
    B --> C[Volume 연결 및 Mount]
    C --> D[로그 정리 작업]
    D --> E[Pod 종료]
    E --> F[Volume Unmount 및 연결 해제]
    F --> G[다음 실행 주기]
    G --> A
```

운영 과정에서 볼륨 연결 및 해제 작업이 반복되면서 CSI 컴포넌트의 메모리 사용량이 지속적으로 증가하고 컨테이너가 재시작되는 현상이 관찰되었다.

반복적인 볼륨 관리 작업을 줄이고 서비스 로그 저장 환경의 안정성을 확보하기 위해 로그 관리 작업과 스토리지 구성을 변경했다.

### 4.2 CronJob에서 DaemonSet으로 변경

로그 정리 작업을 실행할 때마다 Job과 Pod를 생성하는 구조를 개선하기 위해 DaemonSet 방식으로 변경했다.

각 대상 Worker Node에서 로그 관리용 Pod를 상시 실행하고, Shell Script의 반복 실행 구조를 이용하여 주기적인 로그 관리 작업을 수행하도록 구성했다.

| 구분 | CronJob | DaemonSet |
|---|---|---|
| 실행 방식 | 지정된 시간마다 Job 생성 | 대상 노드별 Pod 상시 실행 |
| Pod 관리 | 작업 실행 및 종료 반복 | 상시 실행 |
| 작업 주기 | Cron Schedule | Shell Script 반복 실행 |
| 노드별 로그 관리 | 별도 구성 필요 | 각 노드에서 처리 |
| 작업용 볼륨 관리 | Pod 생성 및 종료에 따라 반복 | Pod 실행 중 마운트 유지 |

로그 관리 작업을 위해 반복적으로 Pod를 생성하고 볼륨을 연결하는 작업을 줄였다.

### 4.3 hostPath 기반 로그 저장

로그 관리 작업을 DaemonSet으로 변경하더라도 서비스 Pod의 재배포 및 다른 Worker Node로의 재배치 과정에서는 CSI 기반 볼륨 관리 작업이 계속 발생할 수 있었다.

Rolling Update, Auto Scaling, Worker Node 교체 등 일반적인 Kubernetes 운영 과정에서도 이러한 작업이 발생할 수 있으므로, 서비스 로그 저장 경로에서 CSI Driver에 대한 의존성을 제거하는 방향으로 스토리지 구성을 변경했다.

서비스 로그와 영구 데이터의 저장 방식을 다음과 같이 분리했다.

| 데이터 유형 | 저장 방식 |
|---|---|
| 서비스 로그 | hostPath 기반 Worker Node 로컬 스토리지 |
| 영구 데이터 | EBS 기반 Persistent Volume |
| 공유 데이터 | EFS 기반 공유 스토리지 |
| 로그 백업 | Amazon S3 |

서비스 로그는 Worker Node의 `/logs` 디렉터리에 저장하도록 구성했다.

```yaml
volumes:
  - name: logs
    hostPath:
      path: /logs
      type: DirectoryOrCreate
```

애플리케이션 Pod와 로그 관리용 DaemonSet에서 동일한 노드의 로그 디렉터리를 참조하도록 구성했다.

```mermaid
flowchart TD
    subgraph N1[Worker Node 1]
        A[Application Pod]
        B[hostPath /logs]
        C[Log Sync DaemonSet]
        A --> B
        B --> C
    end

    subgraph N2[Worker Node 2]
        D[Application Pod]
        E[hostPath /logs]
        F[Log Sync DaemonSet]
        D --> E
        E --> F
    end

    C --> G[Amazon S3]
    F --> G
```

서비스 Pod가 다른 노드로 재배치되더라도 서비스 로그 저장을 위해 별도의 CSI 기반 Persistent Volume을 연결할 필요가 없도록 구성했다.

영구 데이터 및 공유 스토리지가 필요한 워크로드에는 기존 EBS/EFS 구성을 유지했다.

### 4.4 Worker Node 초기화

Worker Node 생성 시 Launch Template의 User Data를 이용하여 서비스 로그 저장에 필요한 디렉터리와 사용자 및 그룹 설정을 적용했다.

공유 데이터 및 백업 등 EFS 접근이 필요한 노드에는 `amazon-efs-utils`를 이용하여 EFS를 직접 마운트하는 구성도 적용했다.

EFS Access Point와 TLS 옵션을 이용하여 파일시스템에 접근하고, `/etc/fstab`을 통해 마운트 설정을 관리했다.

Worker Node 초기화 및 User Data 구성은 [Worker Node 구성 및 운영](./worker-node.md) 문서에서 설명한다.

## 5. S3 로그 백업 및 정리 자동화

### 5.1 구성 배경

hostPath 기반 로그 저장은 서비스 로그를 Worker Node의 로컬 스토리지에 저장하므로 노드 교체, 삭제 및 장애 발생 시 로그가 유실될 수 있다.

이를 보완하기 위해 각 Worker Node의 로그를 Amazon S3로 백업하고, 일정 기간이 지난 로그를 자동으로 정리하는 DaemonSet을 구성했다.

### 5.2 DaemonSet 구성

로그 관리용 DaemonSet은 Helm Chart로 구성했다.

각 대상 Worker Node의 `/logs` 디렉터리를 hostPath로 마운트하고, 해당 디렉터리의 로그를 백업 및 정리하도록 구성했다.

| 구분 | 구성 |
|---|---|
| Workload | DaemonSet |
| 로그 경로 | /logs |
| Volume | hostPath |
| 실행 사용자 | UID 1010 |
| AWS 인증 | IRSA |
| 백업 대상 | Amazon S3 |
| 작업 실행 | Shell Script |

DaemonSet 전용 ServiceAccount에 S3 접근 권한을 가진 IAM Role을 연결하여 로그 백업 작업을 수행하도록 구성했다.

### 5.3 로그 백업 및 정리 흐름

```mermaid
flowchart TD
    A[Application Log] --> B[Worker Node /logs]
    B --> C[Log Sync DaemonSet]
    C --> D[백업 대상 로그 확인]
    D --> E[압축 로그 S3 동기화]
    E --> F[Amazon S3]
    E --> G[보관 기간 확인]
    G --> H[오래된 로그 및 빈 디렉터리 정리]
    H --> I[60초 대기]
    I --> D
```

Shell Script에서 백업 대상 로그를 확인하고 Amazon S3로 동기화한 뒤, 보관 기간에 따라 로컬 로그 파일을 정리하는 작업을 수행했다.

### 5.4 로그 보관 정책

| 항목 | 설정 |
|---|---|
| 작업 반복 주기 | 60초 |
| 백업 대상 경로 기준 | 현재 시간 기준 30분 이전의 날짜 경로 |
| S3 동기화 대상 | 압축 로그 파일 |
| 로컬 압축 로그 보관 | 24시간 |
| Tomcat 로그 | 보관 조건에 따른 파일 정리 |
| 디렉터리 관리 | 빈 디렉터리 삭제 |

노드 로컬 스토리지에 로그가 지속적으로 누적되지 않도록 백업 및 파일 정리 작업을 자동화했다.

로그 관리 스크립트의 세부 구현은 운영 자동화 문서에서 별도로 설명한다.

## 6. 개선 전후 비교

| 구분 | 기존 구성 | 개선 구성 |
|---|---|---|
| 서비스 로그 저장 | EBS/EFS CSI | hostPath |
| 로그 관리 Workload | CronJob | DaemonSet |
| 로그 관리 Pod | 주기적 생성 및 종료 | 대상 노드별 상시 실행 |
| 작업용 볼륨 관리 | 반복적인 연결 및 해제 | 로컬 디렉터리 마운트 |
| 서비스 로그 저장용 CSI 의존성 | 있음 | 제거 |
| 로그 백업 | 기존 로그 관리 방식 | DaemonSet 기반 S3 백업 |
| 로그 보관 관리 | CronJob 기반 | Shell Script 기반 자동화 |
| 영구 데이터 | EBS/EFS | EBS/EFS 유지 |

로그 관리 작업을 CronJob에서 DaemonSet으로 변경하여 반복적인 Pod 생성 및 볼륨 관리 작업을 줄였다.

서비스 로그와 영구 데이터의 스토리지 구성을 분리하여 서비스 로그 저장 경로에서 CSI Driver에 대한 의존성을 제거했다.

노드 로컬 스토리지 사용에 따른 로그 유실 위험과 디스크 사용량 증가를 고려하여 S3 로그 백업 및 파일 정리 작업을 자동화했다.