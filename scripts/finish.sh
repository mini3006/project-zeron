#!/bin/bash
# Called from linux.sh in the throwaway Debian build container.
trap 'echo "Image check failed: $BASH_SOURCE:$LINENO: $BASH_COMMAND" >&2' ERR
set -E
disk=${images[0]}
src="$WORK/mounted"
mkdir -p "$src"
loop=$(losetup --partscan --find --show "$disk")
trap 'umount "$src" 2>/dev/null || :; losetup -d "$loop"' EXIT
for i in {1..15}; do [[ -b ${loop}p1 ]] && break; sleep 1; done
if [[ ! -b ${loop}p1 ]]; then
    part=${loop##*/}p1
    IFS=: read -r major minor < "/sys/class/block/$part/dev"
    mknod "${loop}p1" b "$major" "$minor"
fi
mount "${loop}p1" "$src"
[[ $(findmnt -n -o FSTYPE "$src") == ext4 ]]
# Armbian can rewrite hostname and boot environment during its final phase.
bash "$UP/zeron/provision.sh" "$src" armbian
sed -i -E 's/^127\.0\.1\.1.*/127.0.1.1 zeron/' "$src/etc/hosts"
chroot "$src" chage -d 0 root
chroot "$src" systemctl enable serial-getty@ttyS2.service
check_root() {
    local r=$1 o dtb
    grep -Fx "fdtfile=rockchip/$DT.dtb" "$r/boot/armbianEnv.txt"
    for file in boot/Image boot/uInitrd boot/boot.scr usr/local/bin/ffmpeg usr/sbin/kray-get-proprietary \
        usr/share/kray-som-rkc/npu-test/npu_test usr/local/bin/zeron-check usr/bin/openocd usr/bin/gdb-multiarch; do
        echo "Checking /$file"
        chroot "$r" test -s "/$file"
    done
    dtb="$r$(chroot "$r" readlink -f /boot/dtb)/rockchip"
    [[ $(fdtget "$dtb/$DT.dtb" / model) == "EmbedFire LubanCat Zero N" ]]
    for o in "$dtb"/overlay/zeron-*.dtbo; do
        base="$DT"
        if [[ $o == *zeron-csi0* ]]; then base="$DT-csi"; fi
        fdtoverlay -i "$dtb/$base.dtb" -o "$WORK/applied.dtb" "$o"
    done
    [[ $(find "$dtb/overlay" -name 'zeron-*.dtbo' | wc -l) -ge 8 ]]
    [[ ! -e $r/usr/lib/librknnrt.so ]]
    chroot "$r" /usr/local/bin/ffmpeg -hide_banner -encoders > "$WORK/encoders"
    grep h264_rkmpp "$WORK/encoders"
    test -d "$r/usr/lib/modules"
    for feature in VIDEO_GC2053 VIDEO_GC4653 VIDEO_IMX415 VIDEO_OV8858 USB_VIDEO_CLASS ROCKCHIP_RKNPU ROCKCHIP_MPP_SERVICE USB_SERIAL_CH341 USB_SERIAL_CP210X USB_SERIAL_FTDI_SIO; do
        echo "Verifying $feature"
        grep -Eh "^CONFIG_${feature}=(m|y)$" "$r"/boot/config-*
    done
    chroot "$r" dpkg-query -W > "$OUT/zeron-$(cat "$r/etc/zeron-flavour").packages"
}
save() {
    local name="zeron-$1-trixie-6.1-$PHY"
    xz -3 -T2 -c "$2" > "$OUT/$name.img.xz"
    xz -t "$OUT/$name.img.xz"
    { record; echo "armbian=$ARMBIAN flavour=$1 kernel=vendor-6.1"; } > "$OUT/$name.txt"
}
check_root "$src"
if [[ $SYSTEM == both || $SYSTEM == debian ]]; then
    bash scripts/debian.sh "$src" "$disk"
    check_root "$WORK/debian"
    # Finalize only after the root tree passes the same userspace and DT checks.
    mkfs.ext4 -q -F -L zeron-debian -O ^metadata_csum,^64bit \
        -U "$(cat "$WORK/root.uuid")" -d "$WORK/debian" "$WORK/debian.ext4" 5G
    e2fsck -fn "$WORK/debian.ext4"
    dd if="$WORK/debian.ext4" of="$WORK/debian.img" bs=1M seek=32 conv=notrunc,sparse status=none
    sgdisk -v "$WORK/debian.img"
    save debian "$WORK/debian.img"
fi
sync
umount "$src"
losetup -d "$loop"
trap - EXIT
if [[ $SYSTEM != debian ]]; then save armbian "$disk"; fi
cd "$OUT"
sha256sum zeron-* > SHA256SUMS
sha256sum -c SHA256SUMS
