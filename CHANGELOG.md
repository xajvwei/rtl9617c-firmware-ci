# xajvwei/rtl9617c-firmware-ci 变更记录

> 工作流 `.github/workflows/release.yml` 版本演进（仅记录本仓库自 fork 后的定制，最后更新 2026-12-12）

## v14（2026-12-12）— CPU 温度 + 扩展 kmod

- **CPU 温度显示**：自带精简 `/sbin/tempinfo`（`files/sbin/tempinfo` overlay，读 taurus thermal_zone `/sys/class/thermal/thermal_zone*/temp` 毫度转 °C），LuCI 首页「状态 → 系统」区显示 `CPU: xx.x°C`。
  - 背景：驱动 `taurus-thermal` 已编入内核且 DTS 有 `cpu-thermal` zone，但 `/sbin/tempinfo` 由 autocore 提供、其 Makefile 仅在 ipq/mediatek/qualcommax 安装，rtl9617c 不覆盖，故固件原无此文件。
- **扩展 kmod 依赖**（仅内核模块，不编软件本体，供后期 `apk/opkg` 安装 OpenClash / WireGuard / Tailscale / VNT 等）：
  - OpenClash：`kmod-nft-redir`、`kmod-nft-queue`、`kmod-nfnetlink`、`kmod-nfnetlink-queue`、`kmod-ipt-nfqueue`、`kmod-sched-connmark`、`kmod-sched-ctinfo`、`kmod-sched`
  - VPN 隧道：`kmod-wireguard`、`kmod-gre`、`kmod-gre6`、`kmod-vxlan`、`kmod-geneve`、`kmod-ip-vti`、`kmod-l2tp`
  - NAT 辅助：`kmod-nf-nathelper`、`kmod-nf-nathelper-extra`
  - 虚拟网卡：`kmod-veth`
  - 说明：Tailscale 为纯用户态（依赖 `kmod-tun` + ca-bundle 已覆盖），VNT 走 tun+转发不需额外 kmod，故不编入本体。

## v12（2026-12-12）— IPTV/FTTR 中文包、emoji MOTD、FTTR 修复

- **IPTV v2 中文包**：显式选入 `CONFIG_PACKAGE_luci-i18n-rtl9617c-iptv-v2-zh-cn=y` 并加入硬校验。背景：v9 中 `luci-app-rtl9617c-iptv-v2` 已入但其语言包未选（po/zh_Hans 存在），导致 Fusion 界面部分英文。
- **FTTR 修复**（同 v10）：机型判断改 `matrix.profile`（原 `steps.params.outputs.profile` 不存在恒空，分支从未执行）；显式锁定 `CONFIG_FTTR_PLATFORM_TIANYI_TYFZA1=y`；新增 FTTR 复核段（软警告），同版补 `luci-i18n-rtl9617c-fttr-zh-cn`。
- **MOTD**：保留 emoji 风格（🕒⏱️🖥️🧠🎯🔒📂⚡💾📝🗂️🌐，↑↓），统一 `%-18s` 两列对齐；运行时长改「天/小时/分钟」；系统时间改中文紧凑格式 `YYYY-MM-DD ddd HH:MM:SS CST`；颜色改由 printf 格式串解释（兼容 ash/dash）；`openwrt_release` 缺失时不再只因 echo 报错退出。

## v11（2026-12-12）

- 仅 IPTV v2 中文包显式选入（初版）。

## v10（2026-12-12）

- FTTR profile 修复 + choice 锁定 + 复核段（不含中文包）。

## v9（2026-12-12）— 基线定制

- 移除 SmartDNS 内置（保留运行时依赖 `libopenssl` 与相关 kmod），回滚 uci-defaults 的 SmartDNS 上游块；移除 NAS（samba4）。
- 新增上游 LuCI 应用：pon / pe / iptv-v2 / qos-v2。
- LuCI/uhttpd/Argon/中文强制启用 + 硬校验；`PARTSIZE=128`；文件名/Release 按北京时间 `YYYYMMDDHHMM`；每日定时编译（UTC 22:00 = 北京次日 06:00，同步 04:00 之后）；构建失败不发布、前一天 Release 保留。
- 时区 `CST-8` / `Asia/Shanghai`、默认中文、Argon 默认主题（uci-defaults v2）。
