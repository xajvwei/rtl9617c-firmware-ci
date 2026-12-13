#!/bin/sh
# 注册本地 kmod 软件源 (内置仓库 /www/kmods, 由 uhttpd 提供 http://127.0.0.1/kmods/)
# 索引: http://127.0.0.1/kmods/packages.adb
# 幂等: 已存在同名源则不重复添加
mkdir -p /etc/apk/repositories.d
printf '@local http://127.0.0.1/kmods\n' > /etc/apk/repositories.d/local-kmods.conf
# 说明: 本机自建 .apk 未签名, 安装时 apk 默认可能拒绝, 使用时加 --allow-untrusted:
#   apk add --allow-untrusted kmod-wireguard
# 或在系统级允许: 在 /etc/apk/repositories 里本源后另加系统选项即不再提示 (简单起见不强制改全局配置)
exit 0
