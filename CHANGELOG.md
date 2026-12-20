## v33（2026-12-20）— 集成 rtl9617c-toys 温度/客户端统计插件，撤销旧 tempinfo 显示方案 [skip ci]

- **温度显示缺失根因**：固件里其实已有 `cpu-thermal` 热区，`files/sbin/tempinfo` 也确实被 overlay 编进了 `/sbin`（构建日志可查）。但当前 luci feed（`5ee584a3`）的 `luci-mod-status-index.json` / `luci-mod-status.json` 两份 rpcd ACL 都没有给状态页授予 `luci.getTempInfo` 权限：`10_system.js` 调用 `luci.getTempInfo` 被 rpcd 拒绝，`tempinfo.tempinfo` 为空，Temperature 行根本不会插入。`files/etc/sysinfo` + `99-sysinfo-tweaks.sh` 那条路也是无效的——LuCI 状态页和 SSH MOTD（`99-system-info.sh`）都不读 `/etc/sysinfo`。
- **改为官方插件**：`feeds.conf.default` 已含 `src-git rtl9617c_toys .../rtl9617c-toys.git;main`。现在在 `release.yml` 生成 `.config` 时强制写入三个 toys 插件：`luci-app-rtl9617c-status-temp`（温度行）、`luci-app-rtl9617c-client-stats`（DHCP 租约统计）、`luci-app-rtl9617c-pon-bridge`（PON L2 硬件桥接助手），含 zh_Hans 语言包及 `rpcd-mod-ucode`/`ucode-mod-fs`/`ucode-mod-uci`/`ucode-mod-ubus` 依赖，并加入关键包硬校验；前两者经运行期包装 `10_system` / `40_dhcp`，均不修改 LuCI 上游文件。
- **撤销旧改动**：删除 `files/sbin/tempinfo`、`files/etc/sysinfo`、`files/etc/uci-defaults/99-sysinfo-tweaks.sh`，并从 overlay 准备步骤移除 tempinfo 的复制/赋权/日志。
- **本地构建**：新增可复用配置片段 `config/rtl9617c-toys.config`，README 本地构建段落改为 `cat config/rtl9617c-toys.config >> .config && make defconfig`；本地与线上使用同一组 CONFIG 开关。
- **范围**：仓库侧改动，提交带 `[skip ci]` 不自动编译；本地 192.168.20.12 验证成功并推 NAS 后再按流程触发线上编译发布。

## v32（2026-12-19）— 修复 12-19 定时构建 8 机型全失败：移除 argon 兼容空包硬校验 [skip ci]

- **今天为什么没有固件（GitHub 侧）**：12-19 北京 08:57 的定时构建 run `50421820977` 确实触发，但 8 个机型全部在 "Generate per-device config" 步骤 failure，未产出固件、未发新版（最新 Release 仍为 `202612181131`）。
- **根因**：昨天提交 `e5c9817f` 把 argon feed 从 `;3.0` 分支改为锁 commit `^435760b1`（v3.2.2）；该 commit 下 `scripts/feeds` 为 argon 建索引失败（`feeds/argon.index` 生成不了、`Ignoring feed 'argon' - index missing`），`luci-app-argon-config` / `luci-i18n-argon-config-zh-cn` 两个符号不在 Kconfig。而 v28 期间把这两个包写进 `.config` 并加入硬校验循环，defconfig 后不命中 → `::error::关键包 CONFIG_PACKAGE_luci-app-argon-config 未启用` → exit 1。正是 12-18 记录预警的风险点。
- **修复**：从 config 写入段与硬校验循环移除这两个兼容空包（v3.2.x 已把 argon-config 设置界面集成进主题本体，这两个只是旧配置迁移用的空包）。主题本体 `luci-theme-argon=y` 与全局 `CONFIG_LUCI_LANG_zh_Hans=y` 保留——本地 daily-sync-build 实测这两个符号可正常编入 8 机型固件并带简体中文。
- **验证**：YAML 解析通过；config 步骤 `bash -n` 通过；确认硬校验行与 config 写入段已无这两个包（仅注释说明）。
- **范围**：仅 GitHub Actions `release.yml`，不影响本地编译脚本。本次提交带 `[skip ci]`，不自动触发云端构建。

