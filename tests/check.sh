#!/bin/bash
set -euo pipefail
for f in scripts/*.sh tools/zeron-* board/*.sh board/*.csc openwrt/firstboot; do bash -n "$f"; done
for f in openwrt/firstboot tools/zeron-info; do dash -n "$f"; done
python3 -m compileall -q scripts tools
python3 -m unittest discover -s tests -v
source scripts/port.sh
mkdir -p "$WORK/testroot/etc" "$WORK/testroot/boot"
touch "$WORK/testroot/etc/issue" "$WORK/testroot/boot/armbianEnv.txt"
bash "$UP/zeron/provision.sh" "$WORK/testroot" armbian
test -x "$WORK/testroot/usr/local/bin/zeron-probe"
test -s "$WORK/testroot/usr/local/share/zeron/serial_log.py"
grep -Fx 'fdtfile=rockchip/rk3566-lubancat-zero-n.dtb' "$WORK/testroot/boot/armbianEnv.txt"
kernel=453efc7fb4ab346541693620d21e3cc4b73b8d3c
mkdir -p "$WORK/linux"
curl -fsSL --retry 3 "https://codeload.github.com/armbian/linux-rockchip/tar.gz/$kernel" |
    tar -C "$WORK/linux" -xz --strip-components=1 \
        "linux-rockchip-$kernel/arch/arm64/boot/dts/rockchip" \
        "linux-rockchip-$kernel/include/dt-bindings"
compile_dt() {
    cpp -nostdinc -undef -D__DTS__ -I "$dt" -I "$WORK/linux/include" \
        -I "$WORK/linux/arch/arm64/boot/dts/rockchip" -x assembler-with-cpp "$1" |
        dtc -q -@ -I dts -O dtb -o "$2"
}
for variant in "$DT" "$DT-csi"; do
    compile_dt "$dt/$variant.dts" "$WORK/$variant.dtb"
    [[ $(fdtget "$WORK/$variant.dtb" / model) == "EmbedFire LubanCat Zero N" ]]
    node=$(fdtget "$WORK/$variant.dtb" /aliases mmc1)
    [[ $(fdtget -t u "$WORK/$variant.dtb" "$node" max-frequency) == 50000000 ]]
    npu=$(fdtget "$WORK/$variant.dtb" /__symbols__ rknpu)
    [[ $(fdtget "$WORK/$variant.dtb" "$npu" status) == okay ]]
done
for overlay in "$over"/zeron-*.dts; do
    echo "Testing $(basename "$overlay")"
    compile_dt "$overlay" "$WORK/test.dtbo"
    variant=$DT
    if [[ $overlay == *zeron-csi0* ]]; then variant=$DT-csi; fi
    fdtoverlay -i "$WORK/$variant.dtb" -o "$WORK/test.dtb" "$WORK/test.dtbo"
done
test "$(find "$over" -name 'zeron-*.dts' | wc -l)" = 8
echo 'Both vendor trees and all eight overlays compiled and applied.'
