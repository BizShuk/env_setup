#!/usr/bin/env bash
set -euo pipefail

# ============================================================================
# setup.ubuntu.sh -> bootstrap.ubuntu.sh — Ubuntu full bootstrap orchestrator
# ============================================================================
# Sequentially runs the modular Ubuntu setup steps:
#   1. Apt packages (apt.sh)
#   2. Locale configuration (locale.sh)
#   3. Timezone configuration (timezone.sh)
#   4. User setup (user.sh)
#   5. uv Python toolchain (uv.sh)
#
# Individual steps can also be executed directly or via pnpm install:*
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../settings.sh"

require_os ubuntu

"${SCRIPT_DIR}/_agenda.sh" ubuntu-bootstrap "$@" || exit 0

"${SCRIPT_DIR}/apt.sh"
"${SCRIPT_DIR}/locale.sh"
"${SCRIPT_DIR}/timezone.sh"
"${SCRIPT_DIR}/user.sh"
"${SCRIPT_DIR}/uv.sh"

echo "Ubuntu bootstrap complete."
