#!/usr/bin/env bash
# ============================================================================
# _lib_brew.sh — Shared helper to load Homebrew into PATH on macOS
# ============================================================================
# Usage:
#   source "$(dirname "${BASH_SOURCE[0]}")/_lib_brew.sh"
#   ensure_brew_in_path
# ============================================================================

ensure_brew_in_path() {
    [ "${OS:-$(uname -s | tr '[:upper:]' '[:lower:]')}" = "darwin" ] || return 0
    command -v brew >/dev/null 2>&1 && return 0

    local brew_bin brew_prefix brew_cert
    for brew_bin in /opt/homebrew/bin/brew "${USER_LOCAL:-${HOME}/.local}/homebrew/bin/brew"; do
        if [ -x "${brew_bin}" ]; then
            eval "$("${brew_bin}" shellenv)"
            brew_prefix="$("${brew_bin}" --prefix)"
            brew_cert="${brew_prefix}/etc/ca-certificates/cert.pem"
            if [ -s "${brew_cert}" ]; then
                export SSL_CERT_FILE="${brew_cert}"
            fi
            case ":${PKG_CONFIG_PATH:-}:" in
                *":${brew_prefix}/lib/pkgconfig:"*) ;;
                *) export PKG_CONFIG_PATH="${brew_prefix}/opt/libarchive/lib/pkgconfig:${brew_prefix}/lib/pkgconfig:${brew_prefix}/share/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}" ;;
            esac
            return 0
        fi
    done
}
