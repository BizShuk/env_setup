#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os mac "disk.mac.sh"

echo "磁碟儲存 (Disk Storage)"

if df_root=$(df -h / 2>/dev/null | tail -n 1); then
    # shellcheck disable=SC2086
    set -- $df_root
    if [ $# -ge 5 ]; then
        echo "- Root Partition: $2 (Used: $3, Free: $4, Usage: $5)"
    fi
fi

echo ""
echo "掛載點 (Mount Points):"
df -h | awk 'NR==1 || ($1 !~ /^(devfs|map)/)'
echo ""
echo "磁碟清單 (Disks):"
if command -v diskutil >/dev/null 2>&1; then
    diskutil list physical 2>/dev/null || diskutil list
fi
