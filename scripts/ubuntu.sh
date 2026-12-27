#!/usr/bin/env bash
set -euo pipefail

# ============================================================================
# ubuntu.sh — Ubuntu full bootstrap orchestrator
# ============================================================================
# Sequentially runs the modular Ubuntu setup steps:
#   1. Apt packages (apt.ubuntu.sh)
#   2. Locale configuration (locale.ubuntu.sh)
#   3. Timezone configuration (timezone.ubuntu.sh)
#   4. User setup (user.ubuntu.sh)
#
# Individual steps can also be executed directly or via pnpm install:*
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/settings.sh"

if [ "$(uname -s)" != "Linux" ]; then
    echo "Notice: ubuntu.sh is intended for Ubuntu/Linux only (current: $(uname -s)). Skipping."
    exit 0
fi

"${SCRIPT_DIR}/install_agenda.sh" ubuntu-bootstrap "$@" || exit 0

"${SCRIPT_DIR}/apt.ubuntu.sh"
"${SCRIPT_DIR}/locale.ubuntu.sh"
"${SCRIPT_DIR}/timezone.ubuntu.sh"
"${SCRIPT_DIR}/user.ubuntu.sh"

echo "Ubuntu bootstrap complete."
