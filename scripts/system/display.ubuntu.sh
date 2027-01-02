#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os ubuntu "display.ubuntu.sh"

echo "顯示器 (Display)"

found=0
if command -v xrandr >/dev/null 2>&1; then
    while read -r name status rest; do
        if [ "$status" = "connected" ]; then
            res=$(echo "$rest" | grep -oE "[0-9]+x[0-9]+\+[0-9]+\+[0-9]+" | head -n 1 || echo "")
            if [ -z "$res" ]; then
                res=$(echo "$rest" | grep -oE "[0-9]+x[0-9]+" | head -n 1 || echo "unknown")
            fi
            echo "- Display: ${name}"
            echo "    Resolution: ${res}"
            echo "    Connection: ${name}"
            found=1
        fi
    done < <(xrandr --current 2>/dev/null | grep -w "connected" || true)
fi

if [ "$found" -eq 0 ] && [ -d /sys/class/drm ]; then
    for connector in /sys/class/drm/card*-*; do
        if [ -f "${connector}/status" ] && grep -q "^connected" "${connector}/status" 2>/dev/null; then
            c_name=$(basename "${connector}" | sed 's/^card[0-9]*-//')
            res="unknown"
            if [ -f "${connector}/modes" ]; then
                res=$(head -n 1 "${connector}/modes" || echo "unknown")
            fi
            echo "- Display: ${c_name}"
            echo "    Resolution: ${res}"
            echo "    Connection: ${c_name}"
            found=1
        fi
    done
fi

if [ "$found" -eq 0 ] && command -v xdpyinfo >/dev/null 2>&1; then
    res=$(xdpyinfo 2>/dev/null | awk '/dimensions:/ {print $2}' || true)
    if [ -n "$res" ]; then
        echo "- Display: Default Screen"
        echo "    Resolution: ${res}"
        echo "    Connection: X11"
        found=1
    fi
fi

if [ "$found" -eq 0 ]; then
    echo "未偵測到顯示器 (No displays detected)"
fi
