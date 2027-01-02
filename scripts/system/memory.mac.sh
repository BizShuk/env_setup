#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os mac "memory.mac.sh"

echo "記憶體 (Memory)"

total_bytes=$(sysctl -n hw.memsize 2>/dev/null || echo "0")
total_gb=$(( total_bytes / 1073741824 ))

vm_stat_out=$(vm_stat 2>/dev/null || true)
page_size=$(echo "$vm_stat_out" | awk '/page size of/ {print $8}' || echo "16384")
if [ -z "$page_size" ]; then page_size=16384; fi

free_pages=$(echo "$vm_stat_out" | awk '/Pages free:/ {print $3}' | tr -d '.' || echo "0")
spec_pages=$(echo "$vm_stat_out" | awk '/Pages speculative:/ {print $3}' | tr -d '.' || echo "0")

free_pages=${free_pages:-0}
spec_pages=${spec_pages:-0}

free_bytes=$(( (free_pages + spec_pages) * page_size ))
if [ "$free_bytes" -gt "$total_bytes" ]; then
    free_bytes=0
fi
used_bytes=$(( total_bytes - free_bytes ))

used_gb=$(awk "BEGIN {printf \"%.1f\", ${used_bytes} / 1073741824}")
free_gb=$(awk "BEGIN {printf \"%.1f\", ${free_bytes} / 1073741824}")

if [ "$total_bytes" -gt 0 ]; then
    used_pct=$(awk "BEGIN {printf \"%.0f\", (${used_bytes} / ${total_bytes}) * 100}")
    free_pct=$(( 100 - used_pct ))
else
    used_pct=0
    free_pct=0
fi

echo "- Total RAM: ${total_gb} GB"
echo "- Used RAM: ${used_gb} GB (${used_pct}%)"
echo "- Free RAM: ${free_gb} GB (${free_pct}%)"

swap_info=$(sysctl -n vm.swapusage 2>/dev/null || true)
if [ -n "$swap_info" ]; then
    echo "- Swap: ${swap_info}"
fi
