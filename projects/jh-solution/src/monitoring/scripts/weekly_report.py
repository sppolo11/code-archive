import os
from datetime import datetime, timedelta

import requests


# ============================================================
# 환경변수
# ============================================================

PROMETHEUS_URL = os.environ["PROMETHEUS_URL"]
SLACK_WEBHOOK_URL = os.environ["SLACK_WEBHOOK_URL"]


# ============================================================
# Attention 기준값
# ============================================================

THRESHOLDS = {
    "cpu_p95": 80,
    "memory_p95": 80,
    "disk_warning": 80,
    "disk_critical": 90,
    "gpu_util_p95": 90,
    "gpu_vram_max": 80,
    "gpu_temp_max": 80,
}


# ============================================================
# Prometheus API
# ============================================================

def query_prometheus(promql: str):
    url = f"{PROMETHEUS_URL}/api/v1/query"

    response = requests.get(
        url,
        params={"query": promql},
        timeout=10,
    )

    response.raise_for_status()

    data = response.json()

    if data["status"] != "success":
        raise RuntimeError(
            f"Prometheus query failed: {data}"
        )

    return data["data"]["result"]


# ============================================================
# Host Metric
# ============================================================

def get_instance_values(promql: str):
    result = query_prometheus(promql)

    values = {}

    for item in result:
        instance = item["metric"]["instance"]
        value = float(item["value"][1])

        values[instance] = value

    return values


def host_range_stats(metric_expr: str):
    queries = {
        "avg": f"""
            avg_over_time(
                ({metric_expr})[7d:5m]
            )
        """,

        "p95": f"""
            quantile_over_time(
                0.95,
                ({metric_expr})[7d:5m]
            )
        """,

        "max": f"""
            max_over_time(
                ({metric_expr})[7d:5m]
            )
        """,
    }

    stats = {}

    for name, query in queries.items():
        stats[name] = get_instance_values(query)

    return stats


def get_cpu_stats():
    cpu_usage = """
    100 - (
        avg by (instance) (
            rate(
                node_cpu_seconds_total{
                    job="node-exporter",
                    mode="idle"
                }[5m]
            )
        ) * 100
    )
    """

    return host_range_stats(cpu_usage)


def get_memory_stats():
    memory_usage = """
    100 * (
        1 -
        (
            node_memory_MemAvailable_bytes{
                job="node-exporter"
            }
            /
            node_memory_MemTotal_bytes{
                job="node-exporter"
            }
        )
    )
    """

    return host_range_stats(memory_usage)


# ============================================================
# Disk Metric
# 실제 물리 파일시스템만 현재 상태 조회
# ============================================================

def get_disk_stats():
    """
    실제 물리 파일시스템(ext4/xfs/btrfs)의
    현재 사용률 / 사용량 / 총용량 조회
    """

    usage_query = """
    100 * (
        1 -
        (
            node_filesystem_avail_bytes{
                job="node-exporter",
                fstype=~"ext4|xfs|btrfs"
            }
            /
            node_filesystem_size_bytes{
                job="node-exporter",
                fstype=~"ext4|xfs|btrfs"
            }
        )
    )
    """

    size_query = """
    node_filesystem_size_bytes{
        job="node-exporter",
        fstype=~"ext4|xfs|btrfs"
    }
    """

    avail_query = """
    node_filesystem_avail_bytes{
        job="node-exporter",
        fstype=~"ext4|xfs|btrfs"
    }
    """

    usage_result = query_prometheus(usage_query)
    size_result = query_prometheus(size_query)
    avail_result = query_prometheus(avail_query)

    disks = {}

    # 사용률
    for item in usage_result:
        metric = item["metric"]

        instance = metric.get("instance", "unknown")
        mountpoint = metric.get("mountpoint", "unknown")
        device = metric.get("device", "unknown")

        key = (instance, mountpoint, device)

        disks.setdefault(key, {})
        disks[key]["usage_percent"] = float(
            item["value"][1]
        )

    # 총 용량
    for item in size_result:
        metric = item["metric"]

        instance = metric.get("instance", "unknown")
        mountpoint = metric.get("mountpoint", "unknown")
        device = metric.get("device", "unknown")

        key = (instance, mountpoint, device)

        disks.setdefault(key, {})
        disks[key]["size_bytes"] = float(
            item["value"][1]
        )

    # 사용 가능 용량
    for item in avail_result:
        metric = item["metric"]

        instance = metric.get("instance", "unknown")
        mountpoint = metric.get("mountpoint", "unknown")
        device = metric.get("device", "unknown")

        key = (instance, mountpoint, device)

        disks.setdefault(key, {})
        disks[key]["avail_bytes"] = float(
            item["value"][1]
        )

    return disks


