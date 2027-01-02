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

# Normalized OS suffix matching <script>.<os>.sh naming (mac, ubuntu, or distro ID / os)
detect_os_name() {
    local id=""
    case "${OS}" in
        darwin)
            echo "mac"
            ;;
        linux)
            if [ -r /etc/os-release ]; then
                # shellcheck disable=SC1091
                id="$(. /etc/os-release && printf '%s' "${ID:-}")"
                if [ -n "${id}" ]; then
                    printf '%s\n' "${id}" | tr '[:upper:]' '[:lower:]'
                    return 0
                fi
            fi
            echo "linux"
            ;;
        *)
            echo "${OS}"
            ;;
    esac
}

OS_NAME="$(detect_os_name)"
export OS_NAME

# Exit 0 with a notice when current OS_NAME does not match the expected OS suffix.
# Usage: require_os <expected-os> [script-label]
require_os() {
    local expected="${1:-}"
    local label="${2:-$(basename "$0")}"
    if [ "${OS_NAME}" != "${expected}" ]; then
        echo "Notice: ${label} is intended for ${expected} only (current: ${OS_NAME}). Skipping."
        exit 0
    fi
}

# Run <script>.<os>.sh when present; otherwise run the general <script>.sh.
# Usage: run_os_script <script-name-or-path> [args...]
run_os_script() {
    local target="${1:-}"
    if [ -z "${target}" ]; then
        echo "Error: run_os_script requires a script name or path." >&2
        return 1
    fi
    shift

    local base="${target%.sh}"
    local dir_prefix=""
    case "${base}" in
        /*|./*|../*)
            dir_prefix=""
            ;;
        *)
            dir_prefix="${REPO_SCRIPTS}/"
            ;;
    esac

    local os_script general_script
    if [[ "${base}" == *.uninstall ]]; then
        local stem="${base%.uninstall}"
        os_script="${dir_prefix}${stem}.${OS_NAME}.uninstall.sh"
        general_script="${dir_prefix}${stem}.uninstall.sh"
    else
        os_script="${dir_prefix}${base}.${OS_NAME}.sh"
        general_script="${dir_prefix}${base}.sh"
    fi

    if [ -f "${os_script}" ]; then
        if [ -x "${os_script}" ]; then
            "${os_script}" "$@"
        else
            bash "${os_script}" "$@"
        fi
        return $?
    fi

    # Prevent infinite self-dispatch when called from the general <script>.sh wrapper
    local caller="${BASH_SOURCE[1]:-}"
    if [ -n "${caller}" ] && [ -f "${general_script}" ]; then
        local caller_abs general_abs
        caller_abs="$(cd "$(dirname "${caller}")" && pwd)/$(basename "${caller}")"
        general_abs="$(cd "$(dirname "${general_script}")" && pwd)/$(basename "${general_script}")"
        if [ "${caller_abs}" = "${general_abs}" ]; then
            echo "Notice: $(basename "${general_script}") has no implementation for ${OS_NAME} (expected: $(basename "${os_script}")). Skipping."
            return 0
        fi
    fi

    if [ -f "${general_script}" ]; then
        if [ -x "${general_script}" ]; then
            "${general_script}" "$@"
        else
            bash "${general_script}" "$@"
        fi
    else
        echo "Error: no script found for '${target}' (checked '${os_script}' and '${general_script}')." >&2
        return 1
    fi
}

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
export REPO_PKG=${REPO_DIR}/config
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