#!/bin/bash
# Assemble verified inputs only. No compiler, mounts or loop devices.
source boards/my-board/common.sh
[[ $EUID == 0 ]]
for component in "${components[@]}"; do verify_component "$component"; done
[[ $(cat "$OUT/dtb/phy.txt") == "$PHY" ]]
dest="$OUT/image"
r="$WORK/tree"
mkdir "$dest" "$r"
tar --numeric-owner --xattrs -xJf "$OUT/rootfs/rootfs.tar.xz" -C "$r"
install -d "$r/boot" "$r/usr/lib"
tar --numeric-owner -xJf "$OUT/kernel/modules.tar.xz" -C "$r/usr/lib"
release=$(cat "$OUT/kernel/kernel.release")
test -s "$r/usr/lib/modules/$release/modules.builtin"
test -x "$r/usr/lib/systemd/systemd"
install -m644 "$OUT/kernel/Image" "$OUT/dtb/rk3566-my-board.dtb" "$r/boot/"
install -m644 "$OUT/kernel/kernel.config" "$r/boot/config-$release"
cp "$OUT/rootfs/rootfs.packages" "$dest/"
for component in "${components[@]}"; do
    cat "$OUT/$component/build.txt"
    cat "$OUT/$component/SHA256SUMS"
done > "$dest/components.txt"
printf 'assembly=%s\nphy=%s\nkernel=%s\n' "$GITHUB_SHA" "$PHY" "$release" >> "$dest/components.txt"

fs="$WORK/root.ext4"
truncate -s "${ROOT_MIB}M" "$fs"
mkfs.ext4 -q -F -O ^metadata_csum,^64bit -L my-board -d "$r" "$fs"
e2fsck -fn "$fs"
for path in boot/Image boot/rk3566-my-board.dtb usr/lib/systemd/systemd; do
    debugfs -R "dump /$path $WORK/check" "$fs"
    cmp "$WORK/check" "$r/$path"
    unlink "$WORK/check"
done

# MBR at sector 0, Rockchip loader at sector 64 and ext4 at 32 MiB.
loader="$OUT/uboot/u-boot-rockchip.bin"
test -s "$loader"
(( $(stat -c%s "$loader") <= (65536 - 64) * 512 ))
disk="$WORK/my-board.img"
truncate -s "$((32 + ROOT_MIB))M" "$disk"
printf 'label: dos\nstart=65536, size=%d, type=83, bootable\n' "$((ROOT_MIB * 2048))" | sfdisk "$disk"
dd if="$loader" of="$disk" bs=512 seek=64 conv=notrunc status=none
dd if="$fs" of="$disk" bs=1M seek=32 conv=sparse,notrunc status=none
sfdisk --verify "$disk"
cmp -n "$(stat -c%s "$loader")" "$loader" "$disk" 0 32768
cmp -n "$(stat -c%s "$fs")" "$fs" "$disk" 0 33554432
cd "$dest"
xz -T2 -3 -c "$disk" > "my-board-debian-$SUITE-$PHY.img.xz"
xz -t ./*.img.xz
sha256sum ./* > SHA256SUMS
sha256sum -c SHA256SUMS
