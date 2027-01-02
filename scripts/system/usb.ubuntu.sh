#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os ubuntu "usb.ubuntu.sh"

echo "USB 裝置 (USB Devices)"

count=0
if command -v lsusb >/dev/null 2>&1; then
    while read -r line; do
        [ -z "$line" ] && continue
        dev_desc=$(echo "$line" | sed -E 's/^Bus [0-9]+ Device [0-9]+: ID [0-9a-fA-F:]+[[:space:]]*//')
        if [ -n "$dev_desc" ]; then
            echo "- ${dev_desc}"
            count=$(( count + 1 ))
        fi
    done < <(lsusb 2>/dev/null || true)
fi

if [ "$count" -eq 0 ]; then
    echo "未偵測到 USB 裝置 (No USB devices detected)"
fi
