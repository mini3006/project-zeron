#!/bin/bash
# Run inside a Debian trixie container with arm64 binfmt on the hosted VM.
[[ $EUID == 0 ]]
arch-test arm64
r="$WORK/rootfs"
pkgs=$(paste -sd, "$BOARD_DIR/packages")
mmdebstrap --architectures=arm64 --variant=minbase --include="$pkgs" \
    "$SUITE" "$r" "deb https://deb.debian.org/debian $SUITE main" \
    "deb https://deb.debian.org/debian $SUITE-updates main" \
    "deb https://deb.debian.org/debian-security $SUITE-security main"
install -Dm755 -t "$r/usr/local/bin" tools/zeron-{info,enroll}
echo my-board > "$r/etc/hostname"
echo '127.0.1.1 my-board' >> "$r/etc/hosts"
echo 'LABEL=my-board / ext4 defaults,noatime 0 1' > "$r/etc/fstab"
install -d "$r/etc/systemd/network" "$r/etc/ssh/sshd_config.d" "$r/etc/systemd/journald.conf.d"
printf '[Match]\nType=ether\n\n[Network]\nDHCP=yes\n' > "$r/etc/systemd/network/20-wired.network"
printf '[Journal]\nSystemMaxUse=32M\nRuntimeMaxUse=8M\n' > "$r/etc/systemd/journald.conf.d/limits.conf"
ln -sf /run/systemd/resolve/stub-resolv.conf "$r/etc/resolv.conf"
cat > "$r/etc/ssh/sshd_config.d/00-my-board.conf" <<'SSH'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
SSH
# Match the existing project's serial onboarding. zeron-enroll generates
# fresh host keys and enables ssh only after the public key is installed.
systemctl --root="$r" disable ssh.service ssh.socket
systemctl --root="$r" enable systemd-networkd systemd-resolved serial-getty@ttyS2.service
echo 'root:1234' | chroot "$r" chpasswd
chroot "$r" chage -d 0 root
chroot "$r" dpkg-query -W > "$DEST/rootfs.packages"
rm -f "$r"/etc/ssh/ssh_host_* "$r/var/lib/systemd/random-seed"
: > "$r/etc/machine-id"
tar --numeric-owner --xattrs -C "$r" -cf - . | xz -T2 -3 > "$DEST/rootfs.tar.xz"
