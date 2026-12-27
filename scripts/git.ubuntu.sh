#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/settings.sh"

if [ "$(uname -s)" != "Linux" ]; then
    echo "Notice: git.ubuntu.sh is intended for Ubuntu/Linux only (current: $(uname -s)). Skipping."
    exit 0
fi


GIT_VERSION=${GIT_VERSION:-2.45.2}
GIT_DISTRIBUTION="git-${GIT_VERSION}"

sudo apt-get install -y libcurl4-gnutls-dev libexpat1-dev gettext libz-dev libssl-dev
sudo apt-get install -y asciidoc xmlto docbook2x
sudo apt-get install -y install-info

tmpdir=$(mktemp -d)

pushd "$tmpdir" || exit

# 用 curl 而非 wget: 部分 macOS 的 wget build 找不到 CA bundle, 會在憑證驗證處直接失敗。
curl -fL --proto '=https' --tlsv1.2 -O \
    https://www.kernel.org/pub/software/scm/git/"${GIT_DISTRIBUTION}".tar.gz
tar zxf "${GIT_DISTRIBUTION}".tar.gz
rm "${GIT_DISTRIBUTION}.tar.gz"
cd "${GIT_DISTRIBUTION}" || exit
make configure
./configure --prefix=/usr
make all doc info
sudo make install install-doc install-html install-info

popd || exit
rm -rf "$tmpdir"
