#!/bin/sh
# 99-set-timezone-luci-zh.sh — first-boot defaults (run once, then deleted by sysupgrade/failsafe)
# 设置时区 CST-8 + Asia/Shanghai，LuCI 默认语言中文 + 默认主题 argon（幂等：时区已正确则不改动）。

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

# --- LuCI default theme: argon (仅当主题包已预装时才设置) ---
if uci -q get luci.themes.Argon >/dev/null 2>&1 || [ -f /www/luci-static/argon/css/cascade.css ]; then
	uci set luci.main.mediaurlbase='/luci-static/argon'
fi

uci commit system
uci commit luci

# --- SmartDNS 作为 dnsmasq 上游 (SmartDNS 监听 6053, dnsmasq 继续监听 53) ---
# 幂等: 端口已是 6053 且服务器项已存在时不重复添加; 已有 port 时不覆盖其原值。
if uci -q get smartdns.@smartdns[0] >/dev/null 2>&1; then
	# 本地监听端口: 仅在未设置时写入 6053，避免与 dnsmasq 的 53 冲突
	cur_port=$(uci -q get smartdns.@smartdns[0].port)
	if [ -z "$cur_port" ]; then
		uci set smartdns.@smartdns[0].port='6053'
	fi
	uci set smartdns.@smartdns[0].enabled='1'
	uci set smartdns.@smartdns[0].auto_set_dnsmasq='1'
	# SmartDNS 上游: 仅添加不存在时写入默认组 (防污染/优选在服务端默认生效)
	_known=$(uci -q get smartdns.@smartdns[0].upstream_known 2>/dev/null)
	if [ "$_known" != "1" ]; then
		uci add smartdns server >/dev/null 2>&1
		uci set smartdns.@server[-1].name='primary'
		uci set smartdns.@server[-1].enabled='1'
		uci set smartdns.@server[-1].ip='114.114.114.114'
		uci set smartdns.@server[-1].port='53'
		uci set smartdns.@server[-1].type='udp'
		uci set smartdns.@smartdns[0].upstream_known='1'
	fi
	uci commit smartdns
	# dnsmasq 上游指向 SmartDNS (6053), 仅添加不存在时写入
	_up=$(uci -q get dhcp.@dnsmasq[0].server 2>/dev/null)
	case " $_up " in
	*"127.0.0.1#6053"*) : ;;
	*)
		uci add_list dhcp.@dnsmasq[0].server='127.0.0.1#6053' 2>/dev/null \
			|| uci set dhcp.@dnsmasq[0].server='127.0.0.1#6053'
		;;
	esac
	uci set dhcp.@dnsmasq[0].noresolv='1'
	uci commit dhcp
fi
exit 0
