part uuid ${devtype} ${devnum}:2 rootid
setenv bootargs "root=PARTUUID=${rootid} rw rootwait console=ttyS2,1500000n8 earlycon=uart8250,mmio32,0xfe660000 loglevel=6"
if load ${devtype} ${devnum}:1 ${kernel_addr_r} /Image; then
    if load ${devtype} ${devnum}:1 ${fdt_addr_r} /rk3566-lubancat-zero-n.dtb; then
        booti ${kernel_addr_r} - ${fdt_addr_r}
    fi
fi
