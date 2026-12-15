#!/bin/sh
# 注册本地 kmod 软件源 (内置仓库 /www/kmods, 由 uhttpd 提供 http://127.0.0.1/kmods/)
# 索引: http://127.0.0.1/kmods/packages.adb (apk v3, 构建时用 host apk mkndx 生成)
#
# apk-tools 3 只读取 /etc/apk/repositories.d/*.list; 且带 @tag 的源默认不参与 apk add。
# 因此这里写无 tag 的 ndx 行并直接指向索引文件: apk 会按 ${name}-${version}.apk
# 从索引所在目录取包 (apk-repositories(5): ndx 类型的默认 pkgname-spec)。
# 幂等: 覆盖写同名 .list; 顺手清掉早期写错的 .conf (apk 根本不读 .conf)。
mkdir -p /etc/apk/repositories.d
rm -f /etc/apk/repositories.d/local-kmods.conf
printf 'ndx http://127.0.0.1/kmods/packages.adb\n' > /etc/apk/repositories.d/local-kmods.list

# 本机自建 .apk / 索引均未签名, 安装时 --allow-untrusted 需作为全局选项放在 add 之前:
#   apk update && apk --allow-untrusted add kmod-wireguard
# 或直接装本地文件: apk --allow-untrusted add /www/kmods/kmod-wireguard-*.apk
exit 0
