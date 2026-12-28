#!/bin/bash
# Use OpenWrt's signed package indexes and Rockchip armv8 kernel ABI.
# Nothing in an ImageBuilder reference boot partition is flashed verbatim.
source scripts/sources.sh
setup_port
cd "$WORK"
rel=25.12.7
base=https://downloads.openwrt.org/releases/$rel/targets/rockchip/armv8
download "$base/openwrt-imagebuilder-$rel-rockchip-armv8.Linux-x86_64.tar.zst" \
  880a78cc53147f924b6e271867bb883522c49f74492accd96dc6abc5e79cb0b8 ib.tar.zst
linux_sha=9996dbb27157f37ead16b49d64fef540a5a49e87165aeb129dd088d1dfc18f3a
uboot_sha=b4f032848e56cc8f213ad59f9132c084dbbb632bc29176d024e58220e0efdf4a
download https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.12.122.tar.xz "$linux_sha" linux.tar.xz ||
  download https://sources.openwrt.org/linux-6.12.122.tar.xz "$linux_sha" linux.tar.xz
download https://sources.openwrt.org/u-boot-2025.10.tar.bz2 "$uboot_sha" uboot.tar.bz2 ||
  download https://ftp.denx.de/pub/u-boot/u-boot-2025.10.tar.bz2 "$uboot_sha" uboot.tar.bz2
fw=https://raw.githubusercontent.com/armbian/rkbin/master/rk35
download "$fw/rk3566_ddr_1056MHz_v1.21.bin" 8c9bf50c0d9220fecd13de06e0b69119c4e10efff83b061e3f09995995ffc8b6 ddr.bin
download "$fw/rk3568_bl31_v1.44.elf" 65110f822fdbdd0163ce2dabc60591e7a8a0ffbc9471780e29eef0062f9ed7b6 bl31.elf

mkdir linux uboot ib boot
tar -xf linux.tar.xz -C linux --strip-components=1 linux-6.12.122/arch/arm64/boot/dts/rockchip linux-6.12.122/include/dt-bindings
tar -xf uboot.tar.bz2 -C uboot --strip-components=1
tar -xf ib.tar.zst -C ib --strip-components=1
dt="$UP/kernel/archive/rockchip64-6.18/dt"
# Linux 6.12 has no vdec label. The 6.18-only SRAM deletion also applies
# only to open TF-A, while this target uses Rockchip BL31.
sed '/^&vdec {$/,/^};$/d' "$dt/rk3566-kray-som-rkc.dtsi" > rk3566-kray-som-rkc.dtsi
cp "$dt/$DT.dts" zeron.dts
cat "$ROOT/board/zeron.dtsi" >> zeron.dts
if [[ $PHY == jl2xxx ]]; then cat "$ROOT/board/jl2xxx.dtsi" >> zeron.dts; fi
cpp -nostdinc -undef -D__DTS__ -I "$dt" -I linux/include -I linux/arch/arm64/boot/dts/rockchip \
  -x assembler-with-cpp zeron.dts | dtc -q -I dts -O dtb -o "boot/$DT.dtb"
