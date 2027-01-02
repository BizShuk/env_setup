#!/usr/bin/env bash
# Interactive wizard for scripts/cleanup/*.sh.
# Lets users pick which cleanup components to run, previews targets first,
# and prompts before applying each selected component.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "${SCRIPT_DIR}/_lib_cleanup.sh"

DRY_RUN=false
for arg in "$@"; do
    case "${arg}" in
        --dry-run|-n)
            DRY_RUN=true
            ;;
        --help|-h)
            cat <<EOF
Usage: $(basename "$0") [--dry-run|-n] [--help|-h]

Interactive wizard for scripts/cleanup/:
  1. Select one or more cleanup components (e.g. "1 3 5", "1-4", "all", or "q").
  2. Preview each selected component's targets and estimated sizes.
  3. Choose whether to apply each component interactively ([y/N/a]).

Options:
  --dry-run, -n   Preview all standard cleanup components without prompting or deleting
  --help, -h      Show this help message
EOF
            exit 0
            ;;
        *)
            echo "Error: unknown argument '${arg}'" >&2
            echo "Usage: $(basename "$0") [--dry-run|-n] [--help|-h]" >&2
            exit 1
            ;;
    esac
done

# Format: "kind|script_name|description"
# kind:
#   std         - supports --dry-run / --apply / --yes via _lib_cleanup.sh
#   docker_now  - standalone docker prune script (no internal --dry-run flag)
#   appledouble - requires <target_dir> argument, supports DRY_RUN=1
ITEMS=(
    "std|system_log.sh|系統日誌 (/private/var/log, /Library/Logs)"
    "std|system_tmp.sh|系統暫存 (/private/var/tmp)"
    "std|user_cache.sh|使用者快取 (~/.cache, ~/Library/Caches, ~/.Trash)"
    "std|docker.sh|Docker 容器、映像與建置快取 prune"
    "std|brew.sh|Homebrew 快取清理與 bundle 整理"
    "std|node.sh|pnpm store, npm 殘留與 bun 快取, 專案 node_modules"
    "std|python.sh|pip/uv 快取與專案 venv"
    "std|go.sh|Go 建置快取與 workspace source"
    "std|ai.sh|Claude/Codex/Gemini 過期 sessions 與暫存"
    "std|browser.sh|Chrome 與 Safari 快取與暫存"
    "std|app_cache.sh|Lark、Podcasts 與 iOS 備份/更新"
    "docker_now|docker_build_cache.sh|Docker BuildKit 快取 prune (保留 5 GB LRU)"
    "docker_now|docker_images.sh|Docker dangling images prune"
    "appledouble|appledouble.sh|移除指定目錄下多餘的 AppleDouble (._*) 檔案"
)

STANDARD_COUNT=11
TOTAL_COUNT="${#ITEMS[@]}"

APPLIED=0
SKIPPED=0
FAILED=0

confirm_choice() {
    local prompt="$1"
    local reply=""
    read -r -p "${prompt} " reply || true
    printf '%s' "${reply}"
}

print_menu() {
    echo "=================================================================="
    echo " env_setup Cleanup Wizard"
    echo "=================================================================="
    if [ "${DRY_RUN}" = true ]; then
        echo "Mode: dry-run (preview only, no files will be deleted)"
    else
        echo "Mode: interactive (preview first, default is No)"
    fi
    echo ""
    echo "[Standard cleanup components]"
    local i=1
    for entry in "${ITEMS[@]}"; do
        if [ "${i}" -eq $((STANDARD_COUNT + 1)) ]; then
            echo ""
            echo "[Optional / standalone cleanup scripts]"
        fi
        IFS='|' read -r _ script desc <<< "${entry}"
        printf "  %2d) %-22s - %s\n" "${i}" "${script}" "${desc}"
        i=$((i + 1))
    done
    echo ""
}

parse_selection() {
    local input="$1"
    local -a tokens=()
    local -a result=()
    local normalized
    normalized="$(printf '%s' "${input}" | tr ',' ' ' | tr '[:upper:]' '[:lower:]')"

    if [ -z "${normalized// /}" ] || [ "${normalized}" = "q" ] || [ "${normalized}" = "quit" ]; then
        SELECTED_INDICES=()
        return 0
    fi

    if [ "${normalized}" = "a" ] || [ "${normalized}" = "all" ]; then
        local i
        for ((i = 1; i <= STANDARD_COUNT; i++)); do
            result+=("${i}")
        done
        SELECTED_INDICES=("${result[@]}")
        return 0
    fi

    # shellcheck disable=SC2206
    tokens=(${normalized})
    for tok in "${tokens[@]}"; do
        if [[ "${tok}" =~ ^([0-9]+)-([0-9]+)$ ]]; then
            local start="${BASH_REMATCH[1]}"
            local end="${BASH_REMATCH[2]}"
            if [ "${start}" -lt 1 ] || [ "${end}" -gt "${TOTAL_COUNT}" ] || [ "${start}" -gt "${end}" ]; then
                echo "Error: invalid range '${tok}' (valid: 1-${TOTAL_COUNT})" >&2
                return 1
            fi
            local n
            for ((n = start; n <= end; n++)); do
                result+=("${n}")
            done
        elif [[ "${tok}" =~ ^[0-9]+$ ]]; then
            if [ "${tok}" -lt 1 ] || [ "${tok}" -gt "${TOTAL_COUNT}" ]; then
                echo "Error: invalid number '${tok}' (valid: 1-${TOTAL_COUNT})" >&2
                return 1
            fi
            result+=("${tok}")
        else
            echo "Error: unrecognized selection '${tok}'" >&2
            return 1
        fi
    done

    # Deduplicate while preserving order
    local seen=" "
    SELECTED_INDICES=()
    for idx in "${result[@]}"; do
        case "${seen}" in
            *" ${idx} "*) continue ;;
            *)
                seen="${seen}${idx} "
                SELECTED_INDICES+=("${idx}")
                ;;
        esac
    done
    return 0
}

