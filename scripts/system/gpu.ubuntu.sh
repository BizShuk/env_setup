#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os ubuntu "gpu.ubuntu.sh"

echo "顯示卡 (GPU)"

found=0
if command -v nvidia-smi >/dev/null 2>&1; then
    smi_out=$(nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader,nounits 2>/dev/null || true)
    if [ -n "$smi_out" ]; then
        while IFS=',' read -r name mem driver; do
            name_clean=$(echo "$name" | xargs)
            mem_clean=$(echo "$mem" | xargs)
            driver_clean=$(echo "$driver" | xargs)
            echo "- GPU Model: ${name_clean}"
            echo "- VRAM: ${mem_clean} MiB"
            echo "- Driver: ${driver_clean}"
            found=1
        done <<< "$smi_out"
    fi
fi

if [ "$found" -eq 0 ] && command -v lspci >/dev/null 2>&1; then
    while read -r line; do
        [ -z "$line" ] && continue
        gpu_desc=$(echo "$line" | cut -d: -f3- | sed 's/^[[:space:]]*//')
        echo "- GPU Model: ${gpu_desc}"
        found=1
    done < <(lspci 2>/dev/null | grep -E "(VGA compatible controller|3D controller|Display controller)" || true)
fi

if [ "$found" -eq 0 ]; then
    echo "- GPU Model: unknown"
fi
