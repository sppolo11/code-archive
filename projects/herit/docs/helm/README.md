# Helm 기반 Application 배포 및 구성 관리

## 1. 개요

기존 EC2 환경에서 운영하던 애플리케이션을 Amazon EKS로 전환하면서 Kubernetes 배포 설정을 Helm Chart로 관리했다.

`helm create`로 생성한 기본 Chart를 바탕으로 애플리케이션별 배포 템플릿을 작성하고, 서비스 실행 환경과 운영에 필요한 설정을 추가했다.

Deployment, Service, Ingress뿐 아니라 Health Check, Lifecycle, Volume Mount, Workload Scheduling, 모니터링 연동 등의 설정을 Helm Chart에서 관리했다.

작성한 Chart는 초기 배포 테스트를 거쳐 Argo CD에 등록하고 GitOps 기반으로 운영했다.

### 주요 기술

| 구분 | 기술 |
|---|---|
| 배포 템플릿 | Helm, Go Template |
| 컨테이너 운영 | Kubernetes, Amazon EKS |
| 컨테이너 이미지 | Amazon ECR |
| GitOps | Argo CD |
| 모니터링 연동 | Prometheus, ServiceMonitor |

## 2. Helm Chart 구성

### 2.1 Application별 Chart 관리

애플리케이션별 실행 환경, 포트, 리소스 사용량, 스토리지 및 배치 정책이 서로 달라 서비스별로 Helm Chart를 구성했다.

주요 Chart의 구성은 다음과 같다.

```text
helm-charts/
├── echall/
│   ├── ami-data/
│   ├── ami-service/
│   ├── echall-dashboard/
│   ├── echall-stat/
│   └── ...
├── piggybank2/
│   ├── piggybank2-api-service/
│   ├── piggybank2-common-service/
│   ├── piggybank2-batch/
│   └── ...
├── argocd/
├── jenkins/
├── kube-system/
├── monitoring/
├── observability/
└── logging/
```

Application Chart는 기본 Helm Template을 바탕으로 직접 작성하였으며, Jenkins, Argo CD, Prometheus 등의 플랫폼 구성 요소는 기존 Chart를 운영 환경에 맞게 설정하여 사용했다.

### 2.2 Chart 내부 구조

대표 Application Chart의 주요 파일 구성은 다음과 같다.

```text
application-chart/
├── Chart.yaml
├── values.yaml
├── values-custom.yaml
└── templates/
    ├── _helpers.tpl
    ├── deployment.yaml
    ├── service.yaml
    ├── ingress.yaml
    ├── configmap.yaml
    ├── serviceaccount.yaml
    ├── hpa.yaml
    └── servicemonitor.yaml
```

| 파일 | 역할 |
|---|---|
| Chart.yaml | Chart 이름 및 버전 정보 |
| values.yaml | 애플리케이션 기본 배포 설정 |
| values-custom.yaml | 기본 설정에 대한 Override |
| _helpers.tpl | 리소스 이름, Label 및 Selector 관리 |
| deployment.yaml | 컨테이너 실행 및 Pod 구성 |
| service.yaml | 애플리케이션 서비스 접근 설정 |
| ingress.yaml | 외부 서비스 접근 및 ALB 연동 |
| configmap.yaml | 애플리케이션 설정 관리 |
| serviceaccount.yaml | ServiceAccount 구성 |
| hpa.yaml | Pod 자동 확장 설정 |
| servicemonitor.yaml | Prometheus 메트릭 수집 설정 |

## 3. 배포 설정 관리

### 3.1 기본 설정과 변경 설정 분리

애플리케이션 운영에 필요한 기본 설정은 `values.yaml`에서 관리하고, 배포 과정에서 변경되는 설정은 `values-custom.yaml`을 이용하여 Override하도록 구성했다.

대표적으로 컨테이너 이미지 Tag를 별도로 관리했다.

```yaml
# values-custom.yaml

image:
  tag: "<COMMIT_SHA>"
```

Deployment Template에서는 이미지 저장소, Chart 이름, Branch 및 Tag를 조합하여 사용할 컨테이너 이미지를 지정했다.

```yaml
image: "{{ .Values.image.repository }}/{{ .Chart.Name }}/{{ .Values.image.branch }}:{{ .Values.image.tag | default .Chart.AppVersion }}"
```

