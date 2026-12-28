#!/bin/bash
# Prepare the pinned, tested build hooks without the derivative's PCIe AI card.
source scripts/sources.sh
setup_port
cfg="$UP/config/boards/kray-som-rkc.csc"
test "$(grep -c '^function .*__kray_som_rkc_hailo.*()' "$cfg")" = 2
sed -i -e '/^function .*__kray_som_rkc_hailo.*() {$/,/^}$/d' \
       -e '/^function .*__kray_som_rkc_rpi_camera_drivers() {$/,/^}$/d' \
       -e '/^function .*__kray_som_rkc_camera_drivers() {$/,/^}$/d' \
       -e '/chroot_sdcard systemctl enable kray-cam-3a.service/d' \
       -e 's|^BOOT_FDT_FILE=.*|BOOT_FDT_FILE="rockchip/rk3566-lubancat-zero-n.dtb"|' "$cfg"
! grep -q 'opts_n+=.*VIDEO_IMX415' "$cfg" || exit 1
grep -Fxq 'BOOT_FDT_FILE="rockchip/rk3566-lubancat-zero-n.dtb"' "$cfg"
cp -a board "$UP/zeron"
cp -a tools "$UP/zeron/"
cp host/serial_log.py "$UP/zeron/"
cat board/bench.csc >> "$cfg"
bash -n "$cfg"
dt="$UP/kernel/rk35xx-vendor-6.1/dt"
over="$UP/overlay/rk35xx-vendor-6.1"
# Keep derivative overlays out of the boot menu. Its CSI pinout is different.
mkdir -p "$WORK/derivative-overlays"
mv "$over"/kray-som-rkc-*.dts "$WORK/derivative-overlays/"
cat board/zeron.dtsi >> "$dt/$DT.dts"
if [[ $PHY == jl2xxx ]]; then cat board/jl2xxx.dtsi >> "$dt/$DT.dts"; fi

# The derivative's camera wiring is different. Use Zero's GPIO0_C6, C3, C4
# and its CSI0 graph, with sensors off until the user selects a matching one.
url=https://raw.githubusercontent.com/LubanCat/kernel/d841bee35630aca69cdc4d71089c82761bfeb023/arch/arm64/boot/dts/rockchip
get_dts() { curl -fsSL --retry 4 --retry-all-errors "$url/$1" -o "$2"; }
get_dts rk3566-lubancat-0.dts "$WORK/zero.dts"
get_dts rk3568-lubancat-csi2.dtsi "$WORK/csi.dtsi"
python3 scripts/camera.py "$WORK" "$dt/$DT.dts" "$dt/$DT-csi.dts"
for ov in csi0-ov8858-1632x1224-30fps csi0-imx415-3840x2160-15fps csi0-gc2053-1920x1080-30fps csi0-gc4653-2560x1440-30fps uart8-m0 i2c3-m0 spi3-m1 pwm12-m1; do
    get_dts "overlay/rk356x-lubancat-$ov-overlay.dts" "$over/zeron-$ov.dts"
done
grep -Fq 'CONFIG_ROCKCHIP_RKNPU=y' "$UP/config/kernel/linux-rk35xx-vendor.config"
