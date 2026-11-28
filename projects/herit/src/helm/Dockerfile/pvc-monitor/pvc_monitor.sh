#!/bin/bash
set -euo pipefail

NAMESPACES=("jenkins" "observability" "monitoring")
THRESHOLD=70
#SLACK_WEBHOOK_URL="<SLACK_WEBHOOK_URL>nY"
SLACK_WEBHOOK_URL="${SLACK_WEBHOOK_URL:?Environment variable SLACK_WEBHOOK_URL is required}"

MODE="${1:-daily}"
NOW=$(date '+%Y-%m-%d %H:%M:%S')

#############################################
# GiB 변환 함수
#############################################
to_gib() {
  local kib="$1"
  awk -v kib="$kib" 'BEGIN {printf "%.1fGi", kib/1024/1024}'
}

#############################################
# PVC 사용량 체크 함수
#############################################
check_pvc_usage() {
  local ns="$1"
  local pvc="$2"

  # Pod 찾기
  pod=$(kubectl get pod -n "$ns" -o json \
    | jq -r --arg pvc "$pvc" '
        .items[]
        | select(.spec.volumes[]?.persistentVolumeClaim?.claimName == $pvc)
        | .metadata.name
      ' | head -n1)

  [[ -z "$pod" ]] && return 0

  # Volume 이름 찾기
  vol_name=$(kubectl get pod "$pod" -n "$ns" -o json \
    | jq -r --arg pvc "$pvc" '
        .spec.volumes[]
        | select(.persistentVolumeClaim?.claimName == $pvc)
        | .name
      ')

  [[ -z "$vol_name" ]] && return 0

  # mountPath 찾기
  mnt=$(kubectl get pod "$pod" -n "$ns" -o json \
    | jq -r --arg v "$vol_name" '
        .spec.containers[].volumeMounts[]
        | select(.name == $v)
        | .mountPath
      ' | head -n1)

  [[ -z "$mnt" ]] && return 0

  # PVC를 mount한 컨테이너 찾기
  container=$(kubectl get pod "$pod" -n "$ns" -o json \
    | jq -r --arg v "$vol_name" '
        .spec.containers[]
        | select(.volumeMounts[]?.name == $v)
        | .name
      ' | head -n1)

  [[ -z "$container" ]] && return 0

  # df 수행
  df_line=$(kubectl exec -n "$ns" "$pod" -c "$container" -- sh -c "df -P \"$mnt\"" 2>/dev/null | tail -1)
  [[ -z "$df_line" ]] && return 0

  # format 1: 일반 Linux df
  if echo "$df_line" | grep -q '[0-9]%'; then
    read -r fs size used avail usep mount <<< "$df_line"
    usep="${usep%\%}"

  # format 2: BusyBox df
  else
    read -r fs capacity used avail mount <<< "$df_line"

    size_k=$(numfmt --from=auto "$capacity" 2>/dev/null || echo 1)
    used_k=$(numfmt --from=auto "$used" 2>/dev/null || echo 0)

    size=$size_k
    used=$used_k
    avail=$((size_k - used_k))
    usep=$((used_k * 100 / size_k))
  fi

  size_g=$(to_gib "$size")
  used_g=$(to_gib "$used")

  echo "$pod $mnt $size_g $used_g $usep"
}

#############################################
# Slack 메시지 전송
#############################################
send_slack() {
  local text="$1"

  # 중요! jq 제거! raw newline 유지!
  payload=$(printf '{"text": "%s"}' "$text")

  curl -s -X POST -H 'Content-type: application/json' \
    --data "$payload" \
    "$SLACK_WEBHOOK_URL" >/dev/null
}

#############################################
# Daily Report
#############################################
run_daily() {
  local report="*PVC Daily Report — $NOW*"

  for ns in "${NAMESPACES[@]}"; do
    pvc_list=$(kubectl get pvc -n "$ns" -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}')

    while IFS= read -r pvc; do
      [[ -z "$pvc" ]] && continue
      
      read pod mnt size_g used_g usep <<< "$(check_pvc_usage "$ns" "$pvc")"

      report+="\n\n*PVC:* \`$pvc\`\n"
      report+="*Namespace:* \`$ns\`\n"
      report+="\`\`\`\n"
      report+="POD:    $pod\n"
      report+="MOUNT:  $mnt\n"
      report+="USE:    ${usep}%\n"
      report+="SIZE:   $used_g / $size_g\n"
      report+="\`\`\`"
    done <<< "$pvc_list"
  done

  send_slack "$report"
}


#############################################
# alert                                     #
#############################################

run_alert() {
  local alert_report=""
  
  for ns in "${NAMESPACES[@]}"; do
    pvc_list=$(kubectl get pvc -n "$ns" -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}')

    while IFS= read -r pvc; do
      [[ -z "$pvc" ]] && continue

      read pod mnt size_g used_g usep <<< "$(check_pvc_usage "$ns" "$pvc")"
      [[ -z "$usep" ]] && continue

      if (( usep >= THRESHOLD )); then
        alert_report+="\n*🔥 PVC Usage Alert*"
        alert_report+="\n*PVC:* \`$pvc\`"
        alert_report+="\n*Namespace:* \`$ns\`"
        alert_report+="\n\`\`\`"
        alert_report+="POD:    $pod\n"
        alert_report+="MOUNT:  $mnt\n"
        alert_report+="USE:    ${usep}%\n"
        alert_report+="SIZE:   $used_g / $size_g\n"
        alert_report+="\`\`\`"
      fi
    done <<< "$pvc_list"
  done

  if [[ -n "$alert_report" ]]; then
    send_slack "$alert_report"
  fi
}

#############################################
# main
#############################################
case "$MODE" in
  daily)
    run_daily
    ;;
  alert)
    run_alert
    ;;
  *)
    echo "Unknown mode"
    exit 1
    ;;
esac

