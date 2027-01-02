#!/usr/bin/env bash
# Interactive uninstall wizard for env_setup-managed tools, caches, symlinks,
# and dedicated uninstallers under scripts/setup/uninstall/.
# Scans what currently exists on this machine and prompts [y/N] per item.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../../.." && pwd)"

if [ -f "${REPO_DIR}/config/bash/settings.sh" ]; then
    # shellcheck source=/dev/null
    source "${REPO_DIR}/config/bash/settings.sh"
fi

DRY_RUN=false
for arg in "$@"; do
    case "${arg}" in
        --dry-run|-n)
            DRY_RUN=true
            ;;
        --help|-h)
            cat <<EOF
Usage: $(basename "$0") [--dry-run|-n]

Scan env_setup-managed toolchains, legacy remnants, symlinks, caches, and
dedicated uninstallers under scripts/setup/uninstall/, then prompt [y/N]
before removing each item.

Options:
  --dry-run, -n   List removable items and sizes without prompting or deleting
  --help, -h      Show this help message
EOF
            exit 0
            ;;
        *)
            echo "Error: unknown argument '${arg}'" >&2
            echo "Usage: $(basename "$0") [--dry-run|-n]" >&2
            exit 1
            ;;
    esac
done

REMOVED=0
SKIPPED=0

human_size() {
    local target="$1"
    if [ -L "${target}" ]; then
        printf 'symlink'
    elif [ -e "${target}" ]; then
        du -sh "${target}" 2>/dev/null | awk '{print $1}' || printf 'unknown'
    else
        printf '0B'
    fi
}

confirm_yn() {
    local prompt="$1"
    local reply=""
    read -r -p "${prompt} [y/N]: " reply || true
    case "${reply}" in
        y|Y|yes|YES) return 0 ;;
        *) return 1 ;;
    esac
}

offer_remove_path() {
    local label="$1"
    local target="$2"
    if [ ! -e "${target}" ] && [ ! -L "${target}" ]; then
        return 0
    fi
    local size
    size="$(human_size "${target}")"
    printf '  - %s (%s): %s\n' "${label}" "${size}" "${target}"
    if [ "${DRY_RUN}" = true ]; then
        return 0
    fi
    if confirm_yn "    Remove ${label}?"; then
        rm -rf "${target}"
        echo "    Removed: ${target}"
        REMOVED=$((REMOVED + 1))
    else
        echo "    Skipped."
        SKIPPED=$((SKIPPED + 1))
    fi
}

offer_uninstaller() {
    local label="$1"
    local script="$2"
    if [ ! -f "${script}" ]; then
        return 0
    fi
    printf '  - %s: %s\n' "${label}" "${script}"
    if [ "${DRY_RUN}" = true ]; then
        echo "    [dry-run] preview:"
        bash "${script}" --dry-run 2>/dev/null | sed 's/^/      /' || true
        return 0
    fi
    if confirm_yn "    Run ${label} (--apply)?"; then
        bash "${script}" --apply || echo "    Warning: ${label} exited non-zero."
        REMOVED=$((REMOVED + 1))
    else
        echo "    Skipped."
        SKIPPED=$((SKIPPED + 1))
    fi
}

echo "=== env_setup Uninstall Wizard ==="
if [ "${DRY_RUN}" = true ]; then
    echo "Mode: dry-run (no files will be removed)"
else
    echo "Mode: interactive (default is No; press y to remove)"
fi
echo ""

found_any=false

# 1. Legacy repo remnants
legacy_targets=()
for p in "${REPO_DIR}/bin/bin" "${REPO_DIR}/bin/utils"; do
    if [ -e "${p}" ] || [ -L "${p}" ]; then
        legacy_targets+=("${p}")
    fi
done
if [ "${#legacy_targets[@]}" -gt 0 ]; then
    found_any=true
    echo "[Legacy repo remnants]"
    for p in "${legacy_targets[@]}"; do
        offer_remove_path "$(basename "${p}")" "${p}"
    done
    echo ""
fi

# 2. Installed toolchains & caches managed by env_setup
toolchain_entries=()
for p in "${HOME}"/.local/go*; do
    [ -e "${p}" ] || continue
    toolchain_entries+=("Go tarball (${p##*/})|${p}")
done
for pair in \
    "nvm (Node.js)|${HOME}/.local/nvm" \
    "pnpm (Linux)|${HOME}/.local/share/pnpm" \
    "pnpm (macOS)|${HOME}/Library/pnpm" \
    "uv binary|${HOME}/.local/bin/uv" \
    "uv cache|${HOME}/.cache/uv" \
    "Legacy Homebrew (~/.local/homebrew)|${HOME}/.local/homebrew" \
    "Audit reports|${HOME}/.config/env_setup/data/audit"
do
    label="${pair%%|*}"
    path="${pair#*|}"
    if [ -e "${path}" ] || [ -L "${path}" ]; then
        toolchain_entries+=("${label}|${path}")
    fi
done
if [ "${#toolchain_entries[@]}" -gt 0 ]; then
    found_any=true
    echo "[Toolchains & caches]"
    for entry in "${toolchain_entries[@]}"; do
        offer_remove_path "${entry%%|*}" "${entry#*|}"
    done
    echo ""
fi

# 3. Dotfile symlinks in $HOME pointing into env_setup
dotfile_links=()
for entry in "${HOME}"/* "${HOME}"/.*; do
    base="$(basename "${entry}")"
    [ "${base}" = "." ] || [ "${base}" = ".." ] && continue
    [ -L "${entry}" ] || continue
    target="$(readlink "${entry}" 2>/dev/null || true)"
    case "${target}" in
        "${REPO_DIR}/config/bash/"*|"${REPO_DIR}/bin/bash/"*|"${REPO_DIR}/config/vscode/"*|"${REPO_DIR}/bin/vscode/"*|"${HOME}/bin/.golangci.yml")
            dotfile_links+=("${base}|${entry}")
            ;;
    esac
done
if [ "${#dotfile_links[@]}" -gt 0 ]; then
    found_any=true
    echo "[env_setup symlinks in \$HOME]"
    for entry in "${dotfile_links[@]}"; do
        offer_remove_path "${entry%%|*}" "${entry#*|}"
    done
    echo ""
fi

# 4. Dedicated uninstallers in scripts/setup/uninstall/
uninstallers=()
for script in "${SCRIPT_DIR}"/*.uninstall.sh; do
    [ -f "${script}" ] || continue
    case "$(basename "${script}")" in
        *.mac.uninstall.sh|*.ubuntu.uninstall.sh) continue ;;
    esac
    uninstallers+=("${script}")
done
if [ "${#uninstallers[@]}" -gt 0 ]; then
    found_any=true
    echo "[Dedicated uninstallers]"
    for script in "${uninstallers[@]}"; do
        name="$(basename "${script}" .uninstall.sh)"
        offer_uninstaller "${name} uninstaller" "${script}"
    done
    echo ""
fi

if [ "${found_any}" = false ]; then
    echo "Nothing removable found."
    exit 0
fi

if [ "${DRY_RUN}" = true ]; then
    echo "=== Dry-run complete (run without --dry-run to remove selected items) ==="
else
    echo "=== Summary: Removed/Applied: ${REMOVED}, Skipped: ${SKIPPED} ==="
fi
