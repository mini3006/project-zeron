# project-zeron

野火 LubanCat Zero N 网口版，RK3566，1GB，TF 卡。用于嵌入式开发、串口记录、摄像头和远程调试。仅提交构建脚本与文档，使用独立开源构建流程。镜像在完成实机验证前均为实验版本。

[构建 OpenWrt](https://github.com/mini3006/project-zeron/actions/workflows/openwrt.yml) · [构建记录](https://github.com/mini3006/project-zeron/actions)

OpenWrt 的唯一网口默认通过 DHCP 获取地址，不提供 DHCP 服务。首次从本机调试串口登录，执行 `passwd`，按需配置 Dropbear 公钥。不要把测试板直接连到公网。
