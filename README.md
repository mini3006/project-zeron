# project-zeron

**野火 LubanCat Zero N 网口版 · RK3566 · 1GB · TF 卡**

[![板级检查](https://github.com/mini3006/project-zeron/actions/workflows/check.yml/badge.svg)](https://github.com/mini3006/project-zeron/actions/workflows/check.yml)

[构建 Armbian 或 Debian](https://github.com/mini3006/project-zeron/actions/workflows/linux.yml) · [构建 OpenWrt](https://github.com/mini3006/project-zeron/actions/workflows/openwrt.yml) · [调试与摄像头](docs/bench.md) · [排查死机与重启](docs/stability.md)

用一块低功耗板连接开发电脑、USB 调试器、被测设备和摄像头。构建过程不依赖野火成品镜像。**所有镜像都是实验版本，需在 1GB 实机完成启动和压力测试。** 板级检查只验证源码、设备树和依赖，整盘镜像结果见相应 Actions 运行记录。

## 选择镜像

| 系统 | 构建方式 | 主要用途 |
|---|---|---|
| Armbian · Debian 13 CLI | Armbian 构建框架，Rockchip 6.1，项目专用设备树 | 首选调试主机。支持 RKNN 安装、MPP、RGA、FFmpeg、GStreamer、USB UVC 和可选 MIPI CSI |
| Debian 13 | mmdebstrap 从 Debian 软件源独立构建根文件系统，共用上述内核、引导文件和板级工具 | 需要自行管理服务和软件包的项目 |
| OpenWrt 25.12.7 | 官方 ImageBuilder 的 Rockchip armv8 内核及软件包，单独编译 U-Boot 2025.10 和 0N DTB | 单网口网络实验、USB 串口、UVC、FFmpeg 软件处理。没有移植 RKNN、MIPI ISP 或 MPP |

三套系统通过更换 TF 卡选择。单板同时跑网络、视频和调试服务时，建议从一条低分辨率视频流开始，监测内存、温度和串口丢包。编译大型项目与转换模型留在电脑或云端。

## 独立板级配置 my-board（实验）

[my-board 使用说明](boards/my-board/README.md) · [手动工作流](.github/workflows/my-board.yml)

面向同一块 Zero N 的 Debian 13 Minimal，可分别构建 U-Boot、内核与模块、设备树和根文件系统，也可复用这条工作流的已有组件组装 TF 卡镜像。当前尚未编译或上板验证。下文的三套原有镜像仍使用各自的构建入口。

## 手动构建与下载

1. 打开上方构建链接，选 **Run workflow** 和 `main`。Linux 构建可选 `both`、`armbian`、`debian`。只选 Debian 时也会先编译 Armbian 的板级组件。
2. `phy` 默认选 `default`。只有确认 PHY ID 为 `0x937c4032` 时才对比 `jl2xxx`。两组时序还需上板验证。不要依据购买年份猜测。
3. 成功后，在本次运行页面底部 **Artifacts** 下载 `zeron-*`，解开 ZIP。`media-*` 是中间软件包，不能烧录。成品保留 7 天。在解压目录运行以下命令，或在 Windows 用 `Get-FileHash` 对比 SHA-256。

```sh
sha256sum -c SHA256SUMS
xz -dk zeron-*.img.xz
```

4. 使用备用 TF 卡，保留原卡。核对卡盘符后，用支持整盘写入的工具写入选中的单个 `.img`，执行写后校验。建议用 16GB 或更大的卡。禁止当成 Rockchip `update.img` 或在路由器里当作 `sysupgrade` 包使用。

在 Windows 或 Linux 上还可执行 `python host/verify_openwrt.py 路径/zeron-openwrt-25.12.7-default.img.xz`。保留与压缩包同目录的 `SHA256SUMS`。这个工具只读文件，检查 400 MiB OpenWrt 盘的校验和、分区表、两级引导和板型标记。

## 第一次启动

先在隔离网络通过 0N 的 Debug 串口操作，参数 **1500000 8N1**。供电口和 USB Host 口均为 Type-C，按丝印区分。参考[硬件手册](https://doc.embedfire.com/linux/rk356x/quick_start/zh/latest/quick_start/lubancat/lubancat-zero.html)。

- **Armbian / Debian** 本机串口以 `root` 和临时密码 `1234` 登录并立即改密。运行 `zeron-enroll` 创建 `bench` 用户，粘贴开发电脑的 SSH **公钥**。SSH 禁止远程 root 和密码登录。用 `ip -br addr` 查地址，随后从电脑执行 `ssh bench@板卡地址`。首次连接核对主机密钥。
- **OpenWrt** 首次在串口执行 `passwd`，将 SSH 公钥写入 `/etc/dropbear/authorized_keys`，权限设为 600。LAN 通过 DHCP 获取地址，禁止 SSH 密码登录，未开启 DHCP 服务。保留串口直到确认可通过密钥登录。
- 在板上执行 `zeron-info`。Linux 版本还可运行 `sudo zeron-check` 做硬件编码、工具和 NPU 自检。看到 SKIP 或 FAIL 时按[调试指南](docs/bench.md)逐项排查。

## 构建来源与维护

- [Armbian build](https://github.com/armbian/build/tree/8de11a017f7f05a82c77850f8322928cb6a3b70c) 及 [Edgelabsolutions 的 RK3566 适配](https://github.com/Edgelabsolutions/rk3566-os/tree/ee56344e772671c761bf1f78ae26285ce1fe6733)提供基础构建钩子、内核补丁、U-Boot 配置和多媒体工具。内部仍有 `kray-som-rkc` 名称，启动文件选择 0N 的 DTB。衍生板专用的 Hailo 和相机配置已移除。
- [野火 0N 硬件描述](https://github.com/LubanCat/kernel/blob/d841bee35630aca69cdc4d71089c82761bfeb023/arch/arm64/boot/dts/rockchip/rk3566-lubancat-0.dts)和 [0N 扩展清单](https://github.com/LubanCat/kernel/blob/d841bee35630aca69cdc4d71089c82761bfeb023/arch/arm64/boot/dts/rockchip/uEnv/rk356x/uEnvLubanCatZN.txt)供 CSI 电源、复位与引脚复用参考。构建使用带校验的 Rockchip DDR、BL31 固件。RKNN 运行库由用户按许可在板端安装。SEGGER 专有软件和个人密钥不进仓库。
- [OpenWrt 官方构建资源](https://downloads.openwrt.org/releases/25.12.7/targets/rockchip/armv8/)提供通用内核与软件包。以相同 SoC 的 `radxa_zero-3e` 解析软件包，仅提取共用内核和根分区，重新生成分区表、引导文件与 0N 的设备树，不保留模板板的引导器和升级元数据。
- 更新板级内核时应连同模块、设备树和引导脚本一起验证。先在备用卡测试，避免用通用内核包覆盖自定义支持。固定的源码版本见 `scripts/sources.sh` 和各构建脚本，软件源中的用户态更新会随时间变化。
