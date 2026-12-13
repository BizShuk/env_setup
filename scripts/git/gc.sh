#!/usr/bin/env bash
# Expire reflog entries older than 30 days (and unreachable now) and run gc --prune=now
# for every git repo at ~/projects/* and ~/projects/*/*, including nested submodules.
# Parent repos that only group child repos are excluded; their children are still processed.
set -uo pipefail

ROOT="${1:-$HOME/projects}"
export GIT_TERMINAL_PROMPT=0

GC_CMD='git reflog expire --expire=30.days.ago --expire-unreachable=now --all && git gc --prune=now'

cleaned=0 failed=0
failed_repos=""

for dir in "$ROOT"/*/ "$ROOT"/*/*/; do
    dir="${dir%/}"
    [ -e "$dir/.git" ] || continue
    name="${dir#"$HOME"/}"
    case "$name" in
        projects/ai | projects/platform | projects/product | projects/tools) continue ;;
    esac

    if ! out=$( {
        git -C "$dir" reflog expire --expire=30.days.ago --expire-unreachable=now --all \
            && git -C "$dir" gc --prune=now \
            && git -C "$dir" submodule foreach --recursive "$GC_CMD"
    } 2>&1); then
        failed=$((failed + 1))
        failed_repos+="FAIL    $name: ${out//$'\n'/ }"$'\n'
        continue
    fi
    cleaned=$((cleaned + 1))
done

printf '%s' "$failed_repos"
echo "summary: cleaned=$cleaned failed=$failed"
[ "$failed" -eq 0 ]
