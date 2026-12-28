#!/bin/bash
set -euo pipefail
dir=$(dirname "$0")
r=$1
[[ -n $r && $r != / && -d $r/etc ]]
install -d "$r/usr/local/bin" "$r/etc/ssh/sshd_config.d" "$r/etc/systemd/journald.conf.d"
install -m 0755 "$dir"/tools/zeron-* "$r/usr/local/bin"
install -Dm644 "$dir/serial_log.py" "$r/usr/local/share/zeron/serial_log.py"
printf 'zeron\n' > "$r/etc/hostname"
printf '%s\n' "$2" > "$r/etc/zeron-flavour"
cat > "$r/etc/ssh/sshd_config.d/00-zeron.conf" <<'EOF'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
EOF
cat > "$r/etc/systemd/journald.conf.d/zeron.conf" <<'EOF'
[Journal]
Storage=persistent
SystemMaxUse=32M
RuntimeMaxUse=8M
SyncIntervalSec=30s
EOF
install -d -m 2755 "$r/var/log/journal"
sed -i '/ssh root@.*first login/d' "$r/etc/issue"
echo 'Zero N | Set local root password on UART. Run zeron-enroll for SSH.' >> "$r/etc/issue"
if [[ -f $r/boot/armbianEnv.txt ]]; then
    sed -i -e '/^fdtfile=/d' -e '/^verbosity=/d' "$r/boot/armbianEnv.txt"
    printf 'fdtfile=rockchip/rk3566-lubancat-zero-n.dtb\nverbosity=6\n' >> "$r/boot/armbianEnv.txt"
fi
