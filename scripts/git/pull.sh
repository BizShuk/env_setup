#!/usr/bin/env bash
# Fast-forward pull latest master for every git repo at ~/projects/* and ~/projects/*/*.
# Skips repos that are not on master, have uncommitted tracked changes, or lack an upstream,
# so local work is never merged, rebased, or overwritten.
set -uo pipefail

ROOT="${1:-$HOME/projects}"
export GIT_TERMINAL_PROMPT=0
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=10"

# Always colored: pm2 logs are not a TTY but are read in a terminal.
DIM=$'\033[90m' RED=$'\033[31m' RESET=$'\033[0m'

updated=0 current=0 skipped=0 failed=0
skipped_repos="" failed_repos=""

for dir in "$ROOT"/*/ "$ROOT"/*/*/; do
    dir="${dir%/}"
    [ -e "$dir/.git" ] || continue
    name="${dir#"$HOME"/}"

    branch=$(git -C "$dir" symbolic-ref --short -q HEAD || echo "detached")
    if [ "$branch" != "master" ]; then
        skipped=$((skipped + 1)); skipped_repos+=" $name"; continue
    fi
    if ! git -C "$dir" rev-parse -q --verify '@{upstream}' >/dev/null; then
        skipped=$((skipped + 1)); skipped_repos+=" $name"; continue
    fi
    if [ -n "$(git -C "$dir" status --porcelain --untracked-files=no)" ]; then
        skipped=$((skipped + 1)); skipped_repos+=" $name"; continue
    fi

    # fetch + merge --ff-only @{upstream} instead of `git pull --ff-only`:
    # pull reads .git/FETCH_HEAD, which a concurrent fetch in the same repo
    # (IDE / agent) can rewrite with >1 merge candidate -> "Cannot rebase
    # onto multiple branches." (git 2.54 checks pull.rebase before --ff-only).
    # Merging the upstream ref directly does not depend on FETCH_HEAD.
    before=$(git -C "$dir" rev-parse HEAD)
    if ! out=$( { git -C "$dir" fetch --quiet && git -C "$dir" merge --ff-only --quiet '@{upstream}'; } 2>&1); then
        failed=$((failed + 1)); failed_repos+=" $name (${out//$'\n'/ })"; continue
    fi
    after=$(git -C "$dir" rev-parse HEAD)

    if [ "$before" = "$after" ]; then
        current=$((current + 1))
    else
        echo "UPDATE  $name ($(git -C "$dir" rev-list --count "$before..$after") commits)"
        updated=$((updated + 1))
    fi
done

[ -z "$skipped_repos" ] || echo "${DIM}skipped:${skipped_repos}${RESET}"
[ -z "$failed_repos" ] || echo "${RED}failed:${failed_repos}${RESET}"
echo "summary: updated=$updated up-to-date=$current skipped=$skipped failed=$failed"
[ "$failed" -eq 0 ]
