  # Autoscaler 상태를 ConfigMap으로 기록할지 여부 → 클러스터 상태 대시보드나 감시 도구에 활용 가능
  write-status-configmap: true

  # 상태를 저장할 ConfigMap 이름 , write-status-configmap과 함께 써야 효과 있음
  status-config-map-name: cluster-autoscaler-status

  # 여러 Autoscaler 인스턴스가 있을 때 리더 선출을 위한 기능 , HA 구성 시 필수! true 권장
  leader-elect: true

  # 리더 선출 시 사용되는 리소스 종류 , endpoints가 기본값이고, leases도 가능 (속도 빠름)
  # leader-elect-resource-lock: endpoints

  # 노드에 local storage (emptyDir 등) 있는 파드는 evict하지 않음 → scale-down 대상에서 제외됨
  skip-nodes-with-local-storage: false

  # 어떤 노드 그룹을 스케일업할지 결정하는 알고리즘 random: 랜덤, least-waste: 자원 낭비 최소, most-pods: 최대 파드 수, priority: 우선순위 기반
  expander: least-waste

  # 스케일 다운을 켤지 여부
  scale-down-enabled: true

  # 비슷한 노드 그룹 간 workload 균형 분산
  balance-similar-node-groups: true

  # 노드 그룹별 최소 유지할 노드 수(EKS nodegroup이 더 우선시 됨)
  # min-replica-count: 0

  # 노드의 평균 리소스 사용률이 이 수치보다 낮으면 scale-down 후보 , 0.5 = 50% 미만이면 축소 고려
  scale-down-utilization-threshold: 0.4

  # non-empty 노드를 몇 개까지 동시에 scale-down 시도할지 .. 큰 클러스터에서 동시에 여러 노드 축소할 수 있게 함
  # scale-down-non-empty-candidates-count: 30
  
  # 새 노드 프로비저닝에 허용되는 최대 시간 , 너무 오래 걸리면 실패로 간주하고 롤백
  max-node-provision-time: 15m0s

  # 스케일링 판단 주기 기본 10초, 너무 짧으면 CPU 낭비, 너무 길면 반응 늦음
  scan-interval: 10s

  # 새로 추가된 노드는 10분 동안 scale-down 대상 제외 , 안정성 확보용
  # scale-down-delay-after-add: 10m
  
  # 파드 삭제 직후의 scale-down 딜레이 , 0s면 바로 반응
  scale-down-delay-after-delete: 1m

  # scale-down 실패 후 재시도까지 대기 시간
  scale-down-delay-after-failure: 3m

  # 자원 사용률 낮은 노드를 얼마나 오래 기다린 후 제거할지 , default 10분
  scale-down-unneeded-time: 10m

  # 노드 삭제 명령 내리고 몇 분 안에 완료 안 되면 타임아웃
  # node-deletion-delay-timeout: 2m

  # 여러 노드 삭제할 때 batch interval , 기본은 0 (즉시 처리)
  # node-deletion-batcher-interval: 0s

  # kube-system 파드가 있는 노드는 scale-down 제외
  skip-nodes-with-system-pods: true

  # 노드 간 밸런싱 시 무시할 라벨들 , 예: AZ 라벨이나 custom 역할라벨을 무시하고 밸런싱 하도록 설정
  # balancing-ignore-label_1: first-label-to-ignore
  # balancing-ignore-label_2: second-label-to-ignore

