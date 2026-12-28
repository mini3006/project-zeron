# 死机与自动重启的排查顺序

必须先区分整机停机、主动重启、内核崩溃和网络失联。症状本身不能定位到镜像。断电重启会清掉一部分现场，先从电脑接独立串口记录。

## 留住故障前的输出

用支持 1500000 波特率的 USB 转串口，将电脑接到 0N 的 Debug 口。只收日志时，确认电平后接板端 TX 到适配器 RX 并共地，不接适配器供电脚。开机前在电脑执行下列命令。替换实际 COM 端口，日志写到电脑。

```powershell
python -m pip install pyserial
python host/serial_log.py COM7 --baud 1500000 --output zeron.log
```

先用串口终端完成首次改密，再交给记录器。两者不能同时独占同一串口。故障出现时记下时间和负载。若还能登录，先记录 `uptime`、`zeron-info`、`free -h` 和 `ip -s link`。恢复后在 Armbian 或 Debian 查看上次启动记录。

```bash
sudo journalctl --list-boots
sudo journalctl -b -1 -k --no-pager | tail -150
sudo journalctl -b -1 --no-pager | tail -80
ls -la /sys/fs/pstore/
findmnt -T /var/log
```

journald 设置为持久化，目标上限 32 MiB。若 `/var/log` 另有内存盘、突然掉电或内核完全卡死，记录可能不完整。pstore 只有存在可用后端时才有内容。外接电脑的串口记录最有价值。初期不主动开启自动复位看门狗，先保留故障现场。

| 观察 | 下一步 |
|---|---|
| SSH 失联，串口能登录且 uptime 没清零 | 查链路、DHCP、交换机、网线和 RX/TX 错误，双向跑 iperf3 |
| 串口再次出现 DDR、U-Boot 横幅 | 确认发生复位。比较上次日志是否正常关机，有无 panic、watchdog、欠压或热保护线索 |
| 串口突然无输出，之后只有断电才能恢复 | 先断开全部外设，换独立电源和短线，换已验证的 TF 卡，必要时测板端电压和纹波 |
| 出现 MMC 超时、I/O 错误、EXT4 错误 | 备份数据，换可靠 TF 卡，保留 50 MHz 基线复测 |
| 出现 OOM kill 或温度持续升高 | 降低相机分辨率和并发，检查可用内存、CMA、散热。单个进程退出不等于整机复位 |

## 建立可重复的基线

1. 原卡封存。用符合[手册](https://doc.embedfire.com/linux/rk356x/quick_start/zh/latest/quick_start/lubancat/lubancat-zero.html)的稳定 5V/3A 电源和短线。第一轮只接网线和调试串口，不接 Hub 或相机。
2. 记录镜像 SHA-256、板号、内存识别结果、PHY ID。先做 10 次断电冷启动和 10 次软件重启，每次冷启动前正常关机。确认以太网可用，和开机前的串口记录对齐。
3. 分别测试 CPU、内存、网络和存储。可从 `stress-ng --cpu 2 --vm 1 --vm-bytes 128M --timeout 10m --metrics-brief` 开始。观察温度、OOM 和错误计数，异常时中止。TF 卡避免无界写入。
4. 每次只增加一个变量，依次加入有源 Hub、串口、调试探针、相机、MPP、NPU。最后做 24 小时实际负载测试，统计非计划重启次数、丢帧、串口中断和网卡错误。短测通过不能证明长期稳定。
5. 对照试验时固定电源、卡、散热和工作负载。若系统和卡同时更换后恢复，只能说明这套组合更可靠。可参考 [Armbian 故障排查](https://docs.armbian.com/user-guide/troubleshooting/)。

## 网口时序

`zeron-info` 查询 PHY ID。默认时序 TX/RX 为 `0x24/0x08`，对应 RTL8211F 的参考值。确认 JL2XXX ID `0x937c4032` 后，才建议编译 `jl2xxx` 选择 `0x08/0x01` 做对照。依据为[野火驱动](https://github.com/LubanCat/kernel/blob/d841bee35630aca69cdc4d71089c82761bfeb023/drivers/net/ethernet/stmicro/stmmac/dwmac-rk.c#L2977-L3052)和[板级时序表](https://github.com/LubanCat/kernel/blob/d841bee35630aca69cdc4d71089c82761bfeb023/arch/arm64/boot/dts/rockchip/rk3566-lubancat-0.dts#L344-L381)。这个设置主要影响网络，尚无证据证明它会导致这里的整机死机和自动重启。
