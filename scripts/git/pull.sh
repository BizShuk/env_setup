#!/usr/bin/env bash
# Fast-forward pull latest master for every git repo at ~/projects/* and ~/projects/*/*.
# Skips repos that are not on master, have uncommitted tracked changes, have no remote,
# or lack an upstream, so local work is never merged, rebased, or overwritten.
# After an update, runs `pnpm run install` if package.json and its `install` script exist
# (set ENV_SETUP_GIT_PULL_NPM_INSTALL=false to skip).
# Symbolic links are ignored, both as repos and as parent folders.
# Parent repos that only group child repos are excluded; their children are still pulled.
set -uo pipefail

ROOT="${1:-$HOME/projects}"
ENV_SETUP_GIT_PULL_NPM_INSTALL="${ENV_SETUP_GIT_PULL_NPM_INSTALL:-true}"
export GIT_TERMINAL_PROMPT=0
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=10"

run_post_pull_install() {
    local dir="$1"
    local name="$2"
    local pkg_json="$dir/package.json"
    local check_out install_out

    if [ ! -f "$pkg_json" ]; then
        echo "[Warning] $name: package.json not found, skipping pnpm run install"
        return 0
    fi

    if ! check_out=$(node -e '
        const fs = require("fs");
        const pkg = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
        if (pkg && pkg.scripts && typeof pkg.scripts.install === "string" && pkg.scripts.install.trim() !== "") {
            console.log("ok");
        } else {
            console.log("missing");
        }
    ' "$pkg_json" 2>&1); then
        echo "[Error] $name: failed to check package.json: ${check_out//$'\n'/ }"
        return 1
    fi

    if [ "$check_out" != "ok" ]; then
        echo "[Warning] $name: install script not found in package.json, skipping pnpm run install"
        return 0
    fi

    if ! install_out=$(pnpm --dir "$dir" run install 2>&1); then
        echo "[Error] $name: pnpm run install failed: ${install_out//$'\n'/ }"
        return 1
    fi

    echo "INSTALL $name"
    return 0
}

updated=0 current=0 skipped=0 failed=0
skipped_repos="" failed_repos=""

for dir in "$ROOT"/*/ "$ROOT"/*/*/; do
    dir="${dir%/}"
    # Ignore symlinked repos and repos reached through a symlinked parent folder.
    parent="${dir%/*}"
    if [ -L "$dir" ] || { [ "$parent" != "$ROOT" ] && [ -L "$parent" ]; }; then continue; fi
    [ -e "$dir/.git" ] || continue
    name="${dir#"$HOME"/}"
    case "$name" in
        projects/ai | projects/platform | projects/product | projects/tools) continue ;;
    esac

    branch=$(git -C "$dir" symbolic-ref --short -q HEAD || echo "detached")
    if [ "$branch" != "master" ]; then
        skipped=$((skipped + 1)); skipped_repos+="SKIP    $name"$'\n'; continue
    fi
    if [ -z "$(git -C "$dir" remote)" ]; then
        skipped=$((skipped + 1)); skipped_repos+="SKIP    $name"$'\n'; continue
    fi
    if ! git -C "$dir" rev-parse -q --verify '@{upstream}' >/dev/null; then
        skipped=$((skipped + 1)); skipped_repos+="SKIP    $name"$'\n'; continue
    fi
    # Ignore submodule pointer drift (e.g. new commits inside a submodule);
    # only the repo's own tracked files count as dirty.
    if [ -n "$(git -C "$dir" status --porcelain --untracked-files=no --ignore-submodules=all)" ]; then
        skipped=$((skipped + 1)); skipped_repos+="SKIP    $name"$'\n'; continue
    fi

    # fetch + merge --ff-only @{upstream} instead of `git pull --ff-only`:
    # pull reads .git/FETCH_HEAD, which a concurrent fetch in the same repo
    # (IDE / agent) can rewrite with >1 merge candidate -> "Cannot rebase
    # onto multiple branches." (git 2.54 checks pull.rebase before --ff-only).
    # Merging the upstream ref directly does not depend on FETCH_HEAD.
    before=$(git -C "$dir" rev-parse HEAD)
    if ! out=$( { git -C "$dir" fetch --quiet && git -C "$dir" merge --ff-only --quiet '@{upstream}'; } 2>&1); then
        failed=$((failed + 1)); failed_repos+="FAIL    $name: ${out//$'\n'/ }"$'\n'; continue
    fi
    after=$(git -C "$dir" rev-parse HEAD)

    if [ "$before" = "$after" ]; then
        current=$((current + 1))
    else
        echo "UPDATE  $name ($(git -C "$dir" rev-list --count "$before..$after") commits)"
        updated=$((updated + 1))
        if [ "$ENV_SETUP_GIT_PULL_NPM_INSTALL" != "false" ]; then
            if ! run_post_pull_install "$dir" "$name"; then
                failed=$((failed + 1)); failed_repos+="FAIL    $name: post-pull install failed"$'\n'
            fi
        fi
    fi
done

printf '%s' "$skipped_repos" "$failed_repos"
echo "summary: updated=$updated up-to-date=$current skipped=$skipped failed=$failed"
[ "$failed" -eq 0 ]
