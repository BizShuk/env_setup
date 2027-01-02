#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os ubuntu "network.ubuntu.sh"

echo "正在偵測網絡介面... (Detecting network interfaces...)"
echo "--------------------------------------------------"
echo "作業系統 (OS): Linux"
count=0

if command -v ip >/dev/null 2>&1; then
    while read -r dev status ip mac; do
        [ -z "$dev" ] && continue
        if [ "$dev" = "lo" ]; then continue; fi

        case "$dev" in
            wl*) label="WiFi (${dev})" ;;
            eth*|en*) label="區域網路 (${dev})" ;;
            *) label="其他介面 (${dev})" ;;
        esac

        echo "${label}: ${ip:-No IPv4} (MAC: ${mac:-N/A}, Status: ${status})"
        count=$(( count + 1 ))
    done < <(ip -br addr show 2>/dev/null | while read -r iface state addrs; do
        if [ "$state" = "UP" ]; then
            ipv4=$(echo "$addrs" | tr ' ' '\n' | grep -v ':' | head -n 1 | cut -d/ -f1 || true)
            mac=$(ip link show "$iface" 2>/dev/null | awk '/link\/ether/ {print $2}' || true)
            echo "$iface" "$state" "${ipv4:-}" "${mac:-N/A}"
        fi
    done)
elif command -v ifconfig >/dev/null 2>&1; then
    while read -r dev ip; do
        mac=$(ifconfig "$dev" 2>/dev/null | awk '/ether|HWaddr/ {print $2}' || echo "N/A")
        echo "介面 (${dev}): ${ip} (MAC: ${mac})"
        count=$(( count + 1 ))
    done < <(ifconfig 2>/dev/null | awk '
    /^[a-z0-9]+:/ { iface = substr($1, 1, length($1)-1) }
    /inet / { if ($2 !~ /^127\./) print iface " " $2 }
    ')
fi

if [ "$count" -eq 0 ]; then
    echo "未發現作用中的網路介面 (No active network interfaces found)"
fi

echo "--------------------------------------------------"
