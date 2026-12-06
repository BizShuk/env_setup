#!/bin/bash
set -euo pipefail

# ============================================================================
# install_agenda.sh — Display ordered installation agenda and prompt [Y/n]
# ============================================================================
# Usage:
#   ./scripts/install_agenda.sh <mac|ubuntu|mac-bootstrap|ubuntu-bootstrap> [-y|--yes]
#
# Environment:
#   YES=1    Skip interactive prompt and proceed automatically.
#
# Exit codes:
#   0  User confirmed (Y/y/Enter) or auto-confirmed
#   1  User declined (n/N) or EOF
#   2  Invalid arguments
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/settings.sh"

MODE=""
AUTO_YES=false
if [ "${YES:-0}" = "1" ] || [ "${YES:-}" = "true" ]; then
    AUTO_YES=true
fi

for arg in "$@"; do
    case "${arg}" in
        mac|ubuntu|mac-bootstrap|ubuntu-bootstrap)
            MODE="${arg}"
            ;;
        -y|--yes)
            AUTO_YES=true
            ;;
        -h|--help)
            echo "Usage: $(basename "$0") <mac|ubuntu|mac-bootstrap|ubuntu-bootstrap> [-y|--yes]"
            exit 0
            ;;
        *)
            echo "Error: unknown argument '${arg}'" >&2
            exit 2
            ;;
    esac
done

if [ -z "${MODE}" ]; then
    echo "Error: target mode required (mac|ubuntu|mac-bootstrap|ubuntu-bootstrap)" >&2
    exit 2
fi

check_step_status() {
    local task="$1"
    case "${task}" in
        run:bash-env)
            [ -L "${HOME}/.bashrc" ] && echo "linked" || echo "pending"
            ;;
        install:brew)
            if command -v brew >/dev/null 2>&1 || [ -x /opt/homebrew/bin/brew ] || [ -x "${USER_LOCAL}/homebrew/bin/brew" ]; then
                echo "installed"
            else
                echo "pending"
            fi
            ;;
        install:basic)
            if command -v curl >/dev/null 2>&1 && command -v wget >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
                echo "installed"
            else
                echo "pending"
            fi
            ;;
        install:bash)
            if [ -x /opt/homebrew/bin/bash ] || [ -x "${USER_LOCAL}/homebrew/bin/bash" ]; then
                echo "installed"
            else
                echo "pending"
            fi
            ;;
        install:openssl)
            if [ "${OS}" = "darwin" ]; then
                [ -e "${USER_LOCAL}/openssl" ] && echo "installed" || echo "pending"
            else
                [ -x /usr/local/bin/openssl ] && echo "installed" || echo "pending"
            fi
            ;;
        install:ctags)
            if command -v ctags >/dev/null 2>&1 || [ -x /opt/homebrew/bin/ctags ]; then
                echo "installed"
            else
                echo "pending"
            fi
            ;;
        install:go)
            if command -v go >/dev/null 2>&1 || [ -x "${USER_BIN}/go" ]; then
                echo "installed"
            else
                echo "pending"
            fi
            ;;
        install:nodejs)
            if (command -v node >/dev/null 2>&1 || [ -x "${USER_BIN}/node" ]) && \
               (command -v pnpm >/dev/null 2>&1 || [ -x "${USER_BIN}/pnpm" ]); then
                echo "installed"
            else
                echo "pending"
            fi
            ;;
        install:uv)
            if command -v uv >/dev/null 2>&1 || [ -x "${USER_LOCAL_BIN}/uv" ] || [ -x /opt/homebrew/bin/uv ]; then
                echo "installed"
            else
                echo "pending"
            fi
            ;;
        install:vim)
            if { [ "${OS}" = "darwin" ] && [ -x "${USER_LOCAL}/bin/vim" ]; } || \
               { [ "${OS}" = "linux" ] && [ -x /usr/bin/vim ]; }; then
                echo "installed"
            else
                echo "pending"
            fi
            ;;
        install:git-secret)
            if command -v git-secret >/dev/null 2>&1 || [ -x "${HOME}/bin/git-secret" ]; then
                echo "installed"
            else
                echo "pending"
            fi
            ;;
        install:ollama)
            if command -v ollama >/dev/null 2>&1 || [ -x /opt/homebrew/bin/ollama ]; then
                echo "installed"
            else
                echo "pending"
            fi
            ;;
        install:apt)
            dpkg -s build-essential locales curl jq >/dev/null 2>&1 && echo "installed" || echo "pending"
            ;;
        install:locale)
            locale -a 2>/dev/null | grep -qi "zh_TW.utf8" && echo "configured" || echo "pending"
            ;;
        install:timezone)
            if [ -L /etc/localtime ] && readlink /etc/localtime 2>/dev/null | grep -q "Asia/Taipei"; then
                echo "configured"
            else
                echo "pending"
            fi
            ;;
        install:user)
            id -u "${user}" >/dev/null 2>&1 && echo "exists" || echo "pending"
            ;;
        install:git)
            [ -x /usr/bin/git ] && echo "installed" || echo "pending"
            ;;
        install:webmin)
            dpkg -s webmin >/dev/null 2>&1 && echo "installed" || echo "pending"
            ;;
        *)
            echo "pending"
            ;;
    esac
}

TITLE=""
STEPS=()
case "${MODE}" in
    mac)
        TITLE="macOS Full Installation (install:mac)"
        STEPS=(
            "run:bash-env|bash_env_setup.sh|Link bash & git dotfiles to HOME"
            "install:brew|brew.mac.sh|Homebrew 5.0.3, CA cert & Brewfile packages"
            "install:basic|basic.mac.sh|Basic CLI tools (curl, wget, jq)"
            "install:bash|bash.mac.sh|Homebrew Bash & login shell setup"
            "install:openssl|openssl.mac.sh|OpenSSL@3 toolchain & symlinks"
            "install:ctags|ctags.mac.sh|Universal Ctags via Homebrew"
            "install:go|go.sh|Go 1.26.11 & golangci-lint"
            "install:nodejs|nodejs.sh|nvm, Node.js v24.11.1 & standalone pnpm"
            "install:uv|uv.sh|Astral uv Python toolchain"
            "install:vim|vim.sh|Vim 9.2 from source & plugin submodules"
            "install:git-secret|git-secret.sh|git-secret from source"
            "install:ollama|ollama.mac.sh|Ollama LLM & launchctl environment"
        )
        ;;
    ubuntu)
        TITLE="Ubuntu Full Installation (install:ubuntu)"
        STEPS=(
            "install:apt|apt.ubuntu.sh|apt update/upgrade & core build/CLI packages"
            "install:locale|locale.ubuntu.sh|Generate zh_TW.UTF-8 & en_US.UTF-8 locales"
            "install:timezone|timezone.ubuntu.sh|Set system timezone to Asia/Taipei"
            "install:user|user.ubuntu.sh|Ensure target user & group exist"
            "run:bash-env|bash_env_setup.sh|Link bash & git dotfiles to HOME"
            "install:openssl|openssl.ubuntu.sh|OpenSSL 3.0.13 from source"
            "install:git|git.ubuntu.sh|Git 2.45.2 from source with docs"
            "install:go|go.sh|Go 1.26.11 & golangci-lint"
            "install:nodejs|nodejs.sh|nvm, Node.js v24.11.1 & standalone pnpm"
            "install:uv|uv.sh|Astral uv Python toolchain"
            "install:vim|vim.sh|Vim 9.2 from source, ctags & plugin submodules"
            "install:git-secret|git-secret.sh|git-secret from source"
            "install:webmin|webmin.ubuntu.sh|Webmin apt repository & package"
        )
        ;;
    mac-bootstrap)
        TITLE="macOS Bootstrap (scripts/mac.sh)"
        STEPS=(
            "run:bash-env|bash_env_setup.sh|Link bash & git dotfiles to HOME"
            "install:brew|brew.mac.sh|Homebrew 5.0.3, CA cert & Brewfile packages"
            "install:basic|basic.mac.sh|Basic CLI tools (curl, wget, jq)"
            "install:go|go.sh|Go 1.26.11 & golangci-lint"
            "install:uv|uv.sh|Astral uv Python toolchain"
        )
        ;;
    ubuntu-bootstrap)
        TITLE="Ubuntu Bootstrap (scripts/ubuntu.sh)"
        STEPS=(
            "install:apt|apt.ubuntu.sh|apt update/upgrade & core build/CLI packages"
            "install:locale|locale.ubuntu.sh|Generate zh_TW.UTF-8 & en_US.UTF-8 locales"
            "install:timezone|timezone.ubuntu.sh|Set system timezone to Asia/Taipei"
            "install:user|user.ubuntu.sh|Ensure target user & group exist"
        )
        ;;
esac

echo "================================================================================"
echo "  Installation Agenda: ${TITLE}"
echo "  Host OS: ${OS} (${ARCH}) | User: ${user}"
echo "================================================================================"
printf "  %-4s  %-18s  %-20s  %-10s  %s\n" "Step" "Task" "Script" "Status" "Description"
printf "  %-4s  %-18s  %-20s  %-10s  %s\n" "----" "------------------" "--------------------" "----------" "----------------------------------------"

idx=1
for entry in "${STEPS[@]}"; do
    IFS='|' read -r task script desc <<<"${entry}"
    status="$(check_step_status "${task}")"
    printf "  %-4d  %-18s  %-20s  %-10s  %s\n" "${idx}" "${task}" "${script}" "${status}" "${desc}"
    idx=$((idx + 1))
done
echo "================================================================================"

if [ "${AUTO_YES}" = true ]; then
    echo "Auto-confirm enabled (-y / YES=1). Starting installation..."
    exit 0
fi

printf "Proceed with installation? [Y/n]: "
if ! read -r ans; then
    echo ""
    echo "No input received (EOF). Installation cancelled."
    exit 1
fi

case "${ans}" in
    ""|[Yy]|[Yy][Ee][Ss])
        exit 0
        ;;
    *)
        echo "Installation cancelled."
        exit 1
        ;;
esac
