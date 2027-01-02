# Setup Scripts

This directory contains scripts for installing and configuring various development environments and tools.

All setup, bootstrap, install, and uninstall scripts live under `scripts/setup/` following the `<script>.sh` (general dispatcher or cross-platform script) and `<script>.<os>.sh` (OS-specific implementation or symlink) convention.

## OS Bootstrap (`scripts/setup/`)

- **`bootstrap.sh`**: General bootstrap dispatcher (selects `bootstrap.mac.sh` or `bootstrap.ubuntu.sh`).
- **`bootstrap.mac.sh`**: Main bootstrap script for macOS environments.
- **`bootstrap.ubuntu.sh`**: Main bootstrap script for Ubuntu Linux environments.
- **`*.mac.sh`** (`brew.mac.sh`, `bash.mac.sh`, `ctags.mac.sh`, `openssl.mac.sh`): macOS-specific package installation scripts.
- **`*.ubuntu.sh`** (`apt.ubuntu.sh`, `locale.ubuntu.sh`, `timezone.ubuntu.sh`, `user.ubuntu.sh`, `git.ubuntu.sh`, `openssl.ubuntu.sh`, `webmin.ubuntu.sh`): Ubuntu-specific package installation scripts.
- **`uninstall/`** (`wizard.sh`, `codex.uninstall.sh`, `codex.mac.uninstall.sh`): Interactive uninstall wizard and per-tool uninstall scripts using `<script>.<os>.uninstall.sh`.

## Tool-specific Setup (`scripts/setup/`)

- **`dotfiles.sh`**: Links bash, git, vim, screen, top, and markdownlint dotfiles into `$HOME`.
- **`go.sh`**: Installs and configures the Go programming language.
- **`nodejs.sh`** / **`node_nvm.sh`** / **`pnpm.sh`**: Installs Node.js via nvm and standalone pnpm.
- **`uv.sh`**: Installs Astral `uv` Python toolchain.
- **`vim.sh`**: Configures Vim with preferred settings.
- **`vscode.sh`**: Installs VS Code extensions from `config/vscode/vscode_extension_list.txt`.
- **`git_secret.sh`**: Configures `git-secret` for sensitive data management.
- **`go_tools.sh`**: Installs default BizShuk Go CLIs.
- **`_agenda.sh`**: Displays installation agenda and prompts `[Y/n]`.

## Other

- **`settings.sh`**: Shared settings and variables (symlink to `bin/settings.sh`, exports `OS_NAME`, `run_os_script`, `require_os`).
- **`link.sh`**: Entry wrapper for root `run.sh` (symlinks system/home configs into `./tmp/` and applies VS Code profile).

## Usage

Most scripts can be run directly:

```bash
./<script_name>.sh
```

Ensure you review the scripts before execution as some may require `sudo` or modify system-wide configurations.
