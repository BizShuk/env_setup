#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os mac "input.mac.sh"

echo "輸入裝置 (Input Devices)"
count=0

while read -r name; do
    [ -z "$name" ] && continue
    echo "- ${name} (Built-in)"
    count=$(( count + 1 ))
done < <(ioreg -r -c AppleMultitouchDevice -d 1 2>/dev/null | awk -F'"' '/"Product" =/ {print $4}' | sort -u)

bt_out=$(system_profiler SPBluetoothDataType 2>/dev/null || true)
if [ -n "$bt_out" ]; then
    while read -r bt_dev; do
        [ -z "$bt_dev" ] && continue
        echo "- ${bt_dev} (Bluetooth)"
        count=$(( count + 1 ))
    done < <(echo "$bt_out" | awk '
    /Connected:/ { in_connected = 1; next }
    /Not Connected:/ { in_connected = 0 }
    in_connected {
        if ($0 ~ /^[[:space:]]{10}[A-Za-z0-9]/) {
            dev = $0
            sub(/^[[:space:]]*/, "", dev)
            sub(/:$/, "", dev)
        }
        if ($0 ~ /Minor Type:.*(Keyboard|Mouse|Trackpad|Peripheral)/) {
            if (dev != "") print dev
            dev = ""
        }
    }')
fi

usb_out=$(system_profiler SPUSBDataType 2>/dev/null || true)
if [ -n "$usb_out" ]; then
    while read -r usb_dev; do
        [ -z "$usb_dev" ] && continue
        if echo "$usb_dev" | grep -iE "(Keyboard|Mouse|Trackpad|Touchpad|HID|Receiver)" >/dev/null 2>&1; then
            echo "- ${usb_dev} (USB)"
            count=$(( count + 1 ))
        fi
    done < <(echo "$usb_out" | awk '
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
    input_out=$(system_profiler SPInputDataType 2>/dev/null || true)
    if [ -n "$input_out" ]; then
        while read -r dev; do
            [ -z "$dev" ] && continue
            echo "- ${dev}"
            count=$(( count + 1 ))
        done < <(echo "$input_out" | awk '
        NF > 0 {
            if ($0 ~ /Product ID:/) {
                sub(/:$/, "", prev)
                sub(/^[[:space:]]*/, "", prev)
                if (prev != "") print prev
            }
            prev = $0
        }')
    fi
fi

if [ "$count" -eq 0 ]; then
    echo "未偵測到輸入裝置 (No input devices detected)"
fi
