#!/usr/bin/env bash
set -euo pipefail

# ============================================================================
# timezone.ubuntu.sh — Set timezone on Ubuntu to Asia/Taipei
# ============================================================================

source "$(dirname "$0")/settings.sh"

if [ "$(uname -s)" != "Linux" ]; then
    echo "Notice: timezone.ubuntu.sh is intended for Ubuntu/Linux only (current: $(uname -s)). Skipping."
    exit 0
fi

sudo cp /usr/share/zoneinfo/Asia/Taipei /etc/localtime