이를 통해 컨테이너 이미지가 변경되더라도 Deployment Template을 직접 수정하지 않고 이미지 Tag를 변경하여 배포할 수 있도록 구성했다.

### 3.2 리소스 이름 및 Label 관리

`_helpers.tpl`을 이용하여 Kubernetes 리소스의 이름, 공통 Label 및 Selector를 관리했다.

```yaml
{{- define "ami-service.selectorLabels" -}}
app.kubernetes.io/name: {{ include "ami-service.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}
```

Deployment와 Service에서 동일한 Helper Template을 참조하도록 구성했다.

```yaml
selector:
  {{- include "ami-service.selectorLabels" . | nindent 4 }}
```

리소스별 이름 및 Label을 개별적으로 작성하지 않고 공통 Template에서 관리했다.

## 4. Deployment Template 구성

### 4.1 컨테이너 실행 설정

애플리케이션별 실행 환경에 필요한 설정을 `values.yaml`에서 관리했다.

| 구분 | 주요 설정 |
|---|---|
| 컨테이너 이미지 | repository, branch, tag, pullPolicy |
| 실행 명령 | command, args |
| 환경 변수 | env, envFrom |
| 실행 권한 | securityContext, podSecurityContext |
| 종료 설정 | terminationGracePeriodSeconds |
| 배포 전략 | strategy |
| 컨테이너 Lifecycle | postStart, preStop |
| DNS 및 Host 설정 | dnsPolicy, hostAliases |

애플리케이션 실행 스크립트 및 환경 변수 등 서비스별로 달라지는 설정을 Template과 분리했다.

### 4.2 Health Check

애플리케이션의 실행 상태와 서비스 요청 처리 가능 여부를 확인하기 위해 Startup Probe, Readiness Probe 및 Liveness Probe를 구성했다.

Probe 사용 여부와 세부 설정은 애플리케이션별 values에서 관리했다.

```yaml
{{- if eq .Values.probe.enabled true }}
{{- with .Values.probe.startupProbe }}
startupProbe:
  {{- toYaml . | nindent 12 }}
{{- end }}
{{- with .Values.probe.readinessProbe }}
readinessProbe:
  {{- toYaml . | nindent 12 }}
{{- end }}
{{- with .Values.probe.livenessProbe }}
livenessProbe:
  {{- toYaml . | nindent 12 }}
{{- end }}
{{- end }}
```

애플리케이션의 초기 실행 시간과 서비스 특성에 따라 Probe별 실행 주기 및 실패 허용 횟수를 설정했다.

### 4.3 배포 및 종료 정책

Deployment의 RollingUpdate 전략과 컨테이너 종료 대기 시간을 values에서 관리했다.

애플리케이션 실행 및 종료 과정에서 추가 작업이 필요한 경우 Lifecycle Hook을 사용할 수 있도록 Template에 반영했다.

- RollingUpdate Strategy
- terminationGracePeriodSeconds
- postStart
- preStop

### 4.4 Resource 관리

애플리케이션별 CPU 및 Memory 사용량을 고려하여 Resource Requests와 Limits를 설정했다.

```yaml
{{- with .Values.resources }}
resources:
  {{- toYaml . | nindent 12 }}
{{- end }}
```

Resource 설정을 Deployment Template과 분리하여 애플리케이션별로 관리했다.

### 4.5 Workload Scheduling

애플리케이션의 리소스 특성과 Worker Node의 용도를 고려하여 Pod 배치 정책을 구성했다.

- nodeSelector
- Node Affinity
- Pod Affinity 및 Anti-Affinity
- Tolerations

```yaml
{{- if .Values.affinity.enabled }}
affinity:
  {{- with (omit .Values.affinity "enabled") }}
  {{- toYaml . | nindent 8 }}
  {{- end }}
{{- end }}
```

Affinity 사용 여부는 values에서 관리하고, 활성화된 경우에만 Deployment에 해당 설정이 반영되도록 구성했다.

Worker Node 구성 및 배치 정책은 [EKS Auto Scaling 및 Scheduling](../eks/scaling.md) 문서에서 설명한다.

### 4.6 HPA 및 Replica 관리

