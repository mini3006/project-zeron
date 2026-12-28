#!/bin/bash
# Build Debian directly from Debian repositories; reuse the freshly built
# board firmware, boot files, modules and hardware tools only.
source scripts/sources.sh
src=$1
disk=$2
r="$WORK/debian"
pkgs=$(xargs < board/packages | tr ' ' ',')
mmdebstrap --architectures=arm64 --variant=minbase \
    --include="$pkgs,systemd-sysv,systemd-resolved,udev,iproute2,iputils-ping,procps,dbus,passwd,login,util-linux,bash,rsync,libstdc++6,libgcc-s1" \
    trixie "$r" 'deb https://deb.debian.org/debian trixie main' \
    'deb https://deb.debian.org/debian trixie-updates main' \
    'deb https://deb.debian.org/debian-security trixie-security main'
for path in boot usr/lib/modules usr/lib/firmware usr/share/kray-som-rkc etc/kray-cam-3a; do
    if [[ -d "$src/$path" ]]; then mkdir -p "$r/$path"; cp -a "$src/$path/." "$r/$path/"; fi
done
install -Dm755 "$src/usr/sbin/kray-get-proprietary" "$r/usr/sbin/kray-get-proprietary"
cp -a "$src"/usr/bin/kray-cam-* "$r/usr/bin/"
cp -a "$src/etc/kray-cam-3a.conf" "$r/etc/"
cp -a "$src/usr/lib/systemd/system/kray-cam-3a.service" "$r/usr/lib/systemd/system/"
cp /src/media/*.deb "$r/tmp/"
chroot "$r" sh -ec 'dpkg -i /tmp/*.deb; ldconfig; rm /tmp/*.deb'
bash "$WORK/port/userpatches/zeron/provision.sh" "$r" debian
echo '127.0.1.1 zeron' >> "$r/etc/hosts"
echo 'root:1234' | chroot "$r" chpasswd
chroot "$r" chage -d 0 root
rm -f "$r"/etc/ssh/ssh_host_* "$r"/var/lib/systemd/random-seed
: > "$r/etc/machine-id"
mkdir -p "$r/etc/systemd/system/ssh.service.d" "$r/etc/systemd/network"
printf '[Service]\nExecStartPre=\nExecStartPre=/usr/bin/ssh-keygen -A\nExecStartPre=/usr/sbin/sshd -t\n' > "$r/etc/systemd/system/ssh.service.d/keys.conf"
printf '[Match]\nType=ether\n\n[Network]\nDHCP=yes\n' > "$r/etc/systemd/network/20-wired.network"
ln -sf /run/systemd/resolve/stub-resolv.conf "$r/etc/resolv.conf"
systemctl --root="$r" enable systemd-networkd systemd-resolved serial-getty@ttyS2.service ssh
uuid=$(uuidgen)
echo "$uuid" > "$WORK/root.uuid"
echo "UUID=$uuid / ext4 defaults,noatime 0 1" > "$r/etc/fstab"
sed -i '/^rootdev=/d' "$r/boot/armbianEnv.txt"
echo "rootdev=UUID=$uuid" >> "$r/boot/armbianEnv.txt"
truncate -s 5184M "$WORK/debian.img"
sgdisk -o -n 1:65536:+5G -t 1:8300 "$WORK/debian.img"
# Skip MBR/GPT. Copy only RK loader region before the first partition.
(( $(sfdisk -J "$disk" | python3 -c 'import sys,json; print(json.load(sys.stdin)["partitiontable"]["partitions"][0]["start"])') >= 32768 ))
dd if="$disk" of="$WORK/debian.img" bs=512 skip=64 seek=64 count=32704 conv=notrunc status=none
