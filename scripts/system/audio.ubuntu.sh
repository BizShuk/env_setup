#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os ubuntu "audio.ubuntu.sh"

echo "音訊裝置 (Audio Devices)"

found=0
if command -v aplay >/dev/null 2>&1; then
    while read -r line; do
        [ -z "$line" ] && continue
        desc=$(echo "$line" | cut -d: -f2- | awk -F'\\[' '{print $1}' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        if [ -n "$desc" ]; then
            echo "- Output: ${desc}"
            found=1
        fi
    done < <(aplay -l 2>/dev/null | grep "^card " || true)
fi

if command -v arecord >/dev/null 2>&1; then
    while read -r line; do
        [ -z "$line" ] && continue
        desc=$(echo "$line" | cut -d: -f2- | awk -F'\\[' '{print $1}' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        if [ -n "$desc" ]; then
            echo "- Input: ${desc}"
            found=1
        fi
    done < <(arecord -l 2>/dev/null | grep "^card " || true)
fi

if [ "$found" -eq 0 ] && command -v pactl >/dev/null 2>&1; then
    while read -r desc; do
        [ -z "$desc" ] && continue
        echo "- Output: ${desc}"
        found=1
    done < <(pactl list sinks 2>/dev/null | awk -F': ' '/Description:/ {print $2}' || true)

    while read -r desc; do
        [ -z "$desc" ] && continue
        echo "- Input: ${desc}"
        found=1
    done < <(pactl list sources 2>/dev/null | awk -F': ' '/Description:/ {print $2}' || true)
fi

if [ "$found" -eq 0 ]; then
    echo "未偵測到音訊裝置 (No audio devices detected)"
fi
