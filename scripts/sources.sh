#!/bin/bash
# Source this file from the repository root.
set -euo pipefail
ROOT=$PWD
WORK=${WORK:-$ROOT/work}
OUT=$ROOT/out
PORT=ee56344e772671c761bf1f78ae26285ce1fe6733
ARMBIAN=8de11a017f7f05a82c77850f8322928cb6a3b70c
DT=rk3566-lubancat-zero-n
PHY=${PHY:-default}
case "$PHY" in default|jl2xxx) ;; *) exit 2 ;; esac
mkdir -p "$WORK" "$OUT"

download() {
    local url=$1 sha=$2 dst=$3
    if ! echo "$sha  $dst" | sha256sum --status -c; then
        echo "Fetching $url"
        curl --connect-timeout 20 --max-time 240 -fsSL --retry 2 --retry-all-errors "$url" -o "$dst" || return 1
        echo "$sha  $dst" | sha256sum -c
    fi
}

checkout() {
    local repo=$1 commit=$2 dest=$3
    if [[ ! -d "$dest/.git" ]]; then
        git init -q "$dest"
        git -C "$dest" remote add origin "https://github.com/$repo.git"
        git -C "$dest" fetch --depth 1 origin "$commit"
        git -C "$dest" checkout -q --detach FETCH_HEAD
    fi
    [[ $(git -C "$dest" rev-parse HEAD) == "$commit" ]]
}

setup_port() {
    checkout Edgelabsolutions/rk3566-os "$PORT" "$WORK/port"
    UP="$WORK/port/userpatches"
    grep -Fq 'model = "EmbedFire LubanCat Zero N"' "$UP/kernel/rk35xx-vendor-6.1/dt/$DT.dts"
}

record() {
    printf 'project=%s\nboard=LubanCat-Zero-N-1GB\nport=%s\nphy=%s\n' \
        "${GITHUB_SHA:-$(git rev-parse HEAD)}" "$PORT" "$PHY"
}
