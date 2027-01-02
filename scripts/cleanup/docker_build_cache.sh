#!/usr/bin/env bash
# Daily buildkit cache prune for any Docker host (liva, mac-server); keeps a 5 GB LRU.
# Not `-a`: frequent deploys would re-download every dependency on each build.
# Only build cache: images / volumes / containers are left alone.
set -euo pipefail

command -v docker >/dev/null || { echo "docker not found in PATH" >&2; exit 1; }

echo "before:"; docker system df
docker builder prune --force --max-used-space 5GB
echo "after:"; docker system df
