#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os ubuntu "input.ubuntu.sh"

echo "輸入裝置 (Input Devices)"
count=0

if [ -f /proc/bus/input/devices ]; then
    while read -r line; do
        [ -z "$line" ] && continue
        name=$(echo "$line" | sed 's/^N: Name=//' | tr -d '"')
        if echo "$name" | grep -iE "(keyboard|mouse|touchpad|trackpoint|pen|tablet)" >/dev/null 2>&1; then
            echo "- ${name}"
            count=$(( count + 1 ))
        fi
    done < <(grep "^N: Name=" /proc/bus/input/devices || true)
fi

if [ "$count" -eq 0 ] && command -v xinput >/dev/null 2>&1; then
    while read -r line; do
        [ -z "$line" ] && continue
        dev=$(echo "$line" | sed 's/^[[:space:]]*[↳⎜][[:space:]]*//' | awk -F'id=' '{print $1}' | sed 's/[[:space:]]*$//')
        if [ -n "$dev" ]; then
            echo "- ${dev}"
            count=$(( count + 1 ))
        fi
    done < <(xinput list --short 2>/dev/null | grep "slave  pointer\|slave  keyboard" || true)
fi

if [ "$count" -eq 0 ]; then
    echo "未偵測到輸入裝置 (No input devices detected)"
fi