애플리케이션별 HPA 사용 여부를 설정할 수 있도록 구성했다.

```yaml
{{- if not .Values.autoscaling.enabled }}
replicas: {{ .Values.replicaCount }}
{{- end }}
```

HPA가 활성화된 경우 Deployment에서 고정 Replica 설정을 제외하고, HPA가 비활성화된 경우에는 values에 지정된 Replica 수를 사용하도록 구성했다.

HPA Template에서는 다음 설정을 관리했다.

- minReplicas
- maxReplicas
- CPU Utilization
- Memory Utilization

운영 중 애플리케이션의 부하 특성과 Worker Node 운영 비용을 고려하여 HPA 사용 여부를 관리했다.

## 5. Service 및 Ingress 구성

### 5.1 Service 구성

애플리케이션별 접근 방식에 따라 Service Type과 Port를 values에서 관리했다.

LoadBalancer Type을 사용하는 경우 AWS Load Balancer 관련 Annotation을 적용할 수 있도록 Template을 구성했다.

```yaml
{{- if eq .Values.service.type "LoadBalancer" }}
{{- range $key, $val := .Values.service.annotations }}
{{ $key }}: "{{ $val }}"
{{- end }}
{{- end }}
```

이를 통해 동일한 Service Template에서 ClusterIP 및 LoadBalancer 설정을 관리했다.

### 5.2 Ingress 구성

외부 접근이 필요한 애플리케이션에만 Ingress를 생성할 수 있도록 구성했다.

```yaml
{{- if .Values.ingress.enabled -}}
apiVersion: networking.k8s.io/v1
kind: Ingress
```

Ingress Class, Host, Path 및 Annotation은 values에서 관리했다.

AWS Load Balancer Controller와 연동하여 다음과 같은 ALB 관련 설정을 적용했다.

- ALB Ingress Group
- Target Type
- Health Check
- Listener 및 HTTPS 설정

Ingress Group을 이용하여 여러 애플리케이션이 하나의 ALB를 공유할 수 있도록 구성했다.

AWS Load Balancer 연동 및 운영 경험은 [EKS Networking](../eks/networking.md) 문서에서 설명한다.

## 6. Volume 및 Sidecar 구성

### 6.1 Volume Mount

서비스 로그, 공통 파일 및 애플리케이션별 추가 데이터 경로를 관리하기 위해 Volume과 Volume Mount 설정을 values에서 관리했다.

기본 Volume Mount 외에도 애플리케이션별 추가 경로를 지정할 수 있도록 Template을 확장했다.

```yaml
{{- if or .Values.volumeMounts .Values.extraVolumeMounts1 .Values.extraVolumeMounts2 .Values.extraVolumeMounts3 }}
volumeMounts:
  {{- if .Values.volumeMounts }}
  {{- toYaml .Values.volumeMounts | nindent 12 }}
  {{- end }}
  {{- if .Values.extraVolumeMounts1 }}
  {{- toYaml .Values.extraVolumeMounts1 | nindent 12 }}
  {{- end }}
  {{- if .Values.extraVolumeMounts2 }}
  {{- toYaml .Values.extraVolumeMounts2 | nindent 12 }}
  {{- end }}
  {{- if .Values.extraVolumeMounts3 }}
  {{- toYaml .Values.extraVolumeMounts3 | nindent 12 }}
  {{- end }}
{{- end }}
```

서비스 로그 저장 방식이 변경되었을 때도 애플리케이션별 Volume 설정을 변경하여 hostPath 기반 로그 저장 구조를 적용했다.

스토리지 구성 변경 배경은 [EKS Storage 구성 및 운영](../eks/storage.md) 문서에서 설명한다.

### 6.2 Sidecar Container

애플리케이션 외에 별도의 컨테이너 실행이 필요한 경우 Sidecar를 추가할 수 있도록 구성했다.

```yaml
{{- if .Values.sidecar.enabled }}
- name: {{ .Values.sidecar.name }}
  image: {{ .Values.sidecar.image }}
  imagePullPolicy: {{ .Values.sidecar.imagePullPolicy }}
```

Sidecar별 이미지, 실행 명령, Resource 및 Volume Mount 설정을 values에서 관리했다.

