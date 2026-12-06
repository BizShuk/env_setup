# Setup Scripts

This directory contains scripts for installing and configuring various development environments and tools.

## OS Setup

- **`mac.sh`**: Main setup script for macOS environments.
- **`ubuntu.sh`**: Main setup script for Ubuntu Linux environments.
- **`*.mac.sh`** (`brew.mac.sh`, `basic.mac.sh`, `bash.mac.sh`, `ctags.mac.sh`, `openssl.mac.sh`, `ollama.mac.sh`): macOS-specific package installation scripts.
- **`*.ubuntu.sh`** (`apt.ubuntu.sh`, `locale.ubuntu.sh`, `timezone.ubuntu.sh`, `user.ubuntu.sh`, `git.ubuntu.sh`, `openssl.ubuntu.sh`, `webmin.ubuntu.sh`): Ubuntu-specific package installation scripts.

## Tool-specific Setup

- **`bash_env_setup.sh`**: Configures the bash environment and aliases.
- **`go.sh`**: Installs and configures the Go programming language.
- **`nodejs.sh`** / **`nodejs_nvm.sh`** / **`pnpm.sh`**: Installs Node.js via nvm and standalone pnpm.
- **`uv.sh`**: Installs Astral `uv` Python toolchain.
- **`vim.sh`**: Configures Vim with preferred settings.
- **`git-secret.sh`**: Configures `git-secret` for sensitive data management.
- **`default_tools.sh`**: Installs default BizShuk Go CLIs.

## Other

- **`settings.sh`**: Shared settings and variables used by other scripts.
- **`disk/`**: Subdirectory for disk-related setup (e.g., formatting, mounting).

## Usage

Most scripts can be run directly:

```bash
./<script_name>.sh
```

Ensure you review the scripts before execution as some may require `sudo` or modify system-wide configurations.
