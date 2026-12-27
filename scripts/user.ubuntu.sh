#!/usr/bin/env bash
set -euo pipefail

# ============================================================================
# user.ubuntu.sh — Add user and group on Ubuntu if not present
# ============================================================================

source "$(dirname "$0")/settings.sh"

if [ "$(uname -s)" != "Linux" ]; then
    echo "Notice: user.ubuntu.sh is intended for Ubuntu/Linux only (current: $(uname -s)). Skipping."
    exit 0
fi

if ! id -u "$user" &>/dev/null; then
    sudo useradd "$user" -m -s /bin/bash
    sudo passwd "$user"
fi

if ! getent group "$user" &>/dev/null; then
    sudo groupadd "$user"
fi
