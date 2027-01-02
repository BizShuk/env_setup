#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os ubuntu "memory.ubuntu.sh"

echo "記憶體 (Memory)"

if [ -f /proc/meminfo ]; then
    mem_total_kb=$(awk '/MemTotal:/ {print $2}' /proc/meminfo || echo "0")
    mem_free_kb=$(awk '/MemFree:/ {print $2}' /proc/meminfo || echo "0")
    mem_avail_kb=$(awk '/MemAvailable:/ {print $2}' /proc/meminfo || echo "0")
    swap_total_kb=$(awk '/SwapTotal:/ {print $2}' /proc/meminfo || echo "0")
    swap_free_kb=$(awk '/SwapFree:/ {print $2}' /proc/meminfo || echo "0")

    total_gb=$(awk "BEGIN {printf \"%.1f\", ${mem_total_kb} / 1048576}")
    if [ "$mem_avail_kb" -gt 0 ] 2>/dev/null; then
        avail_kb=$mem_avail_kb
    else
        avail_kb=$mem_free_kb
    fi
    free_gb=$(awk "BEGIN {printf \"%.1f\", ${avail_kb} / 1048576}")
    used_kb=$(( mem_total_kb - avail_kb ))
    used_gb=$(awk "BEGIN {printf \"%.1f\", ${used_kb} / 1048576}")

    if [ "$mem_total_kb" -gt 0 ]; then
        used_pct=$(awk "BEGIN {printf \"%.0f\", (${used_kb} / ${mem_total_kb}) * 100}")
        free_pct=$(( 100 - used_pct ))
    else
        used_pct=0
        free_pct=0
    fi

    echo "- Total RAM: ${total_gb} GB"
    echo "- Used RAM: ${used_gb} GB (${used_pct}%)"
    echo "- Free RAM: ${free_gb} GB (${free_pct}%)"

    if [ "$swap_total_kb" -gt 0 ]; then
        swap_used_kb=$(( swap_total_kb - swap_free_kb ))
        swap_total_mb=$(( swap_total_kb / 1024 ))
        swap_used_mb=$(( swap_used_kb / 1024 ))
        echo "- Swap: total = ${swap_total_mb} MB, used = ${swap_used_mb} MB"
    fi
elif command -v free >/dev/null 2>&1; then
    free -h
else
    echo "Unable to determine memory statistics."
fi
