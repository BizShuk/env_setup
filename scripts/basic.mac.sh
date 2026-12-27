#!/usr/bin/env bash
set -euo pipefail

# ============================================================================
# basic.mac.sh — Install basic CLI tools (curl, wget, jq) on macOS
# ============================================================================

source "$(dirname "$0")/settings.sh"
# shellcheck source=./_lib_bash_plugin.sh
source "$(dirname "$0")/_lib_bash_plugin.sh"
# shellcheck source=./_lib_brew.sh
source "$(dirname "$0")/_lib_brew.sh"

if [ "$(uname -s)" != "Darwin" ]; then
    echo "Notice: basic.mac.sh is intended for macOS only (current: $(uname -s)). Skipping."
    exit 0
fi

ensure_brew_in_path
if ! command -v brew >/dev/null 2>&1; then
    echo "ERROR: Homebrew is required for basic.mac.sh. Run ./scripts/brew.mac.sh first." >&2
    exit 1
fi

echo "Installing basic CLI utilities (curl, wget, jq)..."
brew install curl wget jq

update_bash_plugin_block "curl" \
    '/^# \[curl\]$/d' \
    '/^export PATH=.*\/curl\/bin/d' <<EOF
export PATH="\${PATH}:$(brew --prefix curl)/bin"
EOF

echo "Basic CLI utilities installed successfully."
