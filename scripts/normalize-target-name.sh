#!/usr/bin/env bash
# normalize-target-name.sh — 将 OpenWrt target 名称归一化为 rtl9617c/generic
#
# 背景：上游 crysister/rtl9617c-immortalwrt 于 2026-12-22 (d9d93162)
# 将 target/linux/rtl9617c 改名为 target/linux/taurus (BOARD:=taurus)，
# 导致固件 /etc/openwrt_release 的 DISTRIB_TARGET='taurus/generic'、
# 镜像文件名与 bin/targets/ 路径均出现 taurus。
# 本脚本只改 target 标识层，不动芯片代号 Taurus 的驱动/补丁/feed/包名；
# 幂等，可在每次合并 upstream 后重复执行。
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

say() { echo "[normalize-target] $*"; }

# 1) target 目录：合并/改名回 target/linux/rtl9617c
if [ -d target/linux/taurus ]; then
  if [ -d target/linux/rtl9617c ]; then
    say "合并 target/linux/taurus 到 target/linux/rtl9617c"
    cp -a target/linux/taurus/. target/linux/rtl9617c/
    rm -rf target/linux/taurus
  elif [ -d .git ]; then
    say "git mv target/linux/taurus -> target/linux/rtl9617c"
    git mv target/linux/taurus target/linux/rtl9617c
  else
    mv target/linux/taurus target/linux/rtl9617c
  fi
fi

# 2) BOARD / BOARDNAME
if [ -f target/linux/rtl9617c/Makefile ]; then
  sed -i 's/^BOARD:=taurus$/BOARD:=rtl9617c/' target/linux/rtl9617c/Makefile
  sed -i 's|^BOARDNAME:=Realtek Taurus$|BOARDNAME:=Realtek Taurus (RTL9617C/9615C/9607DM)|' target/linux/rtl9617c/Makefile
fi

# 3) 内核 Kconfig 中的 target 条件
if [ -f config/Config-kernel.in ]; then
  sed -i 's/TARGET_taurus\b/TARGET_rtl9617c/g' config/Config-kernel.in
fi

# 4) configs/taurus.config -> configs/rtl9617c.config
if [ -f configs/taurus.config ]; then
  if [ -f configs/rtl9617c.config ]; then
    cp -a configs/taurus.config configs/rtl9617c.config
    rm -f configs/taurus.config
  elif [ -d .git ]; then
    git mv configs/taurus.config configs/rtl9617c.config
  else
    mv configs/taurus.config configs/rtl9617c.config
  fi
fi
[ -f configs/rtl9617c.config ] && sed -i 's/^CONFIG_TARGET_taurus/CONFIG_TARGET_rtl9617c/' configs/rtl9617c.config

# 5) README / WFO ABI 校验脚本 / 线上 workflow 中的 target 路径与命名
[ -f target/linux/rtl9617c/README.md ] && \
  sed -i 's#bin/targets/taurus/generic/#bin/targets/rtl9617c/generic/#g' target/linux/rtl9617c/README.md
[ -f scripts/pin-paired-feeds.py ] && \
  sed -i 's#target/linux/taurus/#target/linux/rtl9617c/#g' scripts/pin-paired-feeds.py
[ -f .github/workflows/release.yml ] && \
  sed -i \
    -e 's#target/linux/taurus/#target/linux/rtl9617c/#g' \
    -e 's/^  BOARD: taurus$/  BOARD: rtl9617c/' \
    -e 's/-taurus-generic-/-rtl9617c-generic-/g' \
    -e 's#2026-12-22 起 target/linux/rtl9617c 已改名为 target/linux/taurus (BOARD:=taurus)#target 名称统一为 rtl9617c/generic（上游 taurus 命名已归一）#' \
    .github/workflows/release.yml

# 6) 上游自带 openwrt-builder.yml：保留对 taurus|rtl9617c 输入的兼容分支，
#    仅把默认 target 与写死的 CONFIG_TARGET_taurus 改为 rtl9617c。
[ -f .github/workflows/openwrt-builder.yml ] && \
  sed -i \
    -e "s/default: 'taurus'/default: 'rtl9617c'/" \
    -e 's/^          - taurus$/          - rtl9617c/' \
    -e 's/^          taurus|rtl9617c)/          rtl9617c|taurus)/' \
    -e 's/^          \*) echo "::error::未知 SoC: ${SOC}（只支持 taurus）"/          *) echo "::error::未知 SoC: ${SOC}（只支持 rtl9617c）"/' \
    -e 's#CFG="configs/taurus.config"#CFG="configs/rtl9617c.config"#' \
    -e 's/^          echo "CONFIG_TARGET_taurus=y"/          echo "CONFIG_TARGET_rtl9617c=y"/' \
    -e 's/^          echo "CONFIG_TARGET_taurus_generic=y"/          echo "CONFIG_TARGET_rtl9617c_generic=y"/' \
    -e 's/CONFIG_TARGET_DEVICE_taurus_generic_DEVICE_/CONFIG_TARGET_DEVICE_rtl9617c_generic_DEVICE_/g' \
    -e 's/CONFIG_TARGET_DEVICE_PACKAGES_taurus_generic_DEVICE_/CONFIG_TARGET_DEVICE_PACKAGES_rtl9617c_generic_DEVICE_/g' \
    -e 's/"CONFIG_TARGET_taurus"/"CONFIG_TARGET_rtl9617c"/' \
    -e 's/"CONFIG_TARGET_taurus_generic"/"CONFIG_TARGET_rtl9617c_generic"/' \
    -e 's/已锁定 target: taurus\/generic/已锁定 target: rtl9617c\/generic/' \
    -e 's#target/linux/taurus/image/Makefile#target/linux/rtl9617c/image/Makefile#' \
    -e 's/release_tag=taurus-/release_tag=rtl9617c-/' \
    .github/workflows/openwrt-builder.yml

# 7) 最终校验
if grep -q '^BOARD:=taurus$' target/linux/rtl9617c/Makefile 2>/dev/null; then
  echo "ERROR: BOARD 仍为 taurus" >&2
  exit 1
fi
say "完成。BOARD=$(sed -n 's/^BOARD:=//p' target/linux/rtl9617c/Makefile 2>/dev/null || echo missing)"
