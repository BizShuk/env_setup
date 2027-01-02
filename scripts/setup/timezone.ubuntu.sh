#!/usr/bin/env bash
set -euo pipefail

# ============================================================================
# timezone.ubuntu.sh — Set timezone on Ubuntu to Asia/Taipei
# ============================================================================

source "$(dirname "$0")/../settings.sh"

require_os ubuntu

sudo cp /usr/share/zoneinfo/Asia/Taipei /etc/localtime
