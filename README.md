# rtl9617c-firmware-ci

针对 Realtek **RTL9617C (Taurus)** PON SoC 设备的固件自动构建与发布仓库。

本仓库 fork 自 [crysister/rtl9617c-immortalwrt](https://github.com/crysister/rtl9617c-immortalwrt)（基于 ImmortalWrt / Linux 6.18 的 RTL9617C target），在此基础上提供：

- **每日自动同步上游**：每天北京时间 06:00 定时 merge 上游 crysister master，保持代码最新
- **每日自动构建发布**：上游有更新即自动编译，构建成功直接发布正式 Release
- **按型号发布固件**：Release 中每个设备型号独立出包，文件名带日期编号
- **自定义脚本集成**：固件内置 `system_info.sh` 系统信息显示脚本（部署至 `/etc/profile.d/`，登录时自动执行）

## 支持设备

| 设备 | 变体 | 包集 | Profile 标识 |
|---|---|---|---|
| Youhua PT1500-H10 | 2.5G | 公共 + FXS 语音 | `youhua_pt1500_h10_2p5g` |
| Youhua PT1500-H01 | 2.5G | 公共 | `youhua_pt1500_h01_2p5g` |
| Youhua PT1570-H10-CU | 2.5G | 公共 + WiFi | `youhua_pt1570_h10_cu_2p5g` |
| Youhua PT1570-R10 | 4GE | 公共 + WiFi | `youhua_pt1570_r10_4ge` |
| Tianyi TYFZA1 | 2.5G | 公共 + WiFi + FXS | `tianyi_tyfza1_2p5g` |
| Tianyi TYFZA1 | 4GE | 公共 + WiFi + FXS | `tianyi_tyfza1_4ge` |
| Tianyi TYFZA1 | 2.5G ASIC | 公共 + WiFi + FXS | `tianyi_tyfza1_2p5g_asic` |
| Tianyi TYFZA1 | 4GE ASIC | 公共 + WiFi + FXS | `tianyi_tyfza1_4ge_asic` |

**公共包集**：`omcproxy`、`rtl9617c-pon-control`、`rtl9617c-pe-offload`  
**WiFi 包集**：`kmod-rtw89-8852ce` / `kmod-rtw89-8192xbe` / `kmod-rtl9617c-wfo`  
**语音包集**：`kmod-rtl9617c-fxs` 等  
**默认启用**：LuCI Web 管理界面

## 固件文件命名规则

固件文件名格式：`immortalwrt-<YYYYMMDDHHMM>-rtl9617c-generic-<设备Profile>-<类型>.itb`

### 完整文件名列表（每个设备生成 4 个文件）

#### Youhua PT1500-H10 (2.5G) - `youhua_pt1500_h10_2p5g`
- `immortalwrt-<日期>-rtl9617c-generic-youhua_pt1500_h10_2p5g-squashfs-sysupgrade.itb` — 升级固件
- `immortalwrt-<日期>-rtl9617c-generic-youhua_pt1500_h10_2p5g-initramfs-recovery.itb` — 救砖/首次刷机固件
- `config-youhua-pt1500-h10.config` — 编译配置文件
- `sha256sums` — 校验文件（含所有文件哈希）

#### Youhua PT1500-H01 (2.5G) - `youhua_pt1500_h01_2p5g`
- `immortalwrt-<日期>-rtl9617c-generic-youhua_pt1500_h01_2p5g-squashfs-sysupgrade.itb`
- `immortalwrt-<日期>-rtl9617c-generic-youhua_pt1500_h01_2p5g-initramfs-recovery.itb`
- `config-youhua-pt1500-h01.config`
- `sha256sums`

#### Youhua PT1570-H10-CU (2.5G) - `youhua_pt1570_h10_cu_2p5g`
- `immortalwrt-<日期>-rtl9617c-generic-youhua_pt1570_h10_cu_2p5g-squashfs-sysupgrade.itb`
- `immortalwrt-<日期>-rtl9617c-generic-youhua_pt1570_h10_cu_2p5g-initramfs-recovery.itb`
- `config-youhua-pt1570-h10-cu.config`
- `sha256sums`

#### Youhua PT1570-R10 (4GE) - `youhua_pt1570_r10_4ge`
- `immortalwrt-<日期>-rtl9617c-generic-youhua_pt1570_r10_4ge-squashfs-sysupgrade.itb`
- `immortalwrt-<日期>-rtl9617c-generic-youhua_pt1570_r10_4ge-initramfs-recovery.itb`
- `config-youhua-pt1570-r10.config`
- `sha256sums`

#### Tianyi TYFZA1 (2.5G) - `tianyi_tyfza1_2p5g`
- `immortalwrt-<日期>-rtl9617c-generic-tianyi_tyfza1_2p5g-squashfs-sysupgrade.itb`
- `immortalwrt-<日期>-rtl9617c-generic-tianyi_tyfza1_2p5g-initramfs-recovery.itb`
- `config-tianyi-tyfza1-2.5g.config`
- `sha256sums`

#### Tianyi TYFZA1 (4GE) - `tianyi_tyfza1_4ge`
- `immortalwrt-<日期>-rtl9617c-generic-tianyi_tyfza1_4ge-squashfs-sysupgrade.itb`
- `immortalwrt-<日期>-rtl9617c-generic-tianyi_tyfza1_4ge-initramfs-recovery.itb`
- `config-tianyi-tyfza1-4ge.config`
- `sha256sums`

#### Tianyi TYFZA1 (2.5G ASIC) - `tianyi_tyfza1_2p5g_asic`
- `immortalwrt-<日期>-rtl9617c-generic-tianyi_tyfza1_2p5g_asic-squashfs-sysupgrade.itb`
- `immortalwrt-<日期>-rtl9617c-generic-tianyi_tyfza1_2p5g_asic-initramfs-recovery.itb`
- `config-tianyi-tyfza1-2.5g-asic.config`
- `sha256sums`

#### Tianyi TYFZA1 (4GE ASIC) - `tianyi_tyfza1_4ge_asic`
- `immortalwrt-<日期>-rtl9617c-generic-tianyi_tyfza1_4ge_asic-squashfs-sysupgrade.itb`
- `immortalwrt-<日期>-rtl9617c-generic-tianyi_tyfza1_4ge_asic-initramfs-recovery.itb`
- `config-tianyi-tyfza1-4ge-asic.config`
- `sha256sums`

> **说明**：`<日期>` 格式为 `YYYYMMDDHHMM`（如 `202612110600` 表示 2026年12月11日 06:00 UTC）。每个 Release 包含所有 8 个设备的完整文件集合。

## 固件下载

前往 [Releases](https://github.com/xajvwei/rtl9617c-firmware-ci/releases) 页面：

- **`Release <日期>`（正式版本）**：每日上游同步后自动构建发布，版本号即构建日期（YYMMDD 格式，如 `261209`），同一天内多次构建覆盖更新同一 Release，始终保持最新
- **`v*` tag Release**：手动打 `v` 开头的 tag 可发布固定版本号，便于锁版回退

每个 Release 包含（共 8 设备 × 4 文件 = 32 个核心文件 + 校验文件）：
- `*sysupgrade.itb` — 升级固件（已刷过本系统时使用）
- `*recovery.itb` — initramfs 救砖/首次刷机固件
- `sha256sums` — SHA256 校验文件
- `config-*.config` — 对应设备的完整编译配置

**登录地址**：`192.168.1.1` / `immortalwrt.lan`，用户 `root`，无密码

## 自定义脚本：system_info.sh

本固件内置系统信息显示脚本，位于 `/etc/profile.d/system_info.sh`，已赋予执行权限（`chmod +x`）。

**功能**：SSH 登录或串口登录时自动显示系统关键信息：
- 设备型号、固件版本、内核版本、架构
- 运行时间、系统负载、内存使用、Flash 使用
- 网络接口状态、PON 连接状态
- 登录地址与默认凭据

**文件位置**：`scripts/system_info.sh`（源码） → 编译时自动部署至固件 `/etc/profile.d/system_info.sh`

## CI 工作流

| 工作流 | 触发时间/条件 | 作用 |
|---|---|---|
| `Sync Upstream` | 每天北京时间 06:00 / 手动 | merge 上游 crysister master，冲突时中止并报错；同步后自动触发构建发布 |
| `Build Firmware Release` | 每天北京时间 06:00（同步后）/ master push / v* tag / 手动 | 8 设备矩阵并行编译并发布正式 Release（日期版本号；v* tag 用 tag 名） |

### 构建环境要点（`.github/workflows/release.yml`）
- Runner 固定 `ubuntu-24.04`，安装 `clang-18 / lld-18 / llvm-18`（wfo / pe-offload 固件的 Makefile 优先选用带版本号工具，避免新版 lld 布局差异导致链接失败）
- rustup + `aarch64-unknown-linux-musl` target（pon-omcid、openwrt-fttr）
- ccache 缓存加速重复构建；编译失败自动上传 `buildlogs-*` artifact 供排查
- **编译失败自动重试**：工作流支持手动触发时选择是否重试失败的编译任务

### 同步与编译时序
```
每天 06:00 (UTC 22:00)  ──►  Sync Upstream 检查上游提交
       │
       ├── 无新提交 ──► 跳过同步，不触发编译
       │
       └── 有新提交 ──► Merge 上游 → Push master
                           │
                           ▼
                    触发 Build Firmware Release
                           │
                           ├── 8 设备并行编译
                           ├── 复制 system_info.sh 到固件 /etc/profile.d/ 并赋权
                           ├── 生成带日期编号的固件文件名
                           └── 发布 Release（版本号 = 当日日期 YYMMDD）
```

## 本地构建

依赖与上游一致（Debian 11+ / Ubuntu 24.04，约 25 GB 磁盘）：

```bash
./scripts/feeds update -a && ./scripts/feeds install -a
cat > .config <<EOF
CONFIG_TARGET_rtl9617c=y
CONFIG_TARGET_rtl9617c_generic=y
CONFIG_TARGET_rtl9617c_generic_DEVICE_<设备profile>=y
EOF
cat config/rtl9617c-toys.config >> .config
make defconfig
make -j$(nproc)
```

> `config/rtl9617c-toys.config` 把 `luci-app-rtl9617c-status-temp`（状态页温度行）和
> `luci-app-rtl9617c-client-stats`（DHCP 租约 IPv6/速率/流量列）、`luci-app-rtl9617c-pon-bridge`（PON L2 硬件桥接助手）一起编入固件；
> 线上构建同样强制启用这两个包。

设备 profile 见 `target/linux/rtl9617c/image/Makefile`。输出位于 `bin/targets/rtl9617c/generic/`。完整构建环境配置参考 [上游 README](https://github.com/crysister/rtl9617c-immortalwrt#development)。

### 本地集成 system_info.sh
```bash
mkdir -p files/etc/profile.d
cp scripts/system_info.sh files/etc/profile.d/
chmod +x files/etc/profile.d/system_info.sh
# 然后正常编译
make -j$(nproc)
```

## 许可

与上游一致，遵循各组件原始许可（GPL-2.0-only 为主）。