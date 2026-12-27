#!/usr/bin/env bash
set -euo pipefail

if [ "$(uname -s)" != "Linux" ]; then
    echo "Notice: webmin.ubuntu.sh is intended for Ubuntu/Linux only (current: $(uname -s)). Skipping."
    exit 0
fi

WEBMIN_TMP="$(mktemp -d)"
trap 'rm -rf "${WEBMIN_TMP}"' EXIT

curl -fL --proto '=https' --tlsv1.2 \
    -o "${WEBMIN_TMP}/webmin-setup-repo.sh" \
    https://raw.githubusercontent.com/webmin/webmin/master/webmin-setup-repo.sh
sudo sh "${WEBMIN_TMP}/webmin-setup-repo.sh"

sudo apt-get update
sudo apt-get install -y webmin --install-recommends
