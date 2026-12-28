#!/bin/bash
# All entry points run from the repository root on disposable runners.
set -euo pipefail
BOARD_DIR="$PWD/boards/my-board"
source boards/my-board/board.conf
WORK="$PWD/work/my-board"
source scripts/sources.sh
OUT="$OUT/my-board"
mkdir -p "$OUT"
# shellcheck disable=SC2034 # shared by reuse.sh and image.sh
components=(uboot kernel dtb rootfs)

# Changing only the DTS must not invalidate the kernel or rootfs.
fingerprint() {
    local name=$1
    local files=(scripts/sources.sh "$BOARD_DIR"/{board.conf,common.sh,runner.sh,build.sh,"$name.sh"})
    case "$name" in
        uboot|kernel) files+=("$BOARD_DIR/$name.config") ;;
        dtb) files+=("$BOARD_DIR/rk3566-my-board.dts" board/{zeron,jl2xxx}.dtsi) ;;
        rootfs) files+=("$BOARD_DIR/packages" tools/zeron-{info,enroll}) ;;
        *) return 2 ;;
    esac
    {
        echo "$name"
        if [[ $name == dtb ]]; then echo "$PHY"; fi
        sha256sum "${files[@]}" | cut -d' ' -f1
    } | sha256sum | cut -d' ' -f1
}

verify_component() {
    local name=$1
    local dir="$OUT/$name"
    local required
    case "$name" in
        uboot) required=(u-boot-rockchip.bin uboot.config) ;;
        kernel) required=(Image kernel.config kernel.release modules.tar.xz) ;;
        dtb) required=(rk3566-my-board.dtb phy.txt) ;;
        rootfs) required=(rootfs.tar.xz rootfs.packages) ;;
        *) return 2 ;;
    esac
    # Require the complete manifest, not just a valid subset of its lines.
    (
        cd "$dir" || exit 1
        for file in build.txt "${required[@]}"; do
            [[ -s $file && ! -L $file ]] || exit 1
        done
        sha256sum build.txt "${required[@]}" | LC_ALL=C sort |
            cmp - <(LC_ALL=C sort SHA256SUMS)
    ) || return 1
    local expected
    expected=$(fingerprint "$name") || return 1
    grep -Fxq "inputs=$expected" "$dir/build.txt" || {
        echo "组件 $name 与当前配置不匹配，请单独更新此组件" >&2
        return 1
    }
}

kernel_sources() {
    local url="https://codeload.github.com/armbian/linux-rockchip/tar.gz/$KERNEL_REV"
    local archive="$WORK/linux.tar.gz"
    curl -fLsS --retry 3 --retry-all-errors --connect-timeout 30 --max-time 1200 "$url" -o "$archive"
    mkdir "$WORK/linux"
    tar -C "$WORK/linux" --strip-components=1 -xzf "$archive" "$@"
}
