#!/usr/bin/env bash
# Weekly dangling image prune for any Docker host (liva, mac-server).
# Each deploy re-tags :latest, leaving the previous image dangling; images still
# referenced by a container (even stopped) are skipped by docker.
# Not `-a`: when a container runs an older image, -a would delete the newest unused build.
set -euo pipefail

command -v docker >/dev/null || { echo "docker not found in PATH" >&2; exit 1; }

echo "before:"; docker system df
docker image prune --force
echo "after:"; docker system df
