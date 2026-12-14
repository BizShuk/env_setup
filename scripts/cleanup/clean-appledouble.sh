#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 || -z "${1:-}" ]]; then
  echo "Usage: $(basename "$0") <target_dir>" >&2
  exit 1
fi

TARGET_DIR="$1"
DRY_RUN="${DRY_RUN:-0}"

if [[ ! -d "$TARGET_DIR" ]]; then
  echo "Directory not found: $TARGET_DIR" >&2
  exit 1
fi

deleted=0
skipped=0

while IFS= read -r -d '' ad_file; do
  dir="$(dirname "$ad_file")"
  base="$(basename "$ad_file")"
  orig="$dir/${base#._}"

  if [[ -e "$orig" ]]; then
    if [[ "$DRY_RUN" == "1" ]]; then
      echo "[dry-run] would delete: $ad_file"
    else
      rm -f -- "$ad_file"
    fi
    ((deleted += 1))
  else
    ((skipped += 1))
  fi
done < <(find "$TARGET_DIR" -type f -name '._*' -print0)

echo "Done ($TARGET_DIR): deleted=$deleted, skipped=$skipped"
