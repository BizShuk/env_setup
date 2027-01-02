#!/usr/bin/env bash
if [ "$(uname -s)" != "Darwin" ]; then
    echo "Notice: mac_extension_list requires macOS. Skipping."
    exit 0
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

pushd "$SCRIPT_DIR" >/dev/null || exit

./ls_sys_path.py <sys_path
