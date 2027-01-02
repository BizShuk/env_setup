#!/usr/bin/env bash
# Install the default BizShuk Go CLIs at master.
# Works on macOS and Ubuntu/Debian Linux (go install is OS/arch-native).
# Re-runnable: each run reinstalls the latest master; a failed tool is reported
# and skipped so the remaining tools still install.
# Usage: ./scripts/setup/go_tools.sh
set -euo pipefail

source "$(dirname "$0")/../settings.sh"

export PATH="${USER_BIN}:${USER_LIB}/go/bin:${PATH}"

# git — go install @master fetches modules via VCS
if ! command -v git >/dev/null 2>&1; then
    echo "prerequisite missing: git — installing"
    if command -v brew >/dev/null 2>&1; then
        brew install git
    elif command -v apt-get >/dev/null 2>&1; then
        sudo apt-get install -y git
    else
        echo "error: cannot install git (need brew or apt-get)" >&2
        exit 1
    fi
fi

command -v go >/dev/null 2>&1 || {
    printf 'go is required (run pnpm run install:go / scripts/setup/go.sh first)\n' >&2
    exit 1
}

TOOLS=(
    bizshuk/pm2
    bizshuk/skills
    bizshuk/dux
    bizshuk/port
    bizshuk/sessiond
    bizshuk/autop
    bizshuk/auth
    bizshuk/proxy
    bizshuk/mdserver
    bizshuk/vdl
    bizshuk/yfin
)

failed=()
for tool in "${TOOLS[@]}"; do
    printf '==> go install github.com/%s@master\n' "$tool"
    if ! go install "github.com/${tool}@master"; then
        failed+=("$tool")
    fi
done

printf '==> CGO_ENABLED=1 go install github.com/bizshuk/img@master\n'
if ! CGO_ENABLED=1 go install "github.com/bizshuk/img@master"; then
    failed+=("bizshuk/img")
fi

inf_dir="${USER_PROJECT}/platform/inf"
printf '==> %s: git pull && go install .\n' "$inf_dir"
if ! (cd "$inf_dir" && git pull && go install .); then
    failed+=("bizshuk/inf")
fi

total=$(( ${#TOOLS[@]} + 2 ))
printf '\ninstalled %d/%d tools into %s\n' \
    "$(( total - ${#failed[@]} ))" "$total" \
    "$(go env GOBIN | grep . || printf '%s/bin' "$(go env GOPATH)")"
if (( ${#failed[@]} > 0 )); then
    printf 'failed: %s\n' "${failed[*]}" >&2
    exit 1
fi
