# EKS Storage 구성 및 운영

## 1. 개요

Amazon EKS 환경에서 데이터 저장 용도에 따라 EBS, EFS 및 Worker Node의 로컬 스토리지를 사용했다.

영구 데이터 저장에는 EBS를 사용하고, 여러 Pod 및 Worker Node에서 공유하는 데이터에는 EFS를 사용했다.

초기에는 여러 애플리케이션의 로그를 한곳에서 관리하기 위해 EFS를 사용했다.

운영 중 애플리케이션 수가 증가하면서 로그 출력이 지연되는 현상이 발생했다. 로그 쓰기 지연이 애플리케이션의 처리 속도에도 영향을 줄 수 있다고 판단하여 서비스 로그 저장 방식을 EFS에서 EBS로 변경했다.

또한, CronJob을 이용한 로그 정리 작업과 서비스 Pod의 재배포 과정에서 볼륨 마운트 및 해제 작업이 반복되었으며, CSI 컴포넌트의 메모리 사용량 증가와 컨테이너 재시작 현상이 발생했다.

반복적인 볼륨 관리 작업을 줄이기 위해 로그 정리 방식을 CronJob에서 DaemonSet으로 변경하고, 최종적으로 서비스 로그는 hostPath를 이용하여 Worker Node에 직접 저장하는 방식으로 변경했다.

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
| 배포 | Helm |

## 2. EBS 스토리지 구성

### 2.1 StorageClass

영구 데이터 저장이 필요한 서비스에는 EBS CSI Driver를 이용한 Dynamic Provisioning 방식을 적용했다.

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

| 설정 | 설정값 | 설명 |
|---|---|---|
| type | gp3 | EBS Volume Type 지정 |
| reclaimPolicy | Retain | PVC 삭제 시 PV 및 데이터 보존 |
| volumeBindingMode | WaitForFirstConsumer | Pod 배치 위치에 맞춰 볼륨 생성 |
| allowVolumeExpansion | true | 볼륨 용량 확장 허용 |

EBS Volume은 Availability Zone에 종속되므로 `WaitForFirstConsumer`를 사용하여 Pod가 배치될 노드와 동일한 AZ에 볼륨이 생성되도록 설정했다.

### 2.2 Persistent Volume Claim (PVC)

영구 데이터 저장이 필요한 서비스는 Helm Chart에서 PVC를 설정하고, gp3 StorageClass를 참조하여 EBS Volume이 자동으로 생성되도록 구성했다.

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

Pod가 재생성되더라도 기존 PVC를 통해 저장된 데이터를 사용할 수 있다.

## 3. EFS 스토리지 구성

### 3.1 공유 스토리지

여러 Pod 및 Worker Node에서 동일한 파일시스템을 사용해야 하는 경우 Amazon EFS를 사용했다.

EFS CSI Driver를 이용하여 PV/PVC를 구성하고, ReadWriteMany 방식으로 여러 노드에서 동일한 볼륨을 사용할 수 있도록 했다.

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

기존 EFS 파일시스템을 PV로 등록하고 PVC에서 참조하는 방식으로 구성했다.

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

PVC에서는 Label Selector를 이용하여 사용할 PV를 지정했다.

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

EFS의 PV/PVC에 설정한 용량은 바인딩 조건으로 사용되며, 실제 EFS 파일시스템의 사용량을 제한하지는 않는다.

### 3.3 Dynamic Provisioning

PVC 생성 시 EFS Access Point를 자동으로 생성할 수 있도록 Dynamic Provisioning용 StorageClass를 구성했다.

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

하나의 EFS 파일시스템에서 PVC별로 디렉터리와 접근 권한을 구분할 수 있다.

### 3.4 파일시스템 권한 관리

컨테이너 실행 사용자의 UID/GID와 EFS 디렉터리의 소유권이 일치하지 않으면 파일 생성 및 수정 시 권한 문제가 발생할 수 있다.

애플리케이션 실행 전 필요한 디렉터리를 생성하고 소유권을 설정하기 위해 initContainer를 사용했다.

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

## 4. 서비스 로그 스토리지 구조 개선

### 4.1 기존 구성 및 운영 문제

초기에는 EBS/EFS CSI를 이용하여 서비스 로그를 저장하고, CronJob을 통해 주기적으로 로그 파일을 정리했다.

CronJob이 실행될 때마다 Job과 Pod가 생성되고, 볼륨을 마운트하여 로그 정리 작업을 수행한 뒤 종료되는 구조였다.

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

운영 중 볼륨 연결 및 해제 작업이 반복되는 과정에서 CSI 컴포넌트의 메모리 사용량이 증가하고 컨테이너가 재시작되는 현상이 발생했다.

반복적인 볼륨 연결 및 해제 작업을 줄이기 위해 로그 정리 방식과 서비스 로그 저장 구조를 변경했다.

### 4.2 CronJob에서 DaemonSet으로 변경

로그 정리 작업을 수행할 때마다 Pod를 생성하지 않도록 CronJob을 DaemonSet으로 변경했다.