추가 Sidecar 설정과 Fluent Bit 설정 및 Lua Script를 위한 ConfigMap Template도 구성했다.

## 7. 애플리케이션 설정 및 AWS 접근 권한

### 7.1 ConfigMap 및 환경 변수

애플리케이션 설정을 컨테이너 이미지와 분리하여 관리하기 위해 ConfigMap과 환경 변수를 활용했다.

ConfigMap의 데이터는 values에 정의하고, Template에서 반복문을 이용하여 생성하도록 구성했다.

```yaml
data:
  {{- range $key, $value := .Values.configMap.data }}
  {{ $key }}: {{ $value | quote }}
  {{- end }}
```

Deployment에서는 env 및 envFrom 설정을 이용하여 애플리케이션 실행 환경에 필요한 값을 전달했다.

### 7.2 ServiceAccount

애플리케이션에서 사용할 ServiceAccount를 values에서 지정하고, 필요한 경우 Chart에서 ServiceAccount를 생성할 수 있도록 구성했다.

ServiceAccount의 생성 여부, 이름 및 Annotation을 관리하여 AWS IAM Role 연동에 활용했다.

AWS 접근 권한 및 Secret 관리 구성은 [EKS Security](../eks/security.md) 문서에서 설명한다.

### 7.3 Secret 변경 반영

AWS Secrets Manager 및 External Secrets Operator를 통해 관리되는 Secret을 애플리케이션에서 참조하도록 구성했다.

Secret 변경 시 애플리케이션에 변경 사항을 반영하기 위해 Reloader 관련 Annotation을 Helm values에서 관리했다.

## 8. 모니터링 연동

애플리케이션의 메트릭을 Prometheus에서 수집할 수 있도록 ServiceMonitor Template을 구성했다.

애플리케이션별 메트릭 수집에 필요한 설정을 values에서 관리했다.

| 구분 | 설정 |
|---|---|
| 메트릭 수집 대상 | Service Label |
| 수집 Namespace | namespaceSelector |
| 수집 Port | Service Port Name |
| 수집 경로 | Metrics Path |
| 수집 주기 | Interval |

ServiceMonitor를 Application Chart에 포함하여 애플리케이션 배포 설정과 메트릭 수집 설정을 함께 관리했다.

## 9. 배포 검증 및 GitOps 연동

작성한 Helm Chart는 초기에는 `helm install`을 이용하여 직접 배포하고 정상 동작 여부를 확인했다.

배포 검증을 마친 Chart는 Git 저장소에서 관리하고 Argo CD에 등록하여 GitOps 방식으로 운영했다.

```mermaid
flowchart LR
    A[Helm Chart] --> B[배포 검증]
    B --> C[Git Repository]
    C --> D[Argo CD]
    D --> E[Amazon EKS]
```

일부 리소스는 Argo CD Sync Wave Annotation을 적용하여 배포 순서를 관리했다.

| 리소스 | Sync Wave |
|---|---|
| ConfigMap | 0 |
| Service | 1 |
| Deployment | 10 |

애플리케이션 이미지 변경, 설정 변경 및 배포 상태 관리는 Git 저장소와 Argo CD를 이용하여 수행했다.

CI/CD 파이프라인 및 Argo CD 운영 구성은 별도의 상세 문서에서 설명한다.

## 10. 주요 구현 내용

- 애플리케이션별 Helm Chart 직접 작성 및 운영
- 기본 배포 설정과 이미지 Tag 변경 설정 분리
- 공통 Helper Template을 이용한 리소스 이름 및 Label 관리
- Health Check, Lifecycle 및 Resource 설정 관리
- HPA 활성화 여부에 따른 Replica 설정 분리
- Node Affinity 및 Toleration 기반 Workload Scheduling
- Service 및 Ingress 기반 AWS Load Balancer 연동
- Volume Mount 및 Sidecar Container 설정 관리
- ServiceAccount 및 Secret 변경 반영 설정
- ServiceMonitor 기반 Prometheus 메트릭 수집 연동
- Argo CD Sync Wave 및 GitOps 기반 배포 관리

## 11. 소스 코드

Application별 Helm Chart와 플랫폼 구성에 사용한 Helm Chart는 소스 코드 영역에서 관리한다.