## v31（2026-12-16）— 回退 OpenAppFilter，改为收录 strongMan/strongSwan 所需 kmod [skip ci]

- **回退**：按用户要求撤销 v30/v30.1 的 OpenAppFilter 收录（新增源码拉取步骤、`kmod-oaf` 等 3 个候选、相关提示与告警），`release.yml` / `CHANGELOG.md` 恢复到 v29 状态；回退提交 `796685d`，未触发编译。
- **strongMan 核查**：用户所说的 strongMan 对应 [strongswan/strongMan](https://github.com/strongswan/strongMan)，即 strongSwan 的 IPsec 图形管理界面（Python/Django + vici 插件）。OpenWrt 官方 `net/strongswan` 包 `DEPENDS:=+libpthread +ip +kmod-ipsec +kmod-ipsec4 +IPV6:kmod-ipsec6`；`strongswan-full` 默认启用 `chapoly` 插件，依赖 `kmod-crypto-chacha20poly1305`；route-based IPsec（xfrm0 接口）需 `kmod-xfrm-interface`。
- **本树核对**：`kmod-ipsec/ipsec4/ipsec6`、`kmod-ipt-ipsec`、`kmod-nft-xfrm`、`kmod-iptunnel4/6`、`kmod-ipt-conntrack-extra`、`kmod-tun` 已在原 REPO_KMODS 中；`kmod-xfrm-interface`（`CONFIG_XFRM_INTERFACE`，依赖 IPv6 与 ipsec4/6）与 `kmod-crypto-chacha20poly1305`（crypto.mk 注释即 "used by strongSwan IPsec VPN"）本树存在，内核通用配置已有 `CONFIG_XFRM=y`，无需额外改内核源码，只需把它们以 `=m` 编进 /www/kmods。
- **改动**：`REPO_KMODS` 新增 `kmod-xfrm-interface kmod-crypto-chacha20poly1305`；新增 5 项 IPsec kmod 的 `.config` 复核（缺失仅告警）；Release 说明补充 strongMan/strongSwan 用法，并注明 strongMan 界面与 strongSwan 用户态包不在本地 kmod 仓库内。
- **范围**：仅内核模块；strongMan 本体（Python/Django）不是 OpenWrt 标准包，需单独部署。

## v29（2026-12-15 下午）— 撤销内存优化 + 修复 kmod 本地仓库编译与安装；新版 system_info.sh 同步 [skip ci]

- **今天为什么没有固件**：今天并非没编译，而是 11:23（北京）手动触发的 run `49454561851` 8 个机型全部失败在步骤 14「Compile candidate kmods and stage /www/kmods」，Publish Release 判定零固件 → 跳过发版；且 fork 的 06:00 定时链当天未触发（v17 已注明 schedule 不可靠、需要同步成功后 dispatch 兜底）。
- **失败根因**：v28 把路径/文件名修对后 `.apk` 已能复制进 `files/www/kmods`（`COPIED>0`，无「本地 kmod 仓库为空」报错），但索引命令用了 `apk index --allow-untrusted -o packages.adb *.apk`。apk-tools 3 的 `index` 是旧版 v2 索引（APKINDEX.tar.gz）用 applet，v3 索引 `packages.adb` 必须用 `apk mkndx`（见 OpenWrt `package/Makefile` 的 `merge-index`/`index` 规则与 `apk-mkndx(8)`）。v28 同时把「索引生成失败」改成硬失败，于是 8 个机型全部被 `::error::apk index 生成失败` 终止，Compile firmware 全部 skipped、build.log 也没生成（upload-artifact 报「No files were found with the provided path: build.log」）。
- **构建侧修复**：`release.yml` 索引命令改为 `apk --allow-untrusted mkndx --output packages.adb *.apk`（`--allow-untrusted` 为全局选项，按 `apk(8)` 放在 applet 前；`-o` 等价 `--output`）；错误信息同步改「apk mkndx 生成 packages.adb 失败」。
- **设备侧 kmod 本地安装修复**（`files/etc/uci-defaults/99-kmod-localrepo.sh`）：① apk-tools 3 只读 `/etc/apk/repositories.d/*.list`（`doc/apk-repositories.5.scd`、`src/database.c` 的 `file_not_dot_list`），原来写的 `local-kmods.conf` 根本不被读取；② 原来用 `@local` 标签，带 tag 的源「should not be used by default」，普通 `apk add kmod-xxx` 找不到包；③ 改为无 tag 的 `ndx http://127.0.0.1/kmods/packages.adb`，直接指向索引文件，包按 `${name}-${version}.apk` 从同目录取。脚本幂等覆盖 `.list` 并删除旧 `.conf`；注释里给出 `apk update && apk --allow-untrusted add kmod-xxx` 的用法。Release 模板的「内置本地 kmod 仓库用法」一节同步改为该写法。
- **撤销内存优化**（用户决定：对比其他版本内存占用差不多）：删除 `files/etc/uci-defaults/99-memory-optimize.sh`，并从 `release.yml` 的 overlay 准备步骤（for 列表与 chmod 列表）移除引用；等同回滚今早 `677f3cf` 与 `883bdd5` 两个提交的效果，其余今日改动（luci feed `5ee584a3`、新版 system_info、printf 兼容修复）保留。
- **新版脚本同步**：`scripts/system_info.sh` 同步为 `files/etc/profile.d/99-system-info.sh` 的 ash 兼容版（`printf` 输出、仅 TTY 时发颜色码、`/etc/openwrt_release` 读取守卫、算术默认值），源码与实际编入固件的脚本不再分叉。
- **编译安排**：`push` 触发已在 v18 关闭，本次提交不会自动编译；修完后需到 Actions → Build Firmware Release → Run workflow 手动触发（可只填 `only_profiles` 先验证 1 个机型），或等下一次 06:00 定时。

## v28（2026-12-15 凌晨）— 修复 /www/kmods 本地仓库为空 + 索引生成失败；Release 增加本地仓库用法

- **问题发现**：核查 v27 产物时发现 `kmods-tianyi-tyfza1-2.5g.list` 显示 `files/www/kmods` 总量仅 4.0K（空目录）。查 run `49319249912` 的 job 日志：打包步骤「已复制 0 个 .apk」、149 条「候选无 .apk 产物」警告，且 host apk 用相对路径 `staging_dir/host/bin/apk` 在 `cd` 后找不到、`packages.adb` 未生成。**即 v18 方案的代码已进工作流，但实际未落地进固件**（主线依赖的 kmod 因 `.config` 里为 `=m`，未被自动拉起为 `=y` 者不在固件内）。
- **根因**：① 文件名模式写成 `${m}_*.apk`，而 OpenWrt 产物名为 `kmod-xxx-版本.apk`（连字符）；② 查找路径写 `bin/targets/.../packages/`，真实产出在 `bin/packages/<arch>/`；③ host apk 二进制用相对路径，`cd files/www/kmods` 后失效。
- **修复**：查找改为 `bin/packages` 下 `${m}-*.apk`（找不到再全 `bin/` 兜底）；复制后打印 `bin/packages` 抽样作诊断；`COPIED=0` 直接报错退出（本地仓库为空整机型失败，绝不发出空仓库固件）；host apk 先转绝对路径再 `cd`，索引生成失败亦直接报错；收集步骤的 `.list` 增加 `packages.adb` 大小校验行（缺失记 `MISSING`）。
- **Release 说明**：发布模板新增「内置本地 kmod 仓库（/www/kmods/）用法」一节（软件源已注册、按需 `apk add --allow-untrusted kmod-xxx`、与同版固件 vermagic 绑定、卸载方法）；当前 Release `202612150136` 的描述已同步补上该节（并注明该版固件内仓库为空、修复见 v28 后需重编）。
- **验证**：本地模拟假 bin 树通过（正确路径命中 2 个包、缺失项警告跳过、空仓库时硬校验退出）。

# xajvwei/rtl9617c-firmware-ci 变更记录

> 工作流 `.github/workflows/release.yml` 版本演进（仅记录本仓库自 fork 后的定制，最后更新 2026-12-14）

## v27（2026-12-14 晚）— 修正 rust 整包 PKG_HASH（v23 误填组件包哈希）

- **问题**：run `49296908225`（仅重编 5 个 FTTR 机型）4 台已完成机型全部在 rust host 构建的下载校验处失败：`Hash of the downloaded file does not match (file: be1816e7…, requested: 5c846ebc…)`。原因是 v23 升版时把 channel 清单里**组件包** `rust-src-1.98.1.tar.xz`（5.7MB，仅标准库源码，非完整编译器源码）的 `xz_hash` 误填为 `PKG_HASH`，而上游 `PKG_SOURCE` 下载的是**整包** `rustc-1.98.1-src.tar.xz`（244MB）。
- **改法**：`PKG_HASH` 改为整包的官方校验值 `be1816e7f6c40abb90245ad6e024bed2a7e88d7dda4561e4d5470207df616b9f`（已与官方 `.sha256` sidecar 核对：`https://static.rust-lang.org/dist/rustc-1.98.1-src.tar.xz.sha256`）。其余（探测门禁 1.98.1、补丁刷新、按机型过滤、部分发布）不变。本地模拟升版脚本通过。
- **说明**：1.98.1 的 CI LLVM 产物本身存活（探测 200），本次失败与各 runner 从官方主源下载整包无关——下载完整（100% 233M）后仅在哈希校验被删，属配置取值错误，非网络问题。修正后将仅重编 5 个 FTTR 机型验证。

## v26（2026-12-14 晚）— 过滤门输出值修正（纯 true/false）

- **问题**：v25 的 `Profile gate` 往 `$GITHUB_OUTPUT` 写了带注释的值（如 `in_scope=true (selected)`），后续步骤条件 `in_scope == 'true'` 全部不匹配，导致 run `49295799328` 8 个机型只跑了门步骤就结束、零固件（发布判定正确地跳过了发版，Release 未受影响）。
- **改法**：`in_scope` 只写纯 `true`/`false`，原因改单独写 `in_scope_reason` 输出供日志查看。门匹配逻辑本身已验证正确（13:20 的日志输出 `in_scope=true (selected)`、`tianyi_tyfza1_2p5g` 在过滤列表中）。

## v25（2026-12-14 晚）— only_profiles 改为步骤级过滤（修正 v24 的 422）

- **问题**：v24 把 `only_profiles` 过滤写进了 job 级 `if` 并引用 `matrix.profile`，GitHub 拒绝触发（HTTP 422：`Unrecognized named-value: 'matrix'`）。该版从未成功跑过任何构建。
- **改法**：新增第一步 `Profile gate (only_profiles)` 计算 `in_scope`（空 = 全部；逗号分隔精确匹配、自动去空格），其余全部步骤加 `in_scope == 'true'` 守卫（与既有 LLVM 门禁条件叠加）。不在范围内的机型只跑这一步即结束，不检出、不装依赖、不产生固件产物。
- **其余不变**：rust 1.98.1 升版 + 0001 补丁刷新/删除 0002（v23/v24 内容）全部保留；定时全量构建不受影响。

## v24（2026-12-14 晚）— rust 补丁刷新（0001）+ 手动按机型过滤重编

- **0001 补丁刷新**：1.98.1 的 `src/bootstrap/Cargo.toml` 与 1.96.1 上下文已漂移（`tar` 行去掉 `features=["xattr"]`、`xz2` 后新增 `tempfile` 行、`sysinfo` 0.38.4→0.39.2），上游 1.96.1 包内的 0001 补丁在 1.98.1 上打不上（Hunk FAILED）。升版步骤现同步整文件覆盖为实测可打的刷新版（`@@ -54,9 +54,9 @@`，仅改 xz2 一行）；0002（AtomicExpand，仅 PowerPC e500v2）对 aarch64 无用，删除避免无谓风险。本地模拟：生成补丁在 1.98.1 原始文件上 rc=0 打上、第 57 行为目标行。
- **按机型过滤重编**：`workflow_dispatch` 新增 `only_profiles` 输入（逗号分隔的 `matrix.profile`，空 = 全部 8 机型）。6 月 14 日定时构建（run `49258342672`）5 个 FTTR 机型因同一 404 失败，拟用此开关只重编这 5 个机型，不重跑已成功的 3 个。普通定时/tag 触发不受影响（过滤不生效，仍为全量矩阵）。
- **背景**：v23 已把 rust 升到 1.98.1（CI LLVM 产物存活 200），但 0001 补丁未刷新是隐藏风险，本版补上；探测门禁与部分发布规则（v21/v22）不变。

## v18（2026-12-13）— 本地 kmod 仓库方案：取消 =y 预装，改 =m 打包进 /www/kmods（仅定时触发）

- **方案变更**：取消 v14–v17「把后期软件所需 kmod 一律 `=y` 塞进固件」的做法（需求因人而异、塞入过多易臃肿冲突）。改为：固件本体只留主线软件自身依赖的 kmod（由已选包的依赖自动决定，通常自动把被依赖的项提升为 `=y`）；其余候选 kmod（原预装并集：tun/nft 透明代理/IPsec/隧道/NAT 辅助/WireGuard/GRE/VXLAN/L2TP/VTI、存储、fuse/btrfs/ksmbd、bonding/dummy/dsa、诊断、nft 扩展、ovpn-backports 等，按机型条件仅带 USB 口机型加 USB 控制器类 24 项）以 `=m` 编译为 `.apk`，在镜像 rootfs 拼装**前**复制进 `files/www/kmods/` 并用 host apk 生成 `packages.adb` 索引，随 overlay 进入固件 `/www/kmods/`。
- **软件源注册**：新增首启脚本 `files/etc/uci-defaults/99-kmod-localrepo.sh`，幂等写入 `@local http://127.0.0.1/kmods`（uhttpd 提供，索引 `http://127.0.0.1/kmods/packages.adb`）。索引未签名（自建），安装时需 `apk add --allow-untrusted kmod-xxx`。内核版本敏感：本地仓库的 .apk 与同版固件内核 vermagic 严格对应，跨版本不可混装（升级固件即整套替换）。
- **触发方式**：本版关闭 `push` 触发，仅保留定时（北京每日 06:00）/手动 dispatch / `v*` tag 触发，避免推送即误跑全量编译。此次仅推送落盘、未手动触发，等次日定时自动触发构建。
- **补跑失败说明**：启用定时后系统补跑的一次构建（run `49092538095`）3 个 FTTR 机型在 rust 主机包编译阶段失败（`package/feeds/packages/rust [host] failed to build`，与本次改动无关，5 个机型成功、发布被跳过、Latest 仍为 `202612121914`）；v18 的瘦身方向（rootfs 不再塞候选 kmod 的 `=y` 体积）对后续失败排查更有利，具体失败待下次定时构建日志复核。

## v17（2026-12-13）— USB kmod 按机型适配 + Release 两日保留（commit `0177c9e6`，含 `[skip ci]`）

- **USB kmod 按机型适配**：经各机型 DTS 核实，`youhua_pt1500_h01_2p5g` / `youhua_pt1500_h10_2p5g` 无 `&usb3` 节点、不启用 USB 控制器（其共用 `rtl9617c-pt1500.dtsi` 亦无 USB 控制器使能），其余 6 机型（PT1570-H10-CU、PT1570-R10、TYFZA1 四版）均有 `&usb3`/`&usb_hsphy`/`&usb_ssphy`。故 USB 控制器/存储/音频/网卡类共 24 项 `kmod-usb*` 改为条件写入：带 USB 口机型写入，无 USB 口机型不封装（DTS 未使能的控制器编入也无意义）。构建日志新增 USB 条件复核（带 USB 机型查 `kmod-usb3`/`kmod-usb-storage`/`kmod-usb-net-rtl8152`，无 USB 机型查 `kmod-usb3` 未启用）。
- **Release 两日保留**：原逻辑为「发布时删除所有非当日 Release」。现改为成功发布后仅清理**超过 2 天**（按北京时间日期，tag 前 8 位 `YYYYMMDD` 早于两天前日期）的旧 Release 及其 tag；今天 + 昨天 + 前天共 3 个自然日内的成功结果全部保留。该清理步骤仅在本次构建成功时执行（仍由发布 job 的成功条件守卫），失败时不删任何东西。
- **定时编译未触发原因与修复**：本 fork 的 `Sync Upstream` 工作流此前处于 `disabled_fork` 状态（GitHub 对 fork 新增工作流的默认禁用），故其 `schedule`（也是整条链的驱动）从未执行——运行记录里只有 push/dispatch、从无 schedule。已通过 API 启用该工作流（`active`）；启用后定时已可正常触发（2026-12-13 17:25 北京补跑了一次 `schedule` 事件的构建 run `49092538095`）。注：补跑用的是启用时刻工作流快照（v16），v17 从下一次定时起生效。后续注意：若仓库 60 天无活动，公开仓库的定时工作流会被自动禁用，需重新启用。

## v16（2026-12-13）— 对照 VIKINGYFY/OpenWRT-CI 补齐 kmod（commit `ea1295d0`，含 `[skip ci]`）

- 按用户要求对照 `VIKINGYFY/OpenWRT-CI` 的 `Config/GENERAL.txt` + `Config/MEDIATEK-WIFI-YES.txt`（Latest Release `MEDIATEK-WIFI-YES-VIKINGYFY-owrt-26.12.13-13.15.42`）补齐缺失 kmod，共 59 项，其中本仓库原已具备 14 项，**新增 45 项**（含 `kmod-usb2` 替代本树无符号的 `kmod-usb-ehci`；`kmod-usb3` 为 xHCI 整合包，已在清单的 USB 驱动基础上保留）：
  - **存储/硬盘阵列**：`kmod-ata-core`、`kmod-ata-ahci`、`kmod-nvme`、`kmod-usb3`、`kmod-usb-core`、`kmod-usb-dwc3`、`kmod-usb-ohci`、`kmod-usb-uhci`、`kmod-usb2`、`kmod-usb-storage`、`kmod-usb-storage-extras`、`kmod-usb-storage-uas`、`kmod-usb-audio`
  - **USB 网卡/蜂窝**：`kmod-usb-net`、`kmod-usb-net-asix`、`kmod-usb-net-asix-ax88179`、`kmod-usb-net-cdc-eem`、`kmod-usb-net-cdc-ether`、`kmod-usb-net-cdc-mbim`、`kmod-usb-net-cdc-ncm`、`kmod-usb-net-cdc-subset`、`kmod-usb-net-huawei-cdc-ncm`、`kmod-usb-net-ipheth`、`kmod-usb-net-rndis`、`kmod-usb-net-rtl8150`、`kmod-usb-net-rtl8152`、`kmod-usb-net-sierrawireless`
  - **文件系统/内核辅助**：`kmod-fuse`、`kmod-fs-btrfs`、`kmod-fs-ksmbd`、`kmod-tls`、`kmod-cryptodev`
  - **网络扩展**：`kmod-bonding`、`kmod-dummy`、`kmod-dsa`、`kmod-inet-diag`、`kmod-inet-mptcp-diag`、`kmod-netlink-diag`、`kmod-mtd-rw`、`kmod-nf-nat6`、`kmod-nft-arp`、`kmod-nft-bridge`、`kmod-nft-connlimit`、`kmod-nft-dup-inet`、`kmod-nft-netdev`
  - **OpenVPN 后向兼容**：`kmod-ovpn-backports`
- 说明：以上符号已在本树 v14 config 中逐一确认存在；`kmod-usb-ehci` 在 rtl9617c 树无此符号，已用同族 `kmod-usb2` 替代；仅 kmod，不引入 VIKINGYFY 的任何插件（passwall/openclash/natmap 等软件本体仍不编入）。

## 登录信息脚本更新（commit `e1894668`，2026-12-13）

- `/etc/profile.d/99-system-info.sh` 已替换为用户提供的 `system_info.sh`（新版：颜色标题、`[*]系统时间 / [~]运行时间 / [@]CPU型号 / [#]总内存 / [=]设备架构 / [^]内核版本 / [□]分区使用`，系统负载/内存/Swap/磁盘使用率，网络接口流量明细；模式 100755，3864B）。
- 原脚本第 13 行 `. /etc/openwrt_release` 在文件缺失时会中断 profile.d 链：已仅加一行守卫 `[ -r /etc/openwrt_release ] && . /etc/openwrt_release || true`，其余内容与用户原文件一致。
- ash/dash 提示：脚本含 `echo -e` 与 `$'...'` 写法，BusyBox ash 下 `echo -e` 可用、网络明细部分的 `$'\n'` 在 ash 下可能直接输出字面量（不报错）。

## v15（2026-12-12）— FTTR 中文包符号名修正（commit `77b21bc1`）

- **符号修正**：FTTR 复核与写入项原写 `CONFIG_PACKAGE_luci-i18n-rtl9617c-fttr-zh-cn`，上游实际符号为 `CONFIG_PACKAGE_luci-i18n-fttr-zh-cn`（无 `rtl9617c-` 段）。v14 构建日志因此有一条误报警告；固件内中文包已通过 `CONFIG_LUCI_LANG_zh_Hans` 正确落盘（5 个 FTTR 机型 config 均 `=y`），固件本身不受影响。
- **推送触发说明**：推送 v14/v15 到 master 会自动触发 `push` 全量构建；v15 因仅改符号字符串，主动取消了其自动触发的 run `48970038091`（已 `cancelled`），定时构建（北京时间每日 06:00）将按新版工作流执行。

## v14（2026-12-12）— CPU 温度 + 扩展 kmod（构建 run `48959321887`，Release `202612121914`）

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

## v19（2026-12-13 晚）— rust 改本地编译 LLVM（修复 ci-llvm 404）

- **背景**：13 日自动构建 run `49092538095` 中 3 个 FTTR 机型失败，定位为 rust 1.96.1 的 ci-llvm 预编译包（`rust-dev-1.96.1-x86_64-unknown-linux-gnu.tar.xz`）从 ci-artifacts.rust-lang.org 下载返回 404——该 CI 产物已被官方删除（非偶发、非配置错误，实测 HEAD 仍 404）。
- **改动**：新增构建步骤，把 feeds 中 `lang/rust/Makefile` 的 `--set=llvm.download-ci-llvm=true` 改为 `false`，改为在 runner 上本地编译 LLVM，不再依赖已删除的 CI 产物。实现：仓库内补丁 `patches/rust-001-disable-download-ci-llvm.patch`（`patch -p1` 在工作区根目录应用，路径为 feeds 相对路径），补丁失败时自动 sed 兜底，最后硬校验不再为 `true`；工作流带 `[skip ci]` 不触发编译。
- **代价**：每个 FTTR 机型本地编 LLVM 约多花 10–20 分钟；其余机型不受影响（不编 rust）。
- **后续**：上游 feeds 若更新 rust 版本，补丁/sed 自动适配（符号消失时仅警告）；若后续构建仍因 rust 失败，按预案停止每日编译直到上游修复。

## v20（2026-12-13 晚）— rust LLVM 改为“先在线、失败再本地”

- **策略调整**：撤销 v19 的“预先强制本地编译”。默认保持上游 `download-ci-llvm=true`（在线下载 CI LLVM，快）；构建时若日志出现 `failed to download llvm from ci`（404/网络失败），才自动切换本地编译：打 `patches/rust-001-disable-download-ci-llvm.patch`（sed 兜底）→ 清 rust host 戳记 → 重试一次，预编译与正式编译两个步骤都带此回退。非下载类错误不触发切换，仍走原有单线程定位路径。
- **状态**：已推送（commit `73c39bd9`，[skip ci] 未触发构建），回退逻辑本地模拟实测通过（下载失败/成功/非下载失败/失败传播）。明天北京 06:00 定时构建生效：在线能下就快下，下不了就自动本地编，不再整批挂在同一点。

## v21（2026-12-13 晚）— 上游 LLVM 门禁：拉成功才编、拉失败当天暂停、不做本地编译

- **策略（用户决定）**：撤销 v19/v20 的本地编译 LLVM。改为：构建前探测上游 rust 1.96.1 CI LLVM 产物 URL（HEAD），200 才继续编译；非 200 则把探测响应与状态写入 `paused-logs/`、当天暂停并跳过后续重型步骤，明天定时再探测，直到上游恢复。构建中若真正发生下载失败，同样写日志暂停。
- **效果**：日志保留 30 天（artifact `paused-llvm-<机型>`），可复盘；不发布新 Release，正式 Latest 保持不变；非 FTTR 机型照常编译不受影响。恢复条件单一：定时构建时探测返回 200。
- **验证**：本地假 `make`/`curl` 模拟通过（探测 200 继续 / 404 暂停 / 预编译与正式编译两种构建中失败均 exit 0 暂停且不改 Makefile / 非下载错误仍走原路径）。已推送（`ce760532`，[skip ci]）。

## v22（2026-12-13 晚）— 部分成功即发布，失败/暂停机型跳过

- **规则变更**：撤销“全部机型成功才发布”。新版发布判断：下载到至少一个固件（`.itb`）产物就发 Release，只包含成功编出的机型；失败或被上游门禁暂停的机型跳过，并在 Release 说明中注明“未包含机型为本次失败/暂停，上游恢复后下次定时自动补齐”。只有当一个固件都没有时才不发版、保留上一个 Release。
- **不受单个机型影响**：某个机型挂掉不再拖垮整批；定时构建整体仍尽量全发齐，但谁成功谁先上架。
- **清理时机不变**：仍只在“确有新固件发布”时才清理超过 2 天的旧 Release（零固件不删旧版）。
- **验证**：本地模拟发布决策（有固件→`has_firmware=true` 并列出文件名；零固件→`false` 跳过）。已推送（`b30fb77c`，[skip ci]）。

## v23（2026-12-14 晚）— rust 1.96.1 → 1.98.1 升版（修复已删除的 CI LLVM 产物）+ 门禁跳过修正

- **根因**：rust 1.96.1 自动构建里用到的 CI LLVM 预编译包（`rust-dev-1.96.1-…tar.xz`，构建哈希 `31fca3ad…`）已被官方删除（S3 delete-marker，实测 404 持续 2 天）；1.97.1（2026-07-16）与 1.98.1（2026-09-03）同路径产物实测均为 200 存活。
- **升版动作**：构建步骤里把 feeds 中 `lang/rust/Makefile` 的 `PKG_VERSION` 与 `PKG_HASH` 从 1.96.1 改为 1.98.1（哈希 `5c846ebc…` 取自官方 channel 清单 `rust-src` 的 `xz_hash`）。其余参数保持上游原样（`download-ci-llvm=true` 在线下载、`x.py --ci false`、RUSTflags）；包内补丁 0001（xz2）/0002（AtomicExpand，仅 PowerPC）由 quilt 自动应用，对 aarch64 无影响。
- **兼容性核对**：FTTR（`openwrt-fttr`，纯 Rust）为 edition 2021、无 `rust-version` 下限，其 CI 用 stable 工具链；1.98.1 高于当前 1.96.1，向上兼容。探测门禁的 URL 同步更新到 1.98.1 的构建哈希（`48a229ce…`）——万一将来该产物再被删，门禁仍会暂停留日志，不会整批失败。
- **门禁跳过修正**（顺带）：给配置生成、源码下载、预编译、正式编译等重型步骤加上 `llvm_status != 'paused'` 条件；上游不可达时 FTTR 机型快速暂停（留 `paused-llvm-*` 日志 30 天），不再跑满近 2 小时的完整编译才失败。非 FTTR 机型照常编译；部分成功仍按 v22 规则发布。
- **验证**：升版脚本本地模拟替换正确、版本/哈希复核通过；目标 URL HEAD 实测 200（`Content-Length: 107335940`）。已推送（`24c19d72`，[skip ci]），明天定时构建首次生效。
