#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os mac "network.mac.sh"

echo "正在偵測網絡介面... (Detecting network interfaces...)"
echo "--------------------------------------------------"
echo "作業系統 (OS): macOS (Darwin)"
count=0
seen_devices=""

if command -v networksetup >/dev/null 2>&1; then
    while IFS="|" read -r port dev mac; do
        [ -z "$dev" ] && continue
        seen_devices="${seen_devices} ${dev}"
        ip=$(ipconfig getifaddr "$dev" 2>/dev/null || true)
        status=$(ifconfig "$dev" 2>/dev/null | awk '/status:/ {print $2}' || true)
        if [ -n "$ip" ] || [ "$status" = "active" ]; then
            mac_real=$(ifconfig "$dev" 2>/dev/null | awk '/ether / {print $2}' || true)
            mac_display="${mac_real:-${mac:-N/A}}"
            echo "${port} (${dev}): ${ip:-No IPv4} (MAC: ${mac_display}, Status: ${status:-inactive})"
            count=$(( count + 1 ))
        fi
    done < <(networksetup -listallhardwareports 2>/dev/null | awk '
    /Hardware Port:/ { sub(/Hardware Port:[[:space:]]*/, ""); port=$0 }
    /Device:/ { sub(/Device:[[:space:]]*/, ""); dev=$0 }
    /Ethernet Address:/ {
        sub(/Ethernet Address:[[:space:]]*/, ""); mac=$0
        print port "|" dev "|" mac
    }')
fi

while read -r line; do
    [ -z "$line" ] && continue
    dev=$(echo "$line" | awk '{print $1}')
    ip=$(echo "$line" | awk '{print $2}')
    case " ${seen_devices} " in
        *" ${dev} "*) continue ;;
    esac
    mac=$(ifconfig "$dev" 2>/dev/null | awk '/ether / {print $2}' || echo "N/A")
    status=$(ifconfig "$dev" 2>/dev/null | awk '/status:/ {print $2}' || echo "active")
    echo "其他介面 (${dev}): ${ip} (MAC: ${mac}, Status: ${status})"
    count=$(( count + 1 ))
done < <(ifconfig 2>/dev/null | awk '
/^[a-z0-9]+:/ { iface = substr($1, 1, length($1)-1) }
/inet / { if ($2 !~ /^127\./) print iface " " $2 }
')

if [ "$count" -eq 0 ]; then
    echo "未發現作用中的網路介面 (No active network interfaces found)"
fi

echo "--------------------------------------------------"