# ============================================================
# GPU Metric
# ============================================================

def get_gpu_values(promql: str):
    result = query_prometheus(promql)

    values = {}

    for item in result:
        metric = item["metric"]

        instance = metric.get(
            "instance",
            "unknown",
        )

        gpu = metric.get(
            "gpu",
            "unknown",
        )

        value = float(
            item["value"][1]
        )

        values[(instance, gpu)] = value

    return values


def gpu_range_stats(
    metric_expr: str,
    include_p95=True,
):
    queries = {
        "avg": f"""
            avg_over_time(
                ({metric_expr})[7d:5m]
            )
        """,

        "max": f"""
            max_over_time(
                ({metric_expr})[7d:5m]
            )
        """,
    }

    if include_p95:
        queries["p95"] = f"""
            quantile_over_time(
                0.95,
                ({metric_expr})[7d:5m]
            )
        """

    stats = {}

    for name, query in queries.items():
        stats[name] = get_gpu_values(query)

    return stats


def get_gpu_util_stats():
    gpu_util = """
    DCGM_FI_DEV_GPU_UTIL{
        job="dcgm-exporter"
    }
    """

    return gpu_range_stats(
        gpu_util,
        include_p95=True,
    )


def get_gpu_vram_stats():
    vram_usage = """
    100 *
    (
        DCGM_FI_DEV_FB_USED{
            job="dcgm-exporter"
        }
        /
        (
            DCGM_FI_DEV_FB_USED{
                job="dcgm-exporter"
            }
            +
            DCGM_FI_DEV_FB_FREE{
                job="dcgm-exporter"
            }
        )
    )
    """

    return gpu_range_stats(
        vram_usage,
        include_p95=True,
    )


def get_gpu_temp_stats():
    gpu_temp = """
    DCGM_FI_DEV_GPU_TEMP{
        job="dcgm-exporter"
    }
    """

    return gpu_range_stats(
        gpu_temp,
        include_p95=False,
    )


def get_gpu_power_stats():
    gpu_power = """
    DCGM_FI_DEV_POWER_USAGE{
        job="dcgm-exporter"
    }
    """

    return gpu_range_stats(
        gpu_power,
        include_p95=False,
    )


# ============================================================
# Formatting
# ============================================================

def fmt(
    value,
    unit="%",
    digits=1,
):
    if value is None:
        return "N/A"

    return f"{value:.{digits}f}{unit}"


def fmt_bytes(value):
    """
    byte 값을 사람이 보기 좋은 GB/TB로 변환
    """

    if value is None:
        return "N/A"

    gb = value / (1024 ** 3)

    if gb >= 1024:
        tb = gb / 1024
        return f"{tb:.1f} TB"

    return f"{gb:.1f} GB"


# ============================================================
# Attention 생성
# ============================================================

