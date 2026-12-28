#!/bin/bash
set -euo pipefail
kernel_sources
(
    cd "$WORK/linux"
    make "$KERNEL_DEFCONFIG"
    scripts/kconfig/merge_config.sh -m .config "$BOARD_DIR/kernel.config"
    make olddefconfig
    # No initramfs. TF, root filesystem and serial drivers must be built in.
    for opt in MMC_BLOCK MMC_DW_ROCKCHIP MSDOS_PARTITION EXT4_FS DEVTMPFS_MOUNT \
               SERIAL_8250_CONSOLE SERIAL_8250_DW REGULATOR_RK808 DWMAC_ROCKCHIP MODULES; do
        grep -Fxq "CONFIG_$opt=y" .config || { echo "缺少内建驱动 $opt"; exit 1; }
    done
    make -j"$(nproc)" Image modules
    release=$(make -s kernelrelease)
    make modules_install INSTALL_MOD_PATH="$WORK/stage" INSTALL_MOD_STRIP=1
    moddir="$WORK/stage/lib/modules/$release"
    test -s "$moddir/modules.builtin"
    # Build host paths do not belong on the target.
    unlink "$moddir/build" 2>/dev/null || test ! -L "$moddir/build"
    unlink "$moddir/source" 2>/dev/null || test ! -L "$moddir/source"
    depmod -b "$WORK/stage" "$release"
    tar --owner=0 --group=0 -C "$WORK/stage/lib" -cJf "$DEST/modules.tar.xz" modules
    cp arch/arm64/boot/Image "$DEST/"
    cp .config "$DEST/kernel.config"
    printf '%s\n' "$release" > "$DEST/kernel.release"
)
