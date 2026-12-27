#!/usr/bin/env bash

# set -x # enable for printing executed command

# customized parameter
user="$(whoami)"
export user

# Personal credentials (passwd, email, tokens) are loaded from a git-ignored
# private settings file. See docs/bin_index.md / plans for the convention.
if [ -f "${HOME}/.config/env_setup/settings.private.sh" ]; then
    # shellcheck disable=SC1090
    source "${HOME}/.config/env_setup/settings.private.sh"
fi

# darwin for Mac , linux for ubuntu, linux, ...
os=$(uname | tr '[:upper:]' '[:lower:]')
OS=${os}
export os
export OS

KERNEL_NAME=$(uname -s)
KERNEL_VER=$(uname -r)
export KERNEL_NAME
export KERNEL_VER

CPU_ARCH=$(uname -m)
export CPU_ARCH

ARCH=${CPU_ARCH}
# if ARCH equals to "x84_64", replace it with "amd64"
if [ "$ARCH" = "x86_64" ]; then
    ARCH="amd64"
fi
export ARCH

# Install path
INSTALL_DIR=${HOME}
export BASH_PLUGIN="${INSTALL_DIR}/.bash_plugin"



# User-releated folders
export USER_PROJECT=${HOME}/projects
[ ! -d "$USER_PROJECT" ] && mkdir "$USER_PROJECT"


export USER_BIN=${HOME}/bin
export USER_LIB=${HOME}/.local
export USER_LOCAL=${HOME}/.local
export USER_LOCAL_BIN=${HOME}/.local/bin
export USER_LOG=${HOME}/logs
export USER_TMP=${HOME}/tmp


[ ! -e "$USER_BIN" ] && ln -s "$USER_PROJECT/env_setup/bin" "$USER_BIN"

[ ! -d "$USER_LIB" ] && mkdir -p "$USER_LIB"


# env_setup path
export REPO_DIR=${USER_PROJECT}/env_setup
export REPO_PKG=${REPO_DIR}/pkg
export REPO_SCRIPTS=${REPO_DIR}/scripts


# Guard against stale CA paths inherited from an older shell session
# (e.g. after brew.mac.sh migrates from ~/.local/homebrew to /opt/homebrew).
if [ -n "${SSL_CERT_FILE:-}" ] && [ ! -s "${SSL_CERT_FILE}" ]; then
    unset SSL_CERT_FILE
fi
if [ -n "${CURL_CA_BUNDLE:-}" ] && [ ! -s "${CURL_CA_BUNDLE}" ]; then
    unset CURL_CA_BUNDLE
fi

# system folder
[ ! -d "/etc/local" ] && sudo mkdir "/etc/local"
export SYSTEMD_DIR=/etc/systemd/system