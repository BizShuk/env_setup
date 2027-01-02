#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../settings.sh"

safe_link() {
    local src="$1"
    local dest="$2"
    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
        echo "Backing up existing non-symlink file: $dest to $dest.bak"
        mv "$dest" "$dest.bak"
    fi
    ln -sfn "$src" "$dest"
}

### [bash config alias] ###
safe_link "${REPO_DIR}/config/bash/settings.sh" "${INSTALL_DIR}/settings.sh"
safe_link "${REPO_DIR}/config/bash/.bashrc" "${INSTALL_DIR}/.bashrc"
safe_link "${REPO_DIR}/config/bash/.bash_aliases" "${INSTALL_DIR}/.bash_aliases"
safe_link "${REPO_DIR}/config/bash/.bash_function" "${INSTALL_DIR}/.bash_function"
safe_link "${REPO_DIR}/config/bash/.bash_logout" "${INSTALL_DIR}/.bash_logout"
safe_link "${REPO_DIR}/config/bash/backup.ignore" "${INSTALL_DIR}/backup.ignore"

### [git] ###
safe_link "${REPO_DIR}/config/bash/.gitignore" "${INSTALL_DIR}/.gitignore"
safe_link "${REPO_DIR}/config/bash/.gitconfig" "${INSTALL_DIR}/.gitconfig"
safe_link "${REPO_DIR}/config/bash/.gitmessage" "${INSTALL_DIR}/.gitmessage"

### [markdownlint] ###
safe_link "${REPO_DIR}/config/bash/.markdownlint.jsonc" "${INSTALL_DIR}/.markdownlint.jsonc"

### [screen] ###
safe_link "${REPO_DIR}/config/bash/.screenrc" "${INSTALL_DIR}/.screenrc"
# Keep the non-hidden convenience path in sync with the canonical screen config.
safe_link "${REPO_DIR}/config/bash/.screenrc" "${INSTALL_DIR}/screenrc"


### [vim] ###
safe_link "${REPO_DIR}/config/bash/.vimrc" "${INSTALL_DIR}/.vimrc"
safe_link "${REPO_DIR}/config/bash/.vim" "${INSTALL_DIR}/.vim"

### [top] ###
safe_link "${REPO_DIR}/config/bash/.toprc" "${INSTALL_DIR}/.toprc"

### [ssh] ###
mkdir -p "${INSTALL_DIR}/.ssh"
# cat "${REPO_PKG}/sshd/.ssh/id_rsa.pub" >> "${INSTALL_DIR}/.ssh/authorized_keys"

### for [mac] ###
safe_link "${INSTALL_DIR}/.bashrc" "${INSTALL_DIR}/.profile"

# Zsh support
if [ -f "${INSTALL_DIR}/.zshrc" ] || [[ "$SHELL" == *"zsh"* ]] || [ -n "$ZSH_VERSION" ]; then
    [ ! -f "${INSTALL_DIR}/.zshrc" ] && touch "${INSTALL_DIR}/.zshrc"
    if ! grep -q "bash_plugin" "${INSTALL_DIR}/.zshrc"; then
        echo -e "\n# Load env_setup plugin\n[ -f ~/.bash_plugin ] && source ~/.bash_plugin" >> "${INSTALL_DIR}/.zshrc"
    fi
fi