각 대상 Worker Node에서 로그 관리용 Pod를 상시 실행하고, Shell Script를 일정 주기로 반복 실행하는 방식으로 구성했다.

| 구분 | CronJob | DaemonSet |
|---|---|---|
| 실행 방식 | 지정된 시간마다 Job 생성 | 대상 노드별 Pod 상시 실행 |
| Pod 관리 | 작업 완료 후 종료 | 상시 실행 |
| 작업 주기 | Cron Schedule | Shell Script 반복 실행 |
| 볼륨 관리 | Pod 생성 및 종료에 따라 마운트 작업 반복 | Pod 실행 중 마운트 유지 |

### 4.3 hostPath 기반 로그 저장

로그 관리 작업을 DaemonSet으로 변경한 이후에도 서비스 Pod의 재배포나 노드 간 이동 과정에서는 CSI를 통한 볼륨 관리 작업이 발생할 수 있었다.

Rolling Update, Auto Scaling, Worker Node 교체 등으로 서비스 Pod가 재배치되는 경우에도 로그 저장을 위해 별도의 볼륨을 연결하지 않도록 hostPath 방식으로 변경했다.

| 데이터 유형 | 저장 방식 |
|---|---|
| 서비스 로그 | hostPath 기반 Worker Node 로컬 스토리지 |
| 영구 데이터 | EBS 기반 Persistent Volume |
| 공유 데이터 | EFS 기반 공유 스토리지 |
| 로그 백업 | Amazon S3 |

서비스 로그는 Worker Node의 `/logs` 디렉터리에 저장했다.

```yaml
volumes:
  - name: logs
    hostPath:
      path: /logs
      type: DirectoryOrCreate
```

애플리케이션 Pod와 로그 관리용 DaemonSet은 동일한 노드의 `/logs` 디렉터리를 사용한다.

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

서비스 로그 저장에는 CSI Driver를 사용하지 않고, 영구 데이터 및 공유 스토리지가 필요한 서비스에는 기존 EBS/EFS 구성을 유지했다.

### 4.4 Worker Node 초기화

Worker Node 생성 시 Launch Template의 User Data를 이용하여 로그 저장 디렉터리를 생성하고 사용자 및 그룹을 설정했다.

EFS 접근이 필요한 노드에는 `amazon-efs-utils`를 설치하여 EFS를 직접 마운트했다.

EFS Access Point와 TLS 옵션을 사용하고, 노드 재부팅 시에도 마운트될 수 있도록 `/etc/fstab`에 등록했다.

Worker Node 초기화 및 User Data 구성은 [Worker Node 구성 및 운영](./03-worker-node.md) 문서에서 설명한다.

## 5. S3 로그 백업 및 정리 자동화

### 5.1 구성 배경

hostPath 방식은 서비스 로그를 Worker Node의 로컬 스토리지에 저장하므로 노드 교체, 삭제 및 장애 발생 시 로그가 유실될 수 있다.

이를 보완하기 위해 각 Worker Node의 로그를 S3로 백업하고, 보관 기간이 지난 로그를 삭제하는 DaemonSet을 구성했다.

### 5.2 DaemonSet 구성

로그 관리용 DaemonSet은 Helm Chart로 배포했다.

| 구분 | 구성 |
|---|---|
| 배포 방식 | DaemonSet |
| 로그 경로 | /logs |
| Volume | hostPath |
| 실행 사용자 | UID 1010 |
| AWS 인증 | IRSA |
| 백업 대상 | Amazon S3 |
| 작업 실행 | Shell Script |

DaemonSet 전용 ServiceAccount에 S3 접근 권한을 가진 IAM Role을 연결했다.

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

Shell Script를 이용하여 압축된 로그 파일을 S3로 동기화하고, 보관 기간에 따라 로컬 로그 파일을 정리했다.

### 5.4 로그 보관 정책

| 항목 | 설정 |
|---|---|
| 작업 반복 주기 | 60초 |
| 백업 대상 경로 기준 | 현재 시간에서 30분을 뺀 시점의 날짜 경로 |
| S3 동기화 대상 | 압축 로그 파일 |
| 로컬 압축 로그 보관 | 24시간 |
| Tomcat 로그 | 보관 조건에 따른 파일 정리 |
| 디렉터리 관리 | 빈 디렉터리 삭제 |

로그 관리 스크립트의 세부 구현은 운영 자동화 문서에서 별도로 설명한다.

## 6. 개선 전후 비교

| 구분 | 기존 구성 | 개선 구성 |
|---|---|---|
| 서비스 로그 저장 | EBS/EFS CSI | hostPath |
| 로그 관리 방식 | CronJob | DaemonSet |
| 로그 관리 Pod | 주기적 생성 및 종료 | 대상 노드별 상시 실행 |
| 작업용 볼륨 관리 | 반복적인 마운트 및 해제 | 로컬 디렉터리 마운트 |
| 서비스 로그 저장용 CSI Driver | 사용 | 미사용 |
| 로그 백업 | 기존 로그 관리 방식 | DaemonSet 기반 S3 백업 |
| 영구 데이터 | EBS/EFS | EBS/EFS 유지 |
