#!/bin/bash
# Only fixtures, syntax and metadata. Never invoke make, dtc, or mmdebstrap.
set -euo pipefail
for f in boards/my-board/{*.sh,board.conf}; do bash -n "$f"; done
source boards/my-board/common.sh
OUT=$(mktemp -d "$WORK/fixtures.XXXXXXXX")
trap 'rm -rf -- "$OUT"' EXIT
PHY=default
fixture() {
    local name=$1 digest
    shift
    digest=$(fingerprint "$name")
    mkdir "$OUT/$name"
    (
        cd "$OUT/$name"
        for file in "$@"; do echo test > "$file"; done
        echo "inputs=$digest" > build.txt
        sha256sum -- * > SHA256SUMS
    )
    verify_component "$name"
}
reject() {
    if verify_component "$1" >/dev/null 2>&1; then
        echo "错误接受了无效的 $1 组件" >&2
        exit 1
    fi
}
fixture dtb rk3566-my-board.dtb phy.txt
fixture kernel Image modules.tar.xz kernel.config kernel.release
fixture uboot u-boot-rockchip.bin uboot.config
fixture rootfs rootfs.tar.xz rootfs.packages
PHY=jl2xxx
reject dtb
for name in kernel uboot rootfs; do verify_component "$name"; done
echo corrupt >> "$OUT/kernel/Image"
reject kernel
sed -i '/rootfs.packages/d' "$OUT/rootfs/SHA256SUMS"
reject rootfs
mv "$OUT/uboot/u-boot-rockchip.bin" "$OUT/uboot/missing"
reject uboot
echo '组件清单、输入匹配及异常拒绝检查通过'
