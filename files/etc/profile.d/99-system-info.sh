#!/bin/sh
# 99-system-info.sh — 登陆 MOTD（已调整排版：统一两列对齐 + 运行时长显示）
# 来源用户上传 system_info.sh，仅作排版与字段整理，不改数据采集逻辑。

RED="\033[31m"; GREEN="\033[32m"; YELLOW="\033[33m"; BLUE="\033[34m"
PURPLE="\033[35m"; CYAN="\033[36m"; WHITE="\033[37m"; BOLD="\033[1m"; NC="\033[0m"

get_color() {
    pct=$1
    if [ $pct -lt 60 ]; then echo "$GREEN"
    elif [ $pct -lt 80 ]; then echo "$YELLOW"
    else echo "$RED"
    fi
}

if [ -r /etc/openwrt_release ]; then . /etc/openwrt_release; fi
welcome="${DISTRIB_DESCRIPTION:-OpenWrt}"

memory_total=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)
memory_free=$(awk '/^MemFree:/ {print $2}' /proc/meminfo)
buffers=$(awk '/^Buffers:/ {print $2}' /proc/meminfo)
cached=$(awk '/^Cached:/ {print $2}' /proc/meminfo)
sreclaimable=$(awk '/^SReclaimable:/ {print $2}' /proc/meminfo)
swap_total=$(awk '/^SwapTotal:/ {print $2}' /proc/meminfo)
swap_free=$(awk '/^SwapFree:/ {print $2}' /proc/meminfo)

if [ "$memory_total" -gt 0 ]; then
    memory_usage=$(( (memory_total - memory_free - buffers - cached - sreclaimable) * 100 / memory_total ))
else
    memory_usage=0
fi

if [ "$swap_total" -gt 0 ]; then
    swap_mem=$(( (swap_total - swap_free) * 100 / swap_total ))
else
    swap_mem=0
fi

usageof=$(df -h / 2>/dev/null | awk '/\// {print $(NF-1)}' | tr -d '%')
load_average=$(awk '{print $1}' /proc/loadavg)
time_cur=$(date '+%Y-%m-%d %a %H:%M:%S %Z')

# 运行时长（uptime 秒 → 天/小时/分）
UP_SEC=$(awk '{print int($1)}' /proc/uptime)
up_days=$(( UP_SEC / 86400 ))
up_h=$(( (UP_SEC % 86400) / 3600 ))
up_m=$(( (UP_SEC % 3600) / 60 ))
if [ "$up_days" -gt 0 ]; then uptime="${up_days} 天 ${up_h} 小时 ${up_m} 分钟"
elif [ "$up_h" -gt 0 ]; then uptime="${up_h} 小时 ${up_m} 分钟"
else uptime="${up_m} 分钟"
fi

cpu_model=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | sed -e 's/^ *//')
mem_total_mb=$((memory_total / 1024))
[ -z "$mem_total_mb" ] && mem_total_mb=0
if [ -r /etc/openwrt_release ] && grep -Eq "x86" /etc/openwrt_release; then
    [ -d /sys/firmware/efi ] && target_arch="x86_64 - UEFI" || target_arch="x86_64 - BIOS"
else
    target_arch=$(grep "DISTRIB_ARCH=" /etc/openwrt_release 2>/dev/null | awk -F "'" '{print $2}')
fi

# ---- CpuMark: 取 CPU 频率作为参考（单位 MHz）----
cpu_mark=""
cpu_mhz=$(grep -m1 'cpu MHz' /proc/cpuinfo 2>/dev/null | awk -F: '{printf "%.0f", $2}')
[ -n "$cpu_mhz" ] && cpu_mark="${cpu_mhz} MHz" || cpu_mark="未知"

# ---- 温度：读取 thermal_zone ----
cpu_temp=""
for z in /sys/class/thermal/thermal_zone*; do
    [ -r "$z/temp" ] || continue
    t=$(cat "$z/temp" 2>/dev/null)
    [ -n "$t" ] || continue
    cpu_temp=$(awk -v t="$t" 'BEGIN{printf("%.1f\u00b0C", t/1000)}')
    break
done
[ -z "$cpu_temp" ] && cpu_temp="未知"

firmware_ver=$(uname -r)
overlay_used=$(df -h /overlay 2>/dev/null | awk '/overlay/ {print $3}')
overlay_total=$(df -h /overlay 2>/dev/null | awk '/overlay/ {print $2}')

net_info=""
for iface in $(/sbin/ip -4 addr show 2>/dev/null | awk '/inet / && $2 !~ /127.0.0.1/ {print $NF}'); do
    ip=$(/sbin/ip -4 addr show "$iface" 2>/dev/null | awk '/inet / {print substr($2, 1, index($2,"/")-1)}')
    rx=$(cat /sys/class/net/$iface/statistics/rx_bytes 2>/dev/null)
    tx=$(cat /sys/class/net/$iface/statistics/tx_bytes 2>/dev/null)
    rx_mb=$(awk -v b=$rx 'BEGIN{printf "%.2f", b/1024/1024}')
    tx_mb=$(awk -v b=$tx 'BEGIN{printf "%.2f", b/1024/1024}')
    line="$iface: $ip (↓$rx_mb MB / ↑$tx_mb MB)"
    net_info="$net_info$line\n"
done

# ===== 输出界面：统一两列对齐（颜色必须在 printf 格式串里，由 printf 解释 \033）=====
ROW() {
    lbl="$1"; col="$2"; vcol="$3"; val="$4"
    printf "  ${col}%-18s${NC} ${vcol}%s${NC}\n" "$lbl" "$val"
}

printf "${CYAN}${BOLD}=========================================================${NC}\n"
ROW "🕒 系统时间:" "$BLUE" "$WHITE" "$time_cur"
ROW "⏱️ 运行时长:" "$BLUE" "$WHITE" "$uptime"
ROW "🖥️ CPU 型号:" "$PURPLE" "$WHITE" "${cpu_model:-未知} CpuMark: ${cpu_mark}"
ROW "🧠 总内存:" "$BLUE" "$WHITE" "${mem_total_mb}MB"
ROW "🎯 设备架构:" "$BLUE" "$WHITE" "$target_arch"
ROW "🌡️ 温度:" "$BLUE" "$WHITE" "${cpu_temp:-未知}"
ROW "🔒 内核版本:" "$BLUE" "$WHITE" "$firmware_ver"
ROW "📂 分区使用:" "$BLUE" "$WHITE" "${overlay_used} / ${overlay_total}"
printf "${CYAN}=========================================================${NC}\n"

load_val=$(echo "$load_average" | cut -d. -f1)
load_color=$(get_color $load_val)
ROW "⚡ 系统负载:" "$load_color" "$load_color" "$load_average"

mem_color=$(get_color $memory_usage)
ROW "💾 内存使用:" "$mem_color" "$mem_color" "${memory_usage}%"

swap_color=$(get_color $swap_mem)
ROW "📝 Swap 使用:" "$swap_color" "$swap_color" "${swap_mem}%"

disk_color=$(get_color $usageof)
ROW "🗂️ 磁盘使用:" "$disk_color" "$disk_color" "${usageof}%"
printf "${CYAN}=========================================================${NC}\n"

printf "  ${CYAN}🌐 网络接口地址与流量:${NC}\n"
printf "%s" "$net_info" | while read -r line; do
    [ -n "$line" ] && printf "  ${WHITE}•  ${GREEN}%-44s${NC}\n" "$line"
done

printf "${CYAN}${BOLD}=========================================================${NC}\n\n"
