#!/bin/bash
set -euo pipefail
# Disposable, standard GitHub-hosted runners only.
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted ]]
if [[ ${1:-} == images || ${1:-} == multimedia ]]; then
    sudo rm -rf /usr/share/dotnet /usr/local/lib/android /opt/ghc /usr/local/.ghcup /opt/hostedtoolcache/CodeQL /usr/share/swift /usr/local/share/boost
fi
sudo apt-get update -qq
sudo apt-get install -y --no-install-recommends qemu-user-static binfmt-support btrfs-progs
sudo update-binfmts --enable qemu-aarch64
test -e /proc/sys/fs/binfmt_misc/qemu-aarch64
mkdir -p out work
if [[ ${1:-} == images ]]; then
    free=$(df -B1 --output=avail / | tail -1)
    (( free > 36*1024*1024*1024 )) || { df -h; exit 1; }
    truncate -s "$((free - 5*1024*1024*1024))" "$RUNNER_TEMP/zeron.btrfs"
    mkfs.btrfs -q "$RUNNER_TEMP/zeron.btrfs"
    sudo mount -o loop,compress-force=zstd:2,noatime "$RUNNER_TEMP/zeron.btrfs" "$PWD/work"
fi
df -h work
docker pull debian:trixie
# Only the checked-out project is mounted. No authentication is forwarded.
docker run --rm --privileged -v "$PWD:/src:ro" -v "$PWD/work:/src/work" -v "$PWD/out:/src/out" \
  -e GITHUB_SHA -e PHY -e SYSTEM -e DEBIAN_FRONTEND=noninteractive -w /src \
  debian:trixie bash scripts/linux.sh "$1"
