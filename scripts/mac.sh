#!/usr/bin/env bash
set -euo pipefail

# ============================================================================
# mac.sh — macOS full bootstrap orchestrator
# ============================================================================
# Sequentially runs the modular macOS setup steps:
#   1. Dotfiles (bash_env_setup.sh)
#   2. Package manager (brew.mac.sh)
#   3. Basic utilities (basic.mac.sh: curl, wget, jq)
#   4. Go toolchain (go.sh)
#   5. uv Python toolchain (uv.sh)
#
# Individual steps can also be executed directly or via pnpm install:*
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/settings.sh"
# shellcheck source=./_lib_brew.sh
source "${SCRIPT_DIR}/_lib_brew.sh"

if [ "$(uname -s)" != "Darwin" ]; then
    echo "Notice: mac.sh is intended for macOS only (current: $(uname -s)). Skipping."
    exit 0
fi

"${SCRIPT_DIR}/install_agenda.sh" mac-bootstrap "$@" || exit 0

# 1. Dotfiles environment
"${SCRIPT_DIR}/bash_env_setup.sh"

# 2. Package manager
"${SCRIPT_DIR}/brew.mac.sh"

# Refresh Homebrew PATH and CA env for subsequent steps in this subshell
ensure_brew_in_path

# 3. Basic utilities (curl, wget, jq)
"${SCRIPT_DIR}/basic.mac.sh"

# 4. Toolchains
"${SCRIPT_DIR}/go.sh"
"${SCRIPT_DIR}/uv.sh"

echo "macOS bootstrap complete."
if command -v terminal-notifier >/dev/null 2>&1; then
    echo "Reminder: enable macOS Notifications for terminal-notifier in System Settings -> Notifications."
fi