def build_attention(
    cpu_stats,
    memory_stats,
    disk_stats,
    gpu_util_stats,
    gpu_vram_stats,
    gpu_temp_stats,
):
    attention = []

    # CPU
    for instance, value in cpu_stats["p95"].items():

        if value >= THRESHOLDS["cpu_p95"]:

            attention.append(
                f"🟠 {instance} "
                f"CPU P95 {value:.1f}% "
                f"(기준 {THRESHOLDS['cpu_p95']}%)"
            )

    # Memory
    for instance, value in memory_stats["p95"].items():

        if value >= THRESHOLDS["memory_p95"]:

            attention.append(
                f"🟠 {instance} "
                f"Memory P95 {value:.1f}% "
                f"(기준 {THRESHOLDS['memory_p95']}%)"
            )

    # Disk
    for key, disk in disk_stats.items():

        instance, mountpoint, device = key

        usage = disk.get("usage_percent")

        if usage is None:
            continue

        if usage >= THRESHOLDS["disk_critical"]:

            attention.append(
                f"🔴 {instance} "
                f"Disk {mountpoint} {usage:.1f}% "
                f"(Critical)"
            )

        elif usage >= THRESHOLDS["disk_warning"]:

            attention.append(
                f"🟡 {instance} "
                f"Disk {mountpoint} {usage:.1f}% "
                f"(Warning)"
            )

    # GPU Util
    for key, value in gpu_util_stats["p95"].items():

        if value >= THRESHOLDS["gpu_util_p95"]:

            instance, gpu = key

            attention.append(
                f"🟠 {instance} GPU {gpu} "
                f"Util P95 {value:.1f}% "
                f"(기준 {THRESHOLDS['gpu_util_p95']}%)"
            )

    # GPU VRAM
    for key, value in gpu_vram_stats["max"].items():

        if value >= THRESHOLDS["gpu_vram_max"]:

            instance, gpu = key

            attention.append(
                f"🔴 {instance} GPU {gpu} "
                f"VRAM MAX {value:.1f}% "
                f"(기준 {THRESHOLDS['gpu_vram_max']}%)"
            )

    # GPU Temperature
    for key, value in gpu_temp_stats["max"].items():

        if value >= THRESHOLDS["gpu_temp_max"]:

            instance, gpu = key

            attention.append(
                f"🔥 {instance} GPU {gpu} "
                f"Temp MAX {value:.1f}°C "
                f"(기준 {THRESHOLDS['gpu_temp_max']}°C)"
            )

    return attention


# ============================================================
# Slack Report 생성
# ============================================================

