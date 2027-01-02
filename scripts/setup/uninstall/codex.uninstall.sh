#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../../settings.sh"

run_os_script "${SCRIPT_DIR}/codex.uninstall" "$@"
