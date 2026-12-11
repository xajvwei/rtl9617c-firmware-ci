#!/bin/sh
# system_info.sh - 系统信息显示脚本
# 放置在 /etc/profile.d/ 目录下，登录时自动执行

echo "============================================"
echo "        RTL9617C 固件系统信息"
echo "============================================"
echo "设备型号: $(cat /tmp/sysinfo/model 2>/dev/null || echo 'Unknown')"
echo "固件版本: $(cat /etc/openwrt_version 2>/dev/null || cat /etc/openwrt_release 2>/dev/null | grep VERSION | cut -d\"'\" -f2 || echo 'Unknown')"
echo "内核版本: $(uname -r)"
echo "架构: $(uname -m)"
echo "运行时间: $(uptime | awk -F'up ' '{print $2}' | awk -F',' '{print $1}')"
echo "系统负载: $(cat /proc/loadavg | awk '{print $1", "$2", "$3}')"
echo "内存使用: $(free -h | awk '/Mem:/ {print $3"/"$2}')"
echo "Flash使用: $(df -h /overlay 2>/dev/null | awk 'NR==2 {print $3"/"$2" ("$5")"}')"
echo "============================================"
echo "网络接口:"
ip -br addr show | grep -v "lo" | while read line; do
    echo "  $line"
done
echo "============================================"
echo "PON 状态:"
if [ -f /sys/class/pon/pon0/state ]; then
    cat /sys/class/pon/pon0/state 2>/dev/null | while read line; do
        echo "  $line"
    done
else
    echo "  PON 接口未就绪"
fi
echo "============================================"
echo "登录地址: http://192.168.1.1 或 http://immortalwrt.lan"
echo "用户: root (无密码)"
echo "============================================"