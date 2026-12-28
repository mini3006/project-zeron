#!/bin/bash
setup_port
kernel_sources "linux-rockchip-$KERNEL_REV/arch/arm64/boot/dts/rockchip" \
               "linux-rockchip-$KERNEL_REV/include/dt-bindings"
flags=()
if [[ $PHY == jl2xxx ]]; then flags+=(-DMY_BOARD_JL2XXX); fi
dtb="$DEST/rk3566-my-board.dtb"
cpp -nostdinc -undef -D__DTS__ "${flags[@]}" -x assembler-with-cpp \
    -I "$UP/kernel/rk35xx-vendor-6.1/dt" -I "$WORK/linux/include" \
    -I "$WORK/linux/arch/arm64/boot/dts/rockchip" "$BOARD_DIR/rk3566-my-board.dts" |
    dtc -q -@ -I dts -O dtb -o "$dtb"
[[ $(fdtget "$dtb" / model) == "EmbedFire LubanCat Zero N" ]]
mmc=$(fdtget "$dtb" /aliases mmc1)
[[ $(fdtget -t u "$dtb" "$mmc" max-frequency) == 50000000 ]]
mac=$(fdtget "$dtb" /aliases ethernet0)
timing="$(fdtget -t u "$dtb" "$mac" tx_delay) $(fdtget -t u "$dtb" "$mac" rx_delay)"
case "$PHY:$timing" in
    "default:36 8"|"jl2xxx:8 1") echo "$PHY" > "$DEST/phy.txt" ;;
    *) exit 1 ;;
esac
