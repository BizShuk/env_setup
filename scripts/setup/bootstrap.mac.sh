#!/usr/bin/env bash
set -euo pipefail

# ============================================================================
# bootstrap.mac.sh — macOS full bootstrap orchestrator
# ============================================================================
# Sequentially runs the modular macOS setup steps:
#   1. Dotfiles (dotfiles.sh)
#   2. Package manager (brew.sh: includes curl, wget, jq via Brewfile)
#   3. Go toolchain (go.sh)
#   4. uv Python toolchain (uv.sh)
#
# Individual steps can also be executed directly or via pnpm install:*
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../settings.sh"
# shellcheck source=../_lib_bash_plugin.sh
source "${SCRIPT_DIR}/../_lib_bash_plugin.sh"
# shellcheck source=../_lib_brew.sh
source "${SCRIPT_DIR}/../_lib_brew.sh"

require_os mac

"${SCRIPT_DIR}/_agenda.sh" mac-bootstrap "$@" || exit 0

# 1. Dotfiles environment
"${SCRIPT_DIR}/dotfiles.sh"

# 2. Package manager (installs curl, wget, jq via Brewfile)
"${SCRIPT_DIR}/brew.sh"

# Refresh Homebrew PATH and CA env for subsequent steps in this subshell
ensure_brew_in_path

# Homebrew curl is keg-only; expose it in ~/.bash_plugin
if brew list --versions curl >/dev/null 2>&1; then
    update_bash_plugin_block "curl" \
        '/^# \[curl\]$/d' \
        '/^export PATH=.*\/curl\/bin/d' <<EOF
export PATH="\${PATH}:$(brew --prefix curl)/bin"
EOF
fi

# 3. Toolchains
"${SCRIPT_DIR}/go.sh"
"${SCRIPT_DIR}/uv.sh"

echo "macOS bootstrap complete."
if command -v terminal-notifier >/dev/null 2>&1; then
    echo "Reminder: enable macOS Notifications for terminal-notifier in System Settings -> Notifications."
fi
