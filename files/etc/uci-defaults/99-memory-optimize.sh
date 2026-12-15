#!/bin/sh
# 99-memory-optimize.sh — 启动内存优化（仅在有可用内存优化项时生效）
# 原理：RTL9617C 机型出厂内存有限（多为 512MB/1GB），常驻服务越多空闲内存越低。
# 本脚本仅做低风险调优：禁止无必要的常驻守护进程、低内存时回收缓存。
# 涉及的服务包（nlbwmon / miniupnpd）在固件里仅保留 LuCI 页面，进程默认不常驻。

# 1) nlbwmon 流量统计：默认不启动（需要时在 LuCI 里手动开启即可）
if [ -x /etc/init.d/nlbwmon ]; then
    /etc/init.d/nlbwmon disable 2>/dev/null || true
fi

# 2) miniupnpd (UPnP)：默认不启动（需要时在 LuCI 里开启）
if [ -x /etc/init.d/miniupnpd ]; then
    /etc/init.d/miniupnpd disable 2>/dev/null || true
fi

# 3) 关闭不必要的缓存回收倾向：留给应用更多可用内存
if [ -w /proc/sys/vm/drop_caches ]; then
    # 仅在可用内存极低时触发回收，避免抖动
    avail=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)
    total=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)
    if [ -n "$avail" ] && [ -n "$total" ] && [ "$total" -gt 0 ]; then
        pct=$(( avail * 100 / total ))
        if [ "$pct" -lt 10 ]; then
            sync
            echo 3 > /proc/sys/vm/drop_caches 2>/dev/null || true
        fi
    fi
fi

# 4) 降低后台任务对内存的占用倾向（仅对支持的内核）
if [ -w /proc/sys/vm/swappiness ]; then
    cur=$(cat /proc/sys/vm/swappiness 2>/dev/null)
    if [ "$cur" != "10" ]; then
        echo 10 > /proc/sys/vm/swappiness 2>/dev/null || true
    fi
fi

# 5) 禁用可能在后台空转的统计服务（若已安装）
for svc in nlbwmon miniupnpd; do
    [ -x "/etc/init.d/$svc" ] && /etc/init.d/$svc stop 2>/dev/null || true
done

exit 0
