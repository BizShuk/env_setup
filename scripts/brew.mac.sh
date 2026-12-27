#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/settings.sh"
# shellcheck source=./_lib_bash_plugin.sh
source "$(dirname "$0")/_lib_bash_plugin.sh"

if [ "$(uname -s)" != "Darwin" ]; then
    echo "Notice: brew.mac.sh is intended for macOS only (current: $(uname -s)). Skipping."
    exit 0
fi

homebrew_ver="5.0.3"
if [ "${OS}" = "darwin" ] && [ "${CPU_ARCH}" = "arm64" ]; then
    homebrew_dir="/opt/homebrew"
else
    homebrew_dir="${USER_LOCAL}/homebrew"
fi
cert_file="${homebrew_dir}/etc/ca-certificates/cert.pem"
# keg-only libarchive first, then the prefix-wide .pc directories
brew_pkg_config_path="${homebrew_dir}/opt/libarchive/lib/pkgconfig:${homebrew_dir}/lib/pkgconfig:${homebrew_dir}/share/pkgconfig"

# The inherited SSL_CERT_FILE may point at a cert.pem that does not exist yet;
# keep it unset until ca-certificates is installed, or curl exits 77.
unset SSL_CERT_FILE

# Never delete an existing install: that wipes every installed formula in Cellar/.
if [ -x "${homebrew_dir}/bin/brew" ]; then
    echo "Homebrew already installed at ${homebrew_dir}, skipping download"
else
    if [ ! -d "${homebrew_dir}" ]; then
        if ! mkdir -p "${homebrew_dir}" 2>/dev/null; then
            brew_group="$(id -gn)"
            [ "${OS}" = "darwin" ] && brew_group="admin"
            sudo mkdir -p "${homebrew_dir}"
            sudo chown -R "$(id -un):${brew_group}" "${homebrew_dir}"
        fi
    elif [ ! -w "${homebrew_dir}" ]; then
        brew_group="$(id -gn)"
        [ "${OS}" = "darwin" ] && brew_group="admin"
        sudo chown -R "$(id -un):${brew_group}" "${homebrew_dir}"
    fi
    curl -fL "https://github.com/Homebrew/brew/archive/refs/tags/${homebrew_ver}.tar.gz" | tar xz --strip 1 -C "${homebrew_dir}"
fi

# Homebrew bin/sbin is placed right before /usr/bin (appended if absent), never
# prepended: custom installs under ~/ (~/bin, ~/.local/bin, ~/.local/go<ver>/bin,
# nvm, venv) still win, while brew tools (rsync 3.x, ...) beat macOS stock ones.
# An existing entry (e.g. from path_helper, after /usr/bin) is removed first.
# Written explicitly: `brew shellenv` prints nothing when the inherited env
# already has Homebrew, and its PATH line prepends.
# Not "$(cat <<EOF)": bash 3.2 ends $( at the case pattern's ")".
IFS= read -r -d '' brew_shellenv <<SHELLENV || true
export HOMEBREW_PREFIX="${homebrew_dir}"
export HOMEBREW_CELLAR="${homebrew_dir}/Cellar"
export HOMEBREW_REPOSITORY="${homebrew_dir}"
_p=":\${PATH}:"; _b="${homebrew_dir}/bin"; _s="${homebrew_dir}/sbin"
while case "\$_p" in *":\$_b:"*|*":\$_s:"*) true ;; *) false ;; esac; do _p="\${_p//:\$_b:/:}"; _p="\${_p//:\$_s:/:}"; done
case "\$_p" in *":/usr/bin:"*) _p="\${_p/:\/usr\/bin:/:\$_b:\$_s:/usr/bin:}" ;; *) _p="\${_p}\$_b:\$_s:" ;; esac
_p="\${_p#:}"; export PATH="\${_p%:}"; unset _p _b _s
export INFOPATH="${homebrew_dir}/share/info:\${INFOPATH:-}"
SHELLENV

update_bash_plugin_block "homebrew" \
    '/^# Homebrew$/d' \
    '/^# Homwbrew$/d' \
    '/^export HOMEBREW_/d' \
    '/^export PATH=.*homebrew\/bin/d' \
    '/^case .*homebrew\/bin/d' \
    '/^export SSL_CERT_FILE=.*ca-certificates/d' \
    '/PKG_CONFIG_PATH=.*homebrew/d' \
    '/^\[ -z "\${MANPATH-}" \] || export MANPATH=/d' \
    '/^export INFOPATH=.*homebrew/d' <<EOF
${brew_shellenv}
if [ -s "${cert_file}" ]; then export SSL_CERT_FILE="${cert_file}"; fi
case ":\${PKG_CONFIG_PATH:-}:" in *":${homebrew_dir}/lib/pkgconfig:"*) ;; *) export PKG_CONFIG_PATH="${brew_pkg_config_path}\${PKG_CONFIG_PATH:+:\$PKG_CONFIG_PATH}" ;; esac
EOF

# Load the target Homebrew environment directly so inherited HOMEBREW_* / PATH
# from an older prefix (e.g., ~/.local/homebrew) cannot shadow homebrew_dir.
eval "$("${homebrew_dir}/bin/brew" shellenv)"
brew update --force

# postinstall on a formula that is not installed fails with FormulaUnavailableError
if brew list --versions ca-certificates >/dev/null; then
    brew postinstall ca-certificates
else
    brew install ca-certificates
fi

if [ ! -s "${cert_file}" ]; then
    echo "ERROR: ${cert_file} missing after ca-certificates setup" >&2
    exit 1
fi
export SSL_CERT_FILE="${cert_file}"

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
brewfile="${script_dir}/Brewfile"
if [ "${OS}" = "darwin" ] && [ -f "${brewfile}" ]; then
    while IFS= read -r tap_name; do
        [ -n "${tap_name}" ] || continue
        brew tap "${tap_name}"
        if brew command trust >/dev/null 2>&1; then
            brew trust --tap "${tap_name}"
        fi
    done < <(sed -n 's/^[[:space:]]*tap[[:space:]]*"\([^"]*\)".*/\1/p' "${brewfile}")
    brew bundle --file="${brewfile}"
    if brew list --formula mysql-client >/dev/null 2>&1; then
        brew link --force mysql-client
    fi
fi

case ":${PKG_CONFIG_PATH:-}:" in
    *":${homebrew_dir}/lib/pkgconfig:"*) ;;
    *) export PKG_CONFIG_PATH="${brew_pkg_config_path}${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}" ;;
esac

if [ -d "$(brew --prefix)/share/zsh" ]; then
    chmod -R go-w "$(brew --prefix)/share/zsh"
fi

# Clean up legacy user-local Homebrew once the active prefix (e.g., /opt/homebrew) is verified.
legacy_homebrew_dir="${USER_LOCAL}/homebrew"
if [ "${homebrew_dir}" != "${legacy_homebrew_dir}" ] && [ -e "${legacy_homebrew_dir}" ] && [ -x "${homebrew_dir}/bin/brew" ]; then
    echo "Removing legacy Homebrew at ${legacy_homebrew_dir}..."
    rm -rf "${legacy_homebrew_dir}"
fi

if [ "${OS}" = "darwin" ] && command -v terminal-notifier >/dev/null 2>&1; then
    cat <<'EOF'

Reminder: enable macOS notifications for terminal-notifier:
  System Settings -> Notifications -> terminal-notifier -> Allow Notifications
  Verify with: terminal-notifier -title "Test" -message "Notifications enabled"
EOF
fi




