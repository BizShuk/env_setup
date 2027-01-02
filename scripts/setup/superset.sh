#!/usr/bin/env bash
# Update and install the local BizShuk Superset VS Code extension.
# Usage: ./scripts/setup/superset.sh
set -euo pipefail

source "$(dirname "$0")/../settings.sh"

export PATH="${USER_BIN}:${USER_LOCAL_BIN}:${PATH}"

# Unset VSCODE_IPC_HOOK_CLI to avoid forwarding to remote window in integrated terminal
unset VSCODE_IPC_HOOK_CLI

for cmd in git pnpm code; do
    command -v "${cmd}" >/dev/null 2>&1 || {
        printf "Error: '%s' command not found.\n" "${cmd}" >&2
        exit 1
    }
done

superset_dir="${USER_PROJECT}/platform/superset"
if [ ! -d "${superset_dir}" ]; then
    printf "Error: superset repository not found at %s\n" "${superset_dir}" >&2
    exit 1
fi

printf '==> %s: git pull && pnpm run install\n' "${superset_dir}"
(cd "${superset_dir}" && git pull && pnpm run install)
