#!/usr/bin/env bash
set -euo pipefail

# ============================================================================
# pnpm.sh — Install pinned pnpm
# ============================================================================
# Requires Node.js on PATH (or nvm at ${USER_LIB}/nvm).
# ============================================================================

source "$(dirname "$0")/../settings.sh"
# shellcheck source=../_lib_bash_plugin.sh
source "$(dirname "$0")/../_lib_bash_plugin.sh"

# package.json:packageManager is the single source of truth for the pnpm
# version, so every machine and CI run lands on the same build. pnpm is
# installed as a standalone binary because npm and corepack are removed
# from the Node.js runtime by scripts/setup/node_nvm.sh.
PNPM_VER=${PNPM_VER:-$(sed -n 's/.*"packageManager": *"pnpm@\([^"]*\)".*/\1/p' "${REPO_DIR}/package.json")}
if [ -z "${PNPM_VER}" ]; then
    echo "cannot read packageManager (pnpm@<version>) from ${REPO_DIR}/package.json" >&2
    exit 1
fi
case "${OS}" in
darwin) PNPM_HOME="${HOME}/Library/pnpm" ;;
linux)  PNPM_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/pnpm" ;;
*)      PNPM_HOME="${HOME}/Library/pnpm" ;;
esac
NVM_DIR="${USER_LIB}/nvm"

if [ -s "${NVM_DIR}/nvm.sh" ]; then
    export NVM_DIR
    # shellcheck source=/dev/null
    source "${NVM_DIR}/nvm.sh"
fi

if ! command -v node >/dev/null 2>&1; then
    echo "Node.js is required. Run ./scripts/setup/node_nvm.sh first." >&2
    exit 1
fi

PNPM_PLATFORM=""
case "${OS}" in
darwin) PNPM_PLATFORM="darwin" ;;
linux) PNPM_PLATFORM="linux" ;;
*)
    echo "Unsupported OS for pnpm binary: ${OS}" >&2
    exit 1
    ;;
esac

PNPM_ARCH=""
case "${CPU_ARCH}" in
arm64 | aarch64) PNPM_ARCH="arm64" ;;
x86_64 | amd64) PNPM_ARCH="x64" ;;
*)
    echo "Unsupported arch for pnpm binary: ${CPU_ARCH}" >&2
    exit 1
    ;;
esac

PNPM_ASSET="pnpm-${PNPM_PLATFORM}-${PNPM_ARCH}"
PNPM_URL="https://github.com/pnpm/pnpm/releases/download/v${PNPM_VER}/${PNPM_ASSET}.tar.gz"

CURRENT=""
if [ -x "${PNPM_HOME}/pnpm" ]; then
    CURRENT="$("${PNPM_HOME}/pnpm" --version 2>/dev/null || true)"
fi

if [ "${CURRENT}" != "${PNPM_VER}" ]; then
    echo "Installing pnpm ${PNPM_VER} (${PNPM_ASSET})..."
    PNPM_TMP="$(mktemp -d)"
    trap 'rm -rf "${PNPM_TMP}"' EXIT
    curl -fL --proto '=https' --tlsv1.2 "${PNPM_URL}" -o "${PNPM_TMP}/pnpm.tar.gz"
    mkdir -p "${PNPM_HOME}/bin"
    tar -xzf "${PNPM_TMP}/pnpm.tar.gz" -C "${PNPM_HOME}"
    chmod +x "${PNPM_HOME}/pnpm"
    rm -rf "${PNPM_TMP}"
    trap - EXIT
fi

ln -sf "${PNPM_HOME}/pnpm" "${USER_BIN}/pnpm"

# npm / npx stay reachable as PATH entries (not aliases) so non-interactive
# shells — scripts, pm2, ssh <host> cmd — reach pnpm too.
mkdir -p "${USER_LOCAL_BIN}"
ln -sfn "${PNPM_HOME}/pnpm" "${USER_LOCAL_BIN}/npm"
rm -f "${USER_LOCAL_BIN}/npx"
cat >"${USER_LOCAL_BIN}/npx" <<'EOF'
#!/bin/sh
# npx -> pnpm dlx (pnpm is the only node package manager)
exec pnpm dlx "$@"
EOF
chmod +x "${USER_LOCAL_BIN}/npx"

update_bash_plugin_block "pnpm" \
    '/^# \[NodeJs:npm\]$/d' \
    '/^export PATH=.*\/npm.*\/bin/d' \
    '/^export PNPM_HOME=/d' \
    '/^export PATH=.*\/pnpm/d' \
    '/^alias npm=pnpm$/d' <<EOF
export PNPM_HOME="${PNPM_HOME}"
export PATH="\${PNPM_HOME}:\${PNPM_HOME}/bin:\${PATH}"
EOF

# shellcheck source=/dev/null
source "${BASH_PLUGIN}"

export PATH="${PNPM_HOME}:${PNPM_HOME}/bin:${PATH}"

# No global Node packages here: this repo's `pm2` is the Go implementation
# installed by scripts/setup/go_tools.sh (go install github.com/bizshuk/pm2),
# which is a different tool from the same-named npm package.
