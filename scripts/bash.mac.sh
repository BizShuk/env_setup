#!/usr/bin/env bash
# Install Homebrew Bash and make it the login shell.
# Idempotent: safe to re-run after brew.sh migrates the Homebrew prefix
# (e.g. ~/.local/homebrew -> /opt/homebrew); stale entries are replaced.
set -euo pipefail

source "$(dirname "$0")/settings.sh"
# shellcheck source=./_lib_brew.sh
source "$(dirname "$0")/_lib_brew.sh"

if [ "$(uname -s)" != "Darwin" ]; then
    echo "Notice: bash.mac.sh is intended for macOS only (current: $(uname -s)). Skipping."
    exit 0
fi

ensure_brew_in_path
if ! command -v brew &> /dev/null; then
    echo "錯誤: 未檢測到 Homebrew, 請先執行 scripts/brew.mac.sh." >&2
    exit 1
fi

brew install bash bash-completion@2

NEW_BASH="$(brew --prefix)/bin/bash"
if [ ! -x "$NEW_BASH" ]; then
    echo "錯誤: 安裝後仍找不到 $NEW_BASH" >&2
    exit 1
fi

# /etc/shells: drop Homebrew bash entries whose binary no longer exists, then add the current one.
stale_shells="$(grep -E '/homebrew/bin/bash$' /etc/shells | while IFS= read -r s; do [ -x "$s" ] || echo "$s"; done || true)"
if [ -n "$stale_shells" ]; then
    echo "移除 /etc/shells 中失效的 Bash 路徑: $stale_shells"
    tmp_shells="$(mktemp)"
    grep -vxF "$stale_shells" /etc/shells > "$tmp_shells"
    sudo cp "$tmp_shells" /etc/shells
    rm -f "$tmp_shells"
fi
if ! grep -Fxq "$NEW_BASH" /etc/shells; then
    echo "將 $NEW_BASH 加入 /etc/shells..."
    echo "$NEW_BASH" | sudo tee -a /etc/shells > /dev/null
fi

# Login shell: switch only when it differs (covers a login shell left on a removed prefix).
current_shell="$(dscl . -read "$HOME" UserShell | awk '{print $2}')"
if [ "$current_shell" != "$NEW_BASH" ]; then
    echo "切換預設 Shell: $current_shell -> $NEW_BASH"
    chsh -s "$NEW_BASH"
    echo "請重新開啟終端機, 再重新 apply PM2 ecosystem 讓 task 環境快照更新."
else
    echo "預設 Shell 已是 $NEW_BASH"
fi
