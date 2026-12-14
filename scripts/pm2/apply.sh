#!/usr/bin/env bash
# Run `pm2 apply` for every ecosystem.config.js at ~/projects/* and ~/projects/*/*.
# Each file is applied from its own directory so relative script paths resolve.
# Optional apps stay registered but paused (pm2 default); extra args (e.g. --all) are passed through.
set -uo pipefail

ROOT="${PM2_APPLY_ROOT:-$HOME/projects}"
command -v pm2 >/dev/null || { echo "pm2 not found in PATH" >&2; exit 1; }

applied=0 failed=0 failed_files=""
for file in "$ROOT"/*/ecosystem.config.js "$ROOT"/*/*/ecosystem.config.js; do
    [ -f "$file" ] || continue
    dir="$(dirname "$file")"
    echo "=== $dir"
    if (cd "$dir" && pm2 apply "$@"); then
        applied=$((applied + 1))
    else
        failed=$((failed + 1)); failed_files+="FAIL    $dir"$'\n'
    fi
done

echo "applied=$applied failed=$failed"
printf '%s' "$failed_files"
[ "$failed" -eq 0 ]
