#!/bin/bash
set -euo pipefail
setup_port
(
    cd "$WORK"
    tarball="u-boot-$UBOOT_VERSION.tar.bz2"
    download "https://sources.openwrt.org/$tarball" "$UBOOT_SHA" "$tarball" ||
        download "https://ftp.denx.de/pub/u-boot/$tarball" "$UBOOT_SHA" "$tarball"
    fw=https://raw.githubusercontent.com/armbian/rkbin/master/rk35
    download "$fw/rk3566_ddr_1056MHz_v1.21.bin" "$DDR_SHA" ddr.bin
    download "$fw/rk3568_bl31_v1.44.elf" "$BL31_SHA" bl31.elf
    tar -xf "$tarball"
    cd "u-boot-$UBOOT_VERSION"
    patch -p1 < "$UP/u-boot/v$UBOOT_VERSION/board-kray-som-rkc-add-board.patch"
    export ARCH=arm
    # Keep the SPL/PMIC wiring and mmc0 alias from the pinned reference.
    cat configs/kray-som-rkc-rk3566_defconfig "$BOARD_DIR/uboot.config" > configs/my-board_defconfig
    make my-board_defconfig
    for opt in CMD_BOOTI CMD_PART PARTITION_UUIDS DOS_PARTITION CMD_EXT4 HUSH_PARSER USE_BOOTCOMMAND; do
        grep -Fxq "CONFIG_$opt=y" .config
    done
    grep -Fxq "$(grep '^CONFIG_BOOTCOMMAND=' "$BOARD_DIR/uboot.config")" .config
    make -j"$(nproc)" BL31="$WORK/bl31.elf" ROCKCHIP_TPL="$WORK/ddr.bin" </dev/null
    test -s u-boot-rockchip.bin
    cp u-boot-rockchip.bin "$DEST/"
    cp .config "$DEST/uboot.config"
)
