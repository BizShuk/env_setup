#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os mac "usb.mac.sh"

echo "USB 裝置 (USB Devices)"

profiler_out=$(system_profiler SPUSBDataType 2>/dev/null || true)
count=0

if [ -n "$profiler_out" ]; then
    while read -r dev; do
        [ -z "$dev" ] && continue
        echo "- ${dev}"
        count=$(( count + 1 ))
    done < <(echo "$profiler_out" | awk '
    NF > 0 {
        if ($0 ~ /Product ID:/) {
            sub(/:$/, "", prev)
            sub(/^[[:space:]]*/, "", prev)
            if (prev != "") print prev
        }
        prev = $0
    }')
fi

if [ "$count" -eq 0 ]; then
    echo "未偵測到外接 USB 裝置 (No external USB devices detected)"
fi
