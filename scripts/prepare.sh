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
devices=()
if [[ $1 == images ]]; then
    # The VM creates loopNp1 asynchronously. Docker's initial /dev snapshot
    # misses new nodes, even in privileged containers. Only use on hosted CI.
    devices=(-v /dev:/dev)
    if [[ -f platform-cache.tar ]]; then sudo tar -xf platform-cache.tar -C work; fi
    save_packages() {
        if [[ -d work/armbian/output/packages-hashed && -d work/armbian/cache/rootfs ]]; then
            sudo tar -C work -cf platform-cache.tar armbian/output/packages-hashed armbian/cache/rootfs
            sudo chown "$(id -u):$(id -g)" platform-cache.tar
        fi
    }
    trap save_packages EXIT
    docker run --rm --privileged "${devices[@]}" -v "$PWD/work:/probe" debian:trixie bash -ec '
        apt-get update -qq
        apt-get install -y -qq --no-install-recommends fdisk
        truncate -s 32M /probe/part-test.img
        echo ",,L" | sfdisk /probe/part-test.img
        loop=$(losetup -fP --show /probe/part-test.img)
        trap "losetup -d $loop" EXIT
        for i in {1..15}; do test -b "${loop}p1" && break; sleep 1; done
        test -b "${loop}p1"
        echo "Verified partition visibility on ${loop}p1"
    '
fi
docker run --rm --privileged "${devices[@]}" -v "$PWD:/src:ro" -v "$PWD/work:/src/work" -v "$PWD/out:/src/out" \
  -e GITHUB_SHA -e PHY -e SYSTEM -e DEBIAN_FRONTEND=noninteractive -w /src \
  debian:trixie bash scripts/linux.sh "$1"
