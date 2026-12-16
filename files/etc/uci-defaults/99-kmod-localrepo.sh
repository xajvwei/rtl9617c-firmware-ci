#!/bin/sh
# 99-kmod-localrepo.sh — 首次启动注册本地 kmod 软件源
# 由 uhttpd 提供 http://127.0.0.1/kmods，索引为 /www/kmods/packages.adb
# 自建未签名包，安装时需 apk add --allow-untrusted kmod-xxx

mkdir -p /etc/apk/repositories.d
printf '@local http://127.0.0.1/kmods\n' > /etc/apk/repositories.d/local-kmods.conf
exit 0
