# 野火 LubanCat Zero N · 云端开发交接

2026-12-28（北京时间）｜[mini3006/project-zeron](https://github.com/mini3006/project-zeron) · 野火 LubanCat Zero N 网口版，RK3566、1 GB、TF 卡。

本记录基于已推送的代码和 GitHub Actions 构建结果，不包含本地未推送的修改。接手时请先核对最新提交和运行状态。

## 交接时的代码版本

[main · 6e56a17bcc0a538b24ce41fec93ee5495377b3e9](https://github.com/mini3006/project-zeron/commit/6e56a17bcc0a538b24ce41fec93ee5495377b3e9) 调整了托管虚拟机的 loop 分区、挂载预检和 Armbian 缓存。[板级检查 #8](https://github.com/mini3006/project-zeron/actions/runs/52229669047) 通过。查询时未发现开放的 Issue 或 PR。

## 构建与验证

| 成品与运行 | 构建提交 | GitHub 标注到期时间（北京时间） |
|---|---|---|
| [Armbian 和 Debian 13](https://github.com/mini3006/project-zeron/actions/runs/52229680698) · zeron-both-default | 6e56a17 | 2027-01-04 14:45 |
| [OpenWrt 25.12.7](https://github.com/mini3006/project-zeron/actions/runs/52218979152) · zeron-openwrt-default | 1cb1c02 | 2027-01-04 11:46 |

- Linux 的 multimedia、images 作业均成功，包含引导、内核、设备树、根文件系统检查和产物上传。未独立下载复验 Linux 包。GitHub 记录的 ZIP SHA-256 为 `b3d0eb8419e90491d07ae7788db7f3fe6ab6a5a8b68b6e08ac6cf77ab6004acd`。media 是中间包。
- OpenWrt 构建成功。本次在云端下载 ZIP 并核对 GitHub 摘要，逐项验证 SHA256SUMS，再用 [main 版本的检查脚本](https://github.com/mini3006/project-zeron/blob/6e56a17bcc0a538b24ce41fec93ee5495377b3e9/host/verify_openwrt.py) 验证 XZ、分区表、RK loader、U-Boot FIT 和板型标记，均通过。镜像 zeron-openwrt-25.12.7-default.img.xz 的 SHA-256 为 `de98381fbc4edd46e129f1f0c4894c290fc3decfae500c357278a9d500eee575`。本次仅作临时校验，未永久备份镜像。

## 接续顺序

1. 先核对 main 最新 SHA 和已有 Actions，避免重复构建。下载 Linux 成品时核对 ZIP 摘要和包内 SHA256SUMS。若需长期保留当前镜像，在到期前另行归档。
2. [README](https://github.com/mini3006/project-zeron/blob/main/README.md) 推荐 Armbian 作为调试主机。三套镜像均待实机验证。使用备用 TF 卡，保留原卡。记录 Debug 串口 1500000 8N1 启动日志、网口 DHCP、SSH 公钥登录及 zeron-info 结果。
3. 依照[调试指南](https://github.com/mini3006/project-zeron/blob/main/docs/bench.md)检查 USB 串口、摄像头和 Linux 多媒体功能。1 GB 板先跑单路低分辨率视频，记录内存、温度及丢包。异常参考[稳定性排查](https://github.com/mini3006/project-zeron/blob/main/docs/stability.md)。保留默认 PHY，只有读取到 0x937c4032 才对比 jl2xxx。

## 新增实验路径 my-board

在上述交接基线之上增加了 [my-board](boards/my-board/README.md) 和[仅手动触发的工作流](.github/workflows/my-board.yml)。原有三套镜像和构建入口保持不变。新路径使用 Debian 13 Minimal，可单独生成 U-Boot、内核与模块、DTB、根文件系统，也可在组件兼容时通过运行 ID 重新组装。

本轮只做静态检查及模拟产物校验，没有执行编译、重新打包或上板验证。下次接续时先核对仓库和新工作流的实际运行状态。首次构建需另行确认，不能将旧工作流的成功记录当作 my-board 已通过。