run_std_item() {
    local script="$1"
    local path="${SCRIPT_DIR}/${script}"
    if [ ! -f "${path}" ]; then
        echo "  Error: script not found: ${path}" >&2
        FAILED=$((FAILED + 1))
        return 0
    fi

    echo ">>> [${script}] Preview"
    if ! /bin/bash "${path}" --dry-run; then
        echo "  Warning: preview failed for ${script}" >&2
    fi

    if [ "${DRY_RUN}" = true ]; then
        return 0
    fi

    echo ""
    local choice
    choice="$(confirm_choice "Apply ${script}? [y=逐項確認 / a=全部確認(--yes) / N=跳過]:")"
    case "${choice}" in
        y|Y|yes|YES)
            if /bin/bash "${path}" --apply; then
                APPLIED=$((APPLIED + 1))
            else
                echo "  Warning: ${script} exited non-zero." >&2
                FAILED=$((FAILED + 1))
            fi
            ;;
        a|A|all|ALL)
            if /bin/bash "${path}" --apply --yes; then
                APPLIED=$((APPLIED + 1))
            else
                echo "  Warning: ${script} exited non-zero." >&2
                FAILED=$((FAILED + 1))
            fi
            ;;
        *)
            echo "  Skipped ${script}."
            SKIPPED=$((SKIPPED + 1))
            ;;
    esac
}

run_docker_now_item() {
    local script="$1"
    local path="${SCRIPT_DIR}/${script}"
    if [ ! -f "${path}" ]; then
        echo "  Error: script not found: ${path}" >&2
        FAILED=$((FAILED + 1))
        return 0
    fi

    echo ">>> [${script}]"
    if [ "${DRY_RUN}" = true ]; then
        echo "  [dry-run] skipped (no internal preview mode for ${script})"
        return 0
    fi

    if command -v docker >/dev/null 2>&1; then
        echo "  Current docker disk usage:"
        docker system df 2>/dev/null | sed 's/^/    /' || true
    else
        echo "  Warning: docker not found in PATH." >&2
        SKIPPED=$((SKIPPED + 1))
        return 0
    fi

    local choice
    choice="$(confirm_choice "Run ${script} now? [y/N]:")"
    case "${choice}" in
        y|Y|yes|YES)
            if /bin/bash "${path}"; then
                APPLIED=$((APPLIED + 1))
            else
                echo "  Warning: ${script} exited non-zero." >&2
                FAILED=$((FAILED + 1))
            fi
            ;;
        *)
            echo "  Skipped ${script}."
            SKIPPED=$((SKIPPED + 1))
            ;;
    esac
}

run_appledouble_item() {
    local script="$1"
    local path="${SCRIPT_DIR}/${script}"
    if [ ! -f "${path}" ]; then
        echo "  Error: script not found: ${path}" >&2
        FAILED=$((FAILED + 1))
        return 0
    fi

    echo ">>> [${script}]"
    if [ "${DRY_RUN}" = true ]; then
        echo "  [dry-run] skipped (requires a target directory argument)"
        return 0
    fi

    local target_dir=""
    read -r -p "Target directory for ${script} (empty to skip): " target_dir || true
    if [ -z "${target_dir}" ]; then
        echo "  Skipped ${script}."
        SKIPPED=$((SKIPPED + 1))
        return 0
    fi
    # Expand leading tilde if entered
    target_dir="${target_dir/#\~/${HOME}}"
    if [ ! -d "${target_dir}" ]; then
        echo "  Error: directory not found: ${target_dir}" >&2
        FAILED=$((FAILED + 1))
        return 0
    fi

    echo "  Previewing AppleDouble (._*) files under ${target_dir}..."
    DRY_RUN=1 /bin/bash "${path}" "${target_dir}" || true

    local choice
    choice="$(confirm_choice "Delete matched AppleDouble (._*) files in ${target_dir}? [y/N]:")"
    case "${choice}" in
        y|Y|yes|YES)
            if DRY_RUN=0 /bin/bash "${path}" "${target_dir}"; then
                APPLIED=$((APPLIED + 1))
            else
                echo "  Warning: ${script} exited non-zero." >&2
                FAILED=$((FAILED + 1))
            fi
            ;;
        *)
            echo "  Skipped ${script}."
            SKIPPED=$((SKIPPED + 1))
            ;;
    esac
}

print_menu

SELECTED_INDICES=()
if [ "${DRY_RUN}" = true ]; then
    parse_selection "all"
else
    while true; do
        selection="$(confirm_choice "Select items (e.g. '1 3 5', '1-4', 'all', 'q' to quit):")"
        if parse_selection "${selection}"; then
            break
        fi
    done
fi

if [ "${#SELECTED_INDICES[@]}" -eq 0 ]; then
    echo "No items selected. Exiting."
    exit 0
fi

echo ""
for idx in "${SELECTED_INDICES[@]}"; do
    entry="${ITEMS[$((idx - 1))]}"
    IFS='|' read -r kind script _ <<< "${entry}"
    case "${kind}" in
        std)         run_std_item "${script}" ;;
        docker_now)  run_docker_now_item "${script}" ;;
        appledouble) run_appledouble_item "${script}" ;;
    esac
    echo ""
done

if [ "${DRY_RUN}" = true ]; then
    echo "=== Dry-run complete (run without --dry-run to apply selected items) ==="
else
    echo "=== Summary: Applied: ${APPLIED}, Skipped: ${SKIPPED}, Failed: ${FAILED} ==="
    if [ "${FAILED}" -gt 0 ]; then
        exit 1
    fi
fi
