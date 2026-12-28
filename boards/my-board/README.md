# my-board · LubanCat Zero N 网口版

面向 RK3566、1 GB 内存和 TF 启动。第一阶段只提供 Debian 13 Minimal（arm64）。本目录是直接调用上游构建工具的板级配置，不能直接向 Armbian 传递 `BOARD=my-board`。原有 Armbian、Debian 和 OpenWrt 工作流保持独立。

**状态：尚未编译、烧录或实机验证。** 交接记录中的成功运行均属于原方案。现有整盘镜像及 `media-*` 包不能作为这里的组件输入。此版本不包含原方案的 MPP、RKNN 用户库、CSI 变体和摄像头初始化服务。

## 手动选择目标

[工作流](../../.github/workflows/my-board.yml) 仅接受 `workflow_dispatch`，作业仅在 `main` 上执行。工作流进入默认分支后，在 GitHub Actions 选择 **my-board · Zero N Debian 13**，选择分支、目标和 PHY。默认目标是 `dtb`。首次验证建议先检查设备树。每个成品保留 7 天。

| target | 工作内容 | 下载内容 |
|---|---|---|
| `uboot` | 应用固定版本的 RK3566 适配补丁和本板启动配置 | `my-board-uboot` 内含 `u-boot-rockchip.bin`、最终配置 |
| `kernel` | 编译 Rockchip 6.1 内核及同版本模块 | `my-board-kernel` 内含 `Image`、`modules.tar.xz`、版本及配置 |
| `dtb` | 仅提取内核 DTS 和绑定头文件，编译并检查板型、TF 时钟、PHY 时序 | `my-board-dtb` 内含 `rk3566-my-board.dtb`、`phy.txt` |
| `rootfs` | 用 mmdebstrap 从 Debian 软件源生成最小用户空间 | `my-board-rootfs` 内含 `rootfs.tar.xz`、软件包清单 |
| `all` | 并行构建四个组件，全部通过后组装 | 四份组件和一份完整镜像 |
| `image` | 下载既有组件并组装，无需编译或重新生成根文件系统 | `my-board-debian-trixie-<phy>` 内含 `.img.xz`、组件记录、软件包清单和 SHA256SUMS |

只有整盘镜像可直接解压后写入 TF 卡。单个组件不具备独立启动能力。

## 避免重复构建

仅 `image` 需要填写 `run_ids`。按 **uboot,kernel,dtb,rootfs** 的顺序填写四个 GitHub 运行 ID，用英文逗号分隔。ID 取自运行页面地址中 `/actions/runs/` 后的数字，不能用工作流序号或产物 ID。

例如，假设 `all` 的运行 ID 是 `10001`，随后只改了设备树，单独运行 `dtb` 的 ID 是 `10002`。选择 `image`，填写 `10001,10001,10002,10001`，PHY 选择与新 DTB 一致。若四个组件均来自同一次运行，可以重复填写同一个 ID 四次。

- 只接受本仓库、同一工作流、`main` 上成功的手动运行。缺失、过期、清单不完整、摘要或配置不匹配会终止组装，不自动重编。
- [common.sh](common.sh) 对每个组件计算输入摘要。板级公共配置、公共脚本或运行环境脚本变动会使四项都失效。独立配置和脚本只影响对应组件，PHY 只影响 DTB。实际 Debian 软件源、托管环境和工具链可能随时间变化，摘要不能保证重编后逐字节相同。
- `image` 使用已有的内核和配套模块，保留根文件系统的 UID/GID。产物内 `components.txt` 记录各组件的提交、输入摘要、文件摘要和组装版本。过期前请另行归档需保留的成品。

## 启动链和定制位置

| 文件 | 维护内容 |
|---|---|
| [board.conf](board.conf)、[公共来源](../../scripts/sources.sh) | 固定内核提交、U-Boot 版本和校验值、第三方适配提交、Debian 套件及根分区容量 |
| [uboot.config](uboot.config)、[uboot.sh](uboot.sh) | 复用固定版本的 Kray RK3566 SPL、PMIC 与 U-Boot 板型，生成本地 defconfig。DDR 与 BL31 仍为校验过的 Rockchip 二进制文件 |
| [kernel.config](kernel.config) | 在 rockchip_linux_defconfig 上合并选项。无 initramfs，TF、分区、ext4 和串口等启动依赖须内建 |
| [rk3566-my-board.dts](rk3566-my-board.dts) | 继承固定版本的 Zero N 接线描述及仓库已有 50 MHz TF 配置。仅确认 PHY ID 为 `0x937c4032` 后才尝试 `jl2xxx` |
| [packages](packages)、[rootfs.sh](rootfs.sh) | 软件包、DHCP、SSH、调试串口和板端工具 |
| [image.sh](image.sh) | MBR、引导区、ext4 根分区和打包检查 |

磁盘采用 512 字节扇区。引导程序从扇区 64 写入，第一个分区从扇区 65536（32 MiB）开始，默认 3072 MiB。U-Boot 的 TF 别名为 `mmc 0`，从第一分区加载 `/boot/Image` 和 `/boot/rk3566-my-board.dtb`，通过 PARTUUID 指定根分区。内核设备树的 TF 别名为 `mmc1`，启动参数不依赖 Linux 的设备编号。组装过程使用普通文件，不挂载分区。

## 验证

在仓库根目录执行 `bash boards/my-board/check.sh` 可检查脚本语法和模拟产物的接受与拒绝逻辑。此检查不下载源码也不编译。正式构建脚本仅面向一次性的 GitHub 托管运行器。

首次有成品后，解开下载的 ZIP，运行 `sha256sum -c SHA256SUMS`，解压 `.img.xz` 并只写入备用 TF 卡。保留原卡，先接 Debug 串口（1500000 8N1），记录 DDR、U-Boot、内核挂载根分区及登录过程。串口使用 `root` 和临时密码 `1234`，首次登录强制改密。检查 `zeron-info`、`ip -br addr`、`uname -r` 和 `findmnt /`。运行 `zeron-enroll` 导入开发电脑公钥并开启 SSH。再按[稳定性指南](../../docs/stability.md)分阶段测试。
