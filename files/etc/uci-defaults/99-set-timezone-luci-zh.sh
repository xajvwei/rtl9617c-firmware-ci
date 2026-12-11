#!/bin/sh
# 99-set-timezone-luci-zh.sh — first-boot defaults (run once, then deleted by sysupgrade/failsafe)
# 设置时区 CST-8 + Asia/Shanghai，LuCI 默认语言中文（幂等：时区已正确则不改动）。

# --- Timezone ---
cur_tz=$(uci -q get system.@system[0].timezone)
if [ "$cur_tz" != "CST-8" ]; then
	uci set system.@system[0].timezone='CST-8'
fi
cur_zone=$(uci -q get system.@system[0].zonename)
if [ "$cur_zone" != "Asia/Shanghai" ]; then
	uci set system.@system[0].zonename='Asia/Shanghai'
fi

# --- LuCI default language: zh-cn ---
uci set luci.main.lang='zh-cn'

uci commit system
uci commit luci
exit 0
