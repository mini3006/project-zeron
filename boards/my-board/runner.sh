#!/bin/bash
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted ]]
case "$1" in
    rootfs)
        sudo apt-get update -qq
        sudo apt-get install -y --no-install-recommends qemu-user-static binfmt-support
        sudo update-binfmts --enable qemu-aarch64
        grep -q '^enabled' /proc/sys/fs/binfmt_misc/qemu-aarch64
        mkdir -p work out
        docker run --rm --privileged -v "$PWD:/src:ro" -v "$PWD/work:/src/work" -v "$PWD/out:/src/out" \
            -w /src -e PHY -e GITHUB_SHA -e DEBIAN_FRONTEND=noninteractive debian:trixie bash -ec '
                apt-get update -qq
                apt-get install -y --no-install-recommends mmdebstrap arch-test qemu-user qemu-user-binfmt \
                    ca-certificates systemd xz-utils
                bash boards/my-board/build.sh rootfs
            '
        ;;
    uboot|kernel|dtb)
        sudo apt-get update -qq
        sudo apt-get install -y --no-install-recommends build-essential gcc-aarch64-linux-gnu \
            libc6-dev-arm64-cross device-tree-compiler python3-dev python3-pyelftools python3-setuptools bc bison flex \
            libssl-dev libgnutls28-dev libelf-dev libncurses-dev pkg-config curl patch kmod rsync \
            xz-utils bzip2 lz4 zstd swig
        bash boards/my-board/build.sh "$1"
        ;;
    image)
        sudo apt-get update -qq
        sudo apt-get install -y --no-install-recommends fdisk e2fsprogs xz-utils
        sudo env PHY="$PHY" GITHUB_SHA="$GITHUB_SHA" bash boards/my-board/image.sh
        ;;
    *) exit 2 ;;
esac
