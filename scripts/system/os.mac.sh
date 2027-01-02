#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os mac "os.mac.sh"

echo "系統概況 (System Overview)"

now_str=$(date "+%Y-%m-%d %H:%M:%S %z")
kernel_info=$(uname -mrs 2>/dev/null || uname -a)
host_name=$(hostname 2>/dev/null || echo "unknown")
uptime_info=$(uptime 2>/dev/null | sed 's/^[[:space:]]*//' || echo "unknown")

product_name=$(sw_vers -productName 2>/dev/null || echo "macOS")
product_version=$(sw_vers -productVersion 2>/dev/null || echo "unknown")
build_version=$(sw_vers -buildVersion 2>/dev/null || echo "")
arch=$(uname -m)

os_desc="${product_name} ${product_version} (${arch})"
if [ -n "$build_version" ]; then
    os_desc="${os_desc} [Build ${build_version}]"
fi

echo "- OS: ${os_desc}"
echo "- Kernel: ${kernel_info}"
echo "- Hostname: ${host_name}"
echo "- Uptime: ${uptime_info}"
echo "- Date: ${now_str}"
