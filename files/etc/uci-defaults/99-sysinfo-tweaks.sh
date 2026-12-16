#!/bin/sh
# 在 LuCI 状态 -> 系统 页面中显示 CpuMark 与 温度
# 通过 /etc/sysinfo 文件向 LuCI 提供扩展字段；
# SSH 登录 MOTD（99-system-info.sh）也会一并显示。
# 首次启动执行一次，生成 /etc/sysinfo。

SYSINFO=/etc/sysinfo

# ---- 读取 CPU 型号 ----
CPU_MODEL=$(grep -m1 'model name' /proc/cpuinfo 2>/dev/null | cut -d: -f2 | sed -e 's/^ *//')
[ -z "$CPU_MODEL" ] && CPU_MODEL="未知"

# ---- 读取 CPU 频率（作为 CpuMark 的简单参考，单位 MHz）----
CPU_MARK=$(grep -m1 'cpu MHz' /proc/cpuinfo 2>/dev/null | awk -F: '{printf "%.0f MHz", $2}' | sed -e 's/^ *//')
[ -z "$CPU_MARK" ] && CPU_MARK="未知"

# ---- 读取 CPU 温度 ----
CPU_TEMP=""
for z in /sys/class/thermal/thermal_zone*; do
    [ -r "$z/temp" ] || continue
    t=$(cat "$z/temp" 2>/dev/null)
    [ -n "$t" ] || continue
    CPU_TEMP=$(awk -v t="$t" 'BEGIN{printf("%.1f\u00b0C", t/1000)}')
    break
done
[ -z "$CPU_TEMP" ] && CPU_TEMP="未知"

# ---- 生成 /etc/sysinfo ----
cat > "$SYSINFO" <<EOF
CpuMark: $CPU_MARK
Temperature: $CPU_TEMP
EOF

exit 0
