# 把 0N 用作调试主机

建议先用 Armbian，按下图布线。开发电脑保留源码、IDE、构建产物和 SSH 私钥。0N 负责连接实物、记录日志和执行短测试。GitHub Actions 只在云端编译镜像。

```text
开发电脑 ── 有线局域网 / SSH ── 0N
    │                         ├─ USB 2.0 Host ── 独立供电 Hub
    │                         │                   ├─ USB 转串口 ── 被测板
    │                         │                   ├─ J-Link / CMSIS-DAP ── MCU
    │                         │                   └─ UVC 摄像头
    │                         ├─ MIPI CSI ── 可选相机
    │                         └─ 40Pin ── 经核对的传感器或接口板
    └─ 单独 USB 转串口 ── 0N 自身 Debug 串口
```

先按[接口手册](https://doc.embedfire.com/linux/rk356x/quick_start/zh/latest/quick_start/40pin/40pin.html)核对板号、信号电平和引脚复用。使用不会向上游倒灌的有源 Hub，板卡和被测设备各自供电。普通 TTL 串口先确认电平并共地，避免接入电源脚。RS-232、RS-485 和 CAN 需要匹配的收发器或 USB 适配器。J-Link 的目标参考电压接法以探针和目标板手册为准。

## 与开发电脑和助手配合

在电脑的 SSH 配置中给板卡起别名 `zeron`，指定实际地址、用户 `bench` 和本机私钥。在板上就绪、电脑可达且当前会话获准使用 SSH 后，可以让助手执行具体任务，例如读取设备列表、分析一段启动日志、比较两版固件运行结果。每次操作应指定被测板和接口。连接探针、停核、复位和写入 Flash 会影响目标，先确认目标与调试计划。无需把设备注册为公开仓库的自托管运行器。

```bash
ssh zeron zeron-info
ssh zeron 'ls -l /dev/serial/by-id/; lsusb'
ssh zeron 'v4l2-ctl --list-devices; gpioinfo'
```

项目本身没有常驻的远程代理。不要把 SSH、OpenOCD 或视频服务直接暴露到互联网。需要看画面时使用 SSH 传输，日志和图片存本地。

## 串口记录

登录 0N，使用 `/dev/serial/by-id/` 下的稳定设备名。先停掉占用同一串口的终端。以下示例中替换串口名和波特率。

```bash
python3 /usr/local/share/zeron/serial_log.py /dev/ttyUSB0 --baud 115200 --output target.log
```

记录器只读，支持 UTC 毫秒时间戳、串口断开重连和日志轮换。每份上限 8 MiB，保留三份历史。不要将带有密码、私钥、个人信息的原始日志提交到公开仓库。交互调试可用 `picocom -b 115200 /dev/ttyUSB0`。

## J-Link 与 SWD

以下仅演示已确认型号的 STM32F4 目标。替换目标前先核对 OpenOCD 的 `target/*.cfg`。被测板处于安全停机状态后，在 0N 上运行第一条命令。在电脑另外两个终端依次执行后两条。

```bash
zeron-probe jlink stm32f4x
ssh -N -L 127.0.0.1:3333:127.0.0.1:3333 zeron
arm-none-eabi-gdb firmware.elf -ex 'target extended-remote localhost:3333'
```

工具只在板端回环地址监听，禁用 Telnet 和 Tcl，默认 SWD 1 MHz。退出时结束 OpenOCD 与 SSH 隧道。某些目标在连接调试器时就会停核。请勿直接套用到带电机或功率输出的设备。若当前探针固件需要专有功能，可按许可从 [SEGGER](https://www.segger.com/downloads/jlink/) 获取 Linux ARM64 软件。OpenOCD 支持情况参考[适配器文档](https://openocd.org/doc-release/html/Debug-Adapter-Configuration.html)。

## USB 摄像头

先列设备与格式，确认对应节点确实支持 MJPEG。以下命令在开发电脑的 Bash 终端执行，替换实际视频节点。Windows 旧版 PowerShell 对二进制管道可能转码，可使用 Git Bash 或 WSL。

```bash
ssh zeron 'v4l2-ctl -d /dev/video0 --list-formats-ext'
ssh -T zeron zeron-camera jpeg /dev/video0 > frame.jpg
ssh -T zeron zeron-camera mjpeg /dev/video0 | ffplay -f mjpeg -i -
```

优先用带 MJPEG 输出的 UVC 相机观察 LCD、指示灯、机械动作。相机与调试器共享 USB 2.0 带宽，先从 720p、低帧率试起。相机不能替代测量电源跌落的示波器或解析高速时序的逻辑分析仪。

## MIPI CSI 与 40Pin

按[相机手册](https://doc.embedfire.com/linux/rk356x/quick_start/zh/latest/quick_start/camera/camera.html)核对连接器、模块板、线序和镜头规格。断电接排线。下面仅适用与 0N 参考接线相同的模组。传感器型号相同也可能有不同的时钟或通道数。

| 可选模块 | 在 `overlays` 中添加的名称 |
|---|---|
| OV8858 | `zeron-csi0-ov8858-1632x1224-30fps` |
| IMX415 | `zeron-csi0-imx415-3840x2160-15fps` |
| GC2053 | `zeron-csi0-gc2053-1920x1080-30fps` |
| GC4653 | `zeron-csi0-gc4653-2560x1440-30fps` |
| 40Pin 扩展 | `zeron-i2c3-m0`、`zeron-spi3-m1`、`zeron-uart8-m0`、`zeron-pwm12-m1` |

备份 `/boot/armbianEnv.txt`，确认 `/boot/dtb/rockchip/` 下存在相应 DTB 和 overlay。以 IMX415 为例，替换该文件原有的 `fdtfile`，在唯一的 `overlays` 行中保留其他不冲突的选项。同一时间只启用一款 CSI 相机。仅启用 40Pin 外设时保留默认 DTB。

```ini
fdtfile=rockchip/rk3566-lubancat-zero-n-csi.dtb
overlays=zeron-csi0-imx415-3840x2160-15fps
```

重启后运行 `v4l2-ctl --list-devices` 和 `media-ctl -d /dev/media0 -p`，找到连接到 RKISP 的实际 media 节点，检查 sensor → D-PHY → ISP → mainpath。确认支持 NV12 后可在电脑上执行以下命令，把 `/dev/video0` 换为 mainpath 节点。

```bash
ssh -T zeron zeron-camera h264 /dev/video0 | ffplay -f h264 -i -
```

设备树中的模式名称是选型提示，实际输出需通过 V4L2 协商。曝光、白平衡、调焦和 IQ 标定要按实物验证。没有启用用于其他板卡的自动曝光服务。

## NPU 与硬件编解码

两套 Linux 镜像使用 Rockchip BSP 6.1。先运行 `sudo zeron-check` 检查 MPP 编解码插件和合成帧硬编码。首次装 RKNN 时，阅读许可后再决定是否接受。

```bash
sudo kray-get-proprietary rknn
sudo /usr/share/kray-som-rkc/npu-test/run.sh
sudo zeron-check
```

[RKNN Toolkit2](https://github.com/airockchip/rknn-toolkit2) 在电脑上将模型转换为 RK3566 适配的 RKNN 文件。板端可尝试数码管、LED 状态或特定故障灯识别。稳定性验证阶段先单独测 NPU，再一起运行相机和编码。
