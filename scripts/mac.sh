#!/bin/bash
set -euo pipefail

# ============================================================================
# mac.sh — macOS full bootstrap orchestrator
# ============================================================================
# Sequentially runs the modular macOS setup steps:
#   1. Dotfiles (bash_env_setup.sh)
#   2. Package manager (brew.sh)
#   3. Basic utilities (mac_basic.sh: curl, wget, jq)
#   4. Go toolchain (go.sh)
#   5. uv Python toolchain (uv.sh)
#
# Individual steps can also be executed directly or via pnpm run:mac:*
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/settings.sh"

if [ "$(uname -s)" != "Darwin" ]; then
    echo "Notice: mac.sh is intended for macOS only (current: $(uname -s)). Skipping."
    exit 0
fi

# 1. Dotfiles environment
"${SCRIPT_DIR}/bash_env_setup.sh"

# 2. Package manager
"${SCRIPT_DIR}/brew.sh"

# Refresh Homebrew PATH and CA env for subsequent steps in this subshell
for _brew_bin in /opt/homebrew/bin/brew "${USER_LOCAL}/homebrew/bin/brew"; do
    if [ -x "${_brew_bin}" ]; then
        eval "$("${_brew_bin}" shellenv)"
        _brew_cert="$("${_brew_bin}" --prefix)/etc/ca-certificates/cert.pem"
        if [ -s "${_brew_cert}" ]; then
            export SSL_CERT_FILE="${_brew_cert}"
        fi
        _brew_prefix="$("${_brew_bin}" --prefix)"
        case ":${PKG_CONFIG_PATH:-}:" in
            *":${_brew_prefix}/lib/pkgconfig:"*) ;;
            *) export PKG_CONFIG_PATH="${_brew_prefix}/opt/libarchive/lib/pkgconfig:${_brew_prefix}/lib/pkgconfig:${_brew_prefix}/share/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}" ;;
        esac
        break
    fi
done
unset _brew_bin _brew_cert _brew_prefix

# 3. Basic utilities (curl, wget, jq)
"${SCRIPT_DIR}/mac_basic.sh"

# 4. Toolchains
"${SCRIPT_DIR}/go.sh"
"${SCRIPT_DIR}/uv.sh"

echo "macOS bootstrap complete."
if command -v terminal-notifier >/dev/null 2>&1; then
    echo "Reminder: enable macOS Notifications for terminal-notifier in System Settings -> Notifications."
fi