def build_weekly_report(
    cpu_stats,
    memory_stats,
    disk_stats,
    gpu_util_stats,
    gpu_vram_stats,
    gpu_temp_stats,
    gpu_power_stats,
):
    today = datetime.now()
    start_date = today - timedelta(days=7)

    lines = [
        "📊 *Weekly Infrastructure Report*",
        f"{start_date:%Y-%m-%d} ~ {today:%Y-%m-%d}",
        "",
    ]

    # ========================================================
    # 서버별 CPU / Memory / Disk
    # ========================================================

    instances = sorted(
        set(cpu_stats["avg"])
        | set(memory_stats["avg"])
    )

    for instance in instances:

        cpu_avg = cpu_stats["avg"].get(instance)
        cpu_p95 = cpu_stats["p95"].get(instance)
        cpu_max = cpu_stats["max"].get(instance)

        mem_avg = memory_stats["avg"].get(instance)
        mem_p95 = memory_stats["p95"].get(instance)
        mem_max = memory_stats["max"].get(instance)

        lines.append(
            f"🖥 *{instance}*"
        )

        lines.append(
            "CPU     "
            f"AVG {fmt(cpu_avg)} | "
            f"P95 {fmt(cpu_p95)} | "
            f"MAX {fmt(cpu_max)}"
        )

        lines.append(
            "Memory  "
            f"AVG {fmt(mem_avg)} | "
            f"P95 {fmt(mem_p95)} | "
            f"MAX {fmt(mem_max)}"
        )

        # ----------------------------------------------------
        # Disk
        # ----------------------------------------------------

        instance_disks = []

        for key, disk in disk_stats.items():
            disk_instance, mountpoint, device = key

            if disk_instance == instance:
                instance_disks.append(
                    (
                        mountpoint,
                        device,
                        disk,
                    )
                )

        if instance_disks:

            lines.append("💾 Disk")

            for (
                mountpoint,
                device,
                disk,
            ) in sorted(instance_disks):

                usage = disk.get(
                    "usage_percent"
                )

                size_bytes = disk.get(
                    "size_bytes"
                )

                avail_bytes = disk.get(
                    "avail_bytes"
                )

                used_bytes = None

                if (
                    size_bytes is not None
                    and avail_bytes is not None
                ):
                    used_bytes = (
                        size_bytes - avail_bytes
                    )

                lines.append(
                    f"{mountpoint}  "
                    f"{fmt(usage)} | "
                    f"{fmt_bytes(used_bytes)} / "
                    f"{fmt_bytes(size_bytes)}"
                )

        lines.append("")
        lines.append("")

    # ========================================================
    # GPU
    # ========================================================

    gpu_keys = sorted(
        set(gpu_util_stats["avg"])
        | set(gpu_vram_stats["avg"])
        | set(gpu_temp_stats["avg"])
        | set(gpu_power_stats["avg"])
    )

    for instance, gpu in gpu_keys:

        key = (
            instance,
            gpu,
        )

        util_avg = gpu_util_stats["avg"].get(key)
        util_p95 = gpu_util_stats["p95"].get(key)
        util_max = gpu_util_stats["max"].get(key)

        vram_avg = gpu_vram_stats["avg"].get(key)
        vram_p95 = gpu_vram_stats["p95"].get(key)
        vram_max = gpu_vram_stats["max"].get(key)

        temp_avg = gpu_temp_stats["avg"].get(key)
        temp_max = gpu_temp_stats["max"].get(key)

        power_avg = gpu_power_stats["avg"].get(key)
        power_max = gpu_power_stats["max"].get(key)

        lines.append(
            f"🎮 *{instance} / GPU {gpu}*"
        )

        lines.append(
            "Util    "
            f"AVG {fmt(util_avg)} | "
            f"P95 {fmt(util_p95)} | "
            f"MAX {fmt(util_max)}"
        )

        lines.append(
            "VRAM    "
            f"AVG {fmt(vram_avg)} | "
            f"P95 {fmt(vram_p95)} | "
            f"MAX {fmt(vram_max)}"
        )

        lines.append(
            "Temp    "
            f"AVG {fmt(temp_avg, '°C')} | "
            f"MAX {fmt(temp_max, '°C')}"
        )

        lines.append(
            "Power   "
            f"AVG {fmt(power_avg, 'W')} | "
            f"MAX {fmt(power_max, 'W')}"
        )

        lines.append("")
        lines.append("")

    # ========================================================
    # Attention
    # ========================================================

    attention = build_attention(
        cpu_stats,
        memory_stats,
        disk_stats,
        gpu_util_stats,
        gpu_vram_stats,
        gpu_temp_stats,
    )

    lines.append(
        "⚠️ *Attention*"
    )

    if attention:

        for message in attention:
            lines.append(
                f"• {message}"
            )

    else:

        lines.append(
            "✅ 임계치를 초과한 항목이 없습니다."
        )

    return "\n".join(lines)


# ============================================================
# Slack 전송
# ============================================================

def send_slack(message: str):

    response = requests.post(
        SLACK_WEBHOOK_URL,
        json={
            "text": message
        },
        timeout=10,
    )

    response.raise_for_status()


# ============================================================
# Main
# ============================================================

def main():

    print(
        "Collecting weekly metrics..."
    )

    # Host
    cpu_stats = get_cpu_stats()
    memory_stats = get_memory_stats()

    # Disk - 현재값
    disk_stats = get_disk_stats()

    # GPU
    gpu_util_stats = get_gpu_util_stats()
    gpu_vram_stats = get_gpu_vram_stats()
    gpu_temp_stats = get_gpu_temp_stats()
    gpu_power_stats = get_gpu_power_stats()

    # Report
    report = build_weekly_report(
        cpu_stats,
        memory_stats,
        disk_stats,
        gpu_util_stats,
        gpu_vram_stats,
        gpu_temp_stats,
        gpu_power_stats,
    )

    # 터미널 출력
    print()
    print(report)
    print()

    # Slack 전송
    send_slack(report)

    print(
        "Slack report sent successfully."
    )


if __name__ == "__main__":
    main()