[[ $(fdtget "boot/$DT.dtb" / model) == "EmbedFire LubanCat Zero N" ]]
(
    cd uboot
    patch -p1 < "$UP/u-boot/v2025.10/board-kray-som-rkc-add-board.patch"
    export ARCH=arm CROSS_COMPILE=aarch64-linux-gnu-
    make -s kray-som-rkc-rk3566_defconfig
    scripts/config --disable TOOLS_MKEFICAPSULE --enable CMD_BOOTI --enable CMD_PART
    make -s olddefconfig
    make -sj"$(nproc)" BL31="$WORK/bl31.elf" ROCKCHIP_TPL="$WORK/ddr.bin" </dev/null
    test -s u-boot-rockchip.bin
)
install -Dm755 "$ROOT/openwrt/firstboot" files/etc/uci-defaults/99-zeron
install -Dm755 "$ROOT/tools/zeron-info" files/usr/bin/zeron-info
echo "$rel" > files/etc/zeron-openwrt
# The template resolves packages for the common RK3566 kernel. Discard its
# loader, board FDT, partition table, boot script and sysupgrade metadata.
packages="kmod-video-uvc kmod-usb-acm kmod-usb-serial-ch341 kmod-usb-serial-cp210x kmod-usb-serial-ftdi kmod-usb-net-rtl8152 usbutils ethtool picocom v4l-utils ffmpeg ffprobe -wpad-basic-mbedtls"
make -C ib image PROFILE=radxa_zero-3e PACKAGES="$packages" FILES="$WORK/files" ROOTFS_PARTSIZE=256 DISABLED_SERVICES="uhttpd dnsmasq odhcpd"
# OpenWrt appends fwtool metadata after the gzip member. Extract exactly
# that member, checking its CRC and end-of-stream before parsing partitions.
python3 - ib/bin/targets/rockchip/armv8/*-radxa_zero-3e-ext4-sysupgrade.img.gz <<'PY'
import sys
import zlib
decoder = zlib.decompressobj(wbits=31)
with open(sys.argv[1], "rb") as compressed, open("template.img", "wb") as disk:
    while not decoder.eof:
        chunk = compressed.read(65536)
        if not chunk:
            raise SystemExit("truncated OpenWrt gzip stream")
        disk.write(decoder.decompress(chunk))
    disk.write(decoder.flush())
PY
for n in 1 2; do
    read -r start size < <(sfdisk --json template.img | jq -r ".partitiontable.partitions[$((n-1))] | \"\\(.start) \\(.size)\"")
    dd if=template.img of="part$n" bs=512 skip="$start" count="$size" status=none
done
debugfs -R 'dump /kernel.img kernel.fit' part1
dumpimage -l kernel.fit
dumpimage -T flat_dt -p 0 -o Image.lzma kernel.fit
xz -dc --format=lzma Image.lzma > boot/Image
[[ $(od -An -tx1 -j56 -N4 boot/Image | tr -d ' ') == 41524d64 ]]
mkimage -A arm64 -O linux -T script -C none -n ZeroN -d "$ROOT/openwrt/boot.cmd" boot/boot.scr
truncate -s 96M boot.ext4
mkfs.ext4 -q -O ^metadata_csum,^64bit -L zeron-boot -d boot boot.ext4
name="zeron-openwrt-$rel-$PHY"
img="$name.img"
truncate -s 400M "$img"
printf 'label: dos\nstart=65536, size=196608, type=83, bootable\nstart=262144, size=%d, type=83\n' "$(( $(stat -c%s part2)/512 ))" | sfdisk "$img"
(( $(stat -c%s uboot/u-boot-rockchip.bin) < 33521664 ))
dd if=uboot/u-boot-rockchip.bin of="$img" bs=512 seek=64 conv=notrunc status=none
dd if=boot.ext4 of="$img" bs=1M seek=32 conv=notrunc status=none
dd if=part2 of="$img" bs=1M seek=128 conv=notrunc status=none
sfdisk --verify "$img"
debugfs -R 'cat /etc/zeron-openwrt' part2 | grep -Fx "$rel"
debugfs -R 'cat /etc/uci-defaults/99-zeron' part2 | grep -F 'lan.ignore'
xz -T2 -3 -c "$img" > "$OUT/$img.xz"
cp ib/bin/targets/rockchip/armv8/*.manifest "$OUT/$name.manifest"
grep -E '^kmod-video-uvc[[:space:]]' "$OUT/$name.manifest"
{ record; echo "OpenWrt=$rel kernel=6.12.122 u-boot=2025.10"; } > "$OUT/$name.txt"
cd "$OUT"
sha256sum "$name"* > SHA256SUMS
sha256sum -c SHA256SUMS
