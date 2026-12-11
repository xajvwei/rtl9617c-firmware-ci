#!/bin/sh

# 统一颜色（和你现在的风格一致）
RED="\033[31m"
GREEN="\033[32m"
YELLOW="\033[33m"
BLUE="\033[34m"
PURPLE="\033[35m"
CYAN="\033[36m"
WHITE="\033[37m"
BOLD="\033[1m"
NC="\033[0m"

# 颜色智能判断
get_color() {
    pct=$1
    if [ $pct -lt 60 ]; then echo "$GREEN"
    elif [ $pct -lt 80 ]; then echo "$YELLOW"
    else echo "$RED"
    fi
}

# ==================== 读取系统信息 ====================
. /etc/openwrt_release
welcome="$DISTRIB_DESCRIPTION"

# 内存信息
memory_total=$(cat /proc/meminfo | awk '/^MemTotal:/ {print $2}')
memory_free=$(cat /proc/meminfo | awk '/^MemFree:/ {print $2}')
buffers=$(cat /proc/meminfo | awk '/^Buffers:/ {print $2}')
cached=$(cat /proc/meminfo | awk '/^Cached:/ {print $2}')
sreclaimable=$(cat /proc/meminfo | awk '/^SReclaimable:/ {print $2}')
swap_total=$(cat /proc/meminfo | awk '/^SwapTotal:/ {print $2}')
swap_free=$(cat /proc/meminfo | awk '/^SwapFree:/ {print $2}')

# 计算内存使用率
if [ "$memory_total" -gt 0 ]; then
    memory_usage=$(( (memory_total - memory_free - buffers - cached - sreclaimable) * 100 / memory_total ))
else
    memory_usage=0
fi

# 计算Swap
if [ "$swap_total" -gt 0 ]; then
    swap_mem=$(( (swap_total - swap_free) * 100 / swap_total ))
else
    swap_mem=0
fi

# 其他信息
usageof=$(df -h / | awk '/\// {print $(NF-1)}' | tr -d '%')
load_average=$(awk '{print $1}' /proc/loadavg)
time_cur=$(date)
uptime=$(awk '{print int($1/86400)"天 "int(($1%86400)/3600)"小时 "int(($1%3600)/60)"分钟"}' /proc/uptime)

# 硬件信息
cpu_model=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | sed -e 's/^ *//')
mem_total_mb=$((memory_total / 1024))
if grep -Eq "x86" /etc/openwrt_release ; then
    [ -d /sys/firmware/efi ] && target_arch="x86_64 - UEFI" || target_arch="x86_64 - BIOS"
else
    target_arch=$(grep "DISTRIB_ARCH=" /etc/openwrt_release | awk -F "'" '{print $2}')
fi
firmware_ver=$(uname -r)
overlay_used=$(df -h /overlay | awk '/overlay/ {print $3}')
overlay_total=$(df -h /overlay | awk '/overlay/ {print $2}')

# ==================== 网络接口流量统计（修复兼容版）====================
net_info=""
for iface in $(/sbin/ip -4 addr show | awk '/inet / && $2 !~ /127.0.0.1/ {print $NF}' 2>/dev/null); do
    ip=$(/sbin/ip -4 addr show "$iface" | awk '/inet / {print substr($2, 1, index($2,"/")-1)}' 2>/dev/null)
    rx=$(cat /sys/class/net/$iface/statistics/rx_bytes 2>/dev/null)
    tx=$(cat /sys/class/net/$iface/statistics/tx_bytes 2>/dev/null)

    rx_mb=$(awk -v b=$rx 'BEGIN{printf "%.2f", b/1024/1024}')
    tx_mb=$(awk -v b=$tx 'BEGIN{printf "%.2f", b/1024/1024}')

    line="$iface: $ip (↓$rx_mb MB / ↑$tx_mb MB)"
    net_info="$net_info$line\n"
done

# ==================== 输出界面 ====================
#echo -e "\n${CYAN}${BOLD}=========================================================${NC}"
#printf "  ${PURPLE}${BOLD}🚀  %-44s${NC}\n" "$welcome"
echo -e "${CYAN}${BOLD}=========================================================${NC}"

printf "  ${BLUE}🕒 系统时间:${NC}  ${WHITE}%-38s${NC}\n" "$time_cur"
printf "  ${BLUE}⏱️  运行时间:${NC}  ${WHITE}%-38s${NC}\n" "$uptime"
printf "  ${PURPLE}🖥️ CPU型号:${NC}  ${WHITE}%-38s${NC}\n" " $cpu_model"
printf "  ${BLUE}🧠 总内存:${NC}    ${WHITE}%-38s${NC}\n" "${mem_total_mb}MB"
printf "  ${BLUE}🎯 设备架构:${NC}  ${WHITE}%-38s${NC}\n" "$target_arch"
printf "  ${BLUE}🔒 内核版本:${NC}  ${WHITE}%-38s${NC}\n" "$firmware_ver"
printf "  ${BLUE}📂 分区使用:${NC}  ${WHITE}%-38s${NC}\n" "${overlay_used} / ${overlay_total}"
echo -e "${CYAN}=========================================================${NC}"

# 负载/内存/磁盘预警
load_val=$(echo "$load_average" | cut -d. -f1)
load_color=$(get_color $load_val)
printf "  ${load_color}⚡  系统负载:${NC}  ${load_color}%-38s${NC}\n" "$load_average"

mem_color=$(get_color $memory_usage)
printf "  ${mem_color}💾 内存使用:${NC}  ${mem_color}%-38s${NC}\n" "${memory_usage}%"

swap_color=$(get_color $swap_mem)
printf "  ${swap_color}📝 Swap 使用:${NC} ${swap_color}%-38s${NC}\n" "${swap_mem}%"

disk_color=$(get_color $usageof)
printf "  ${disk_color}🗂️ 磁盘使用:${NC} ${disk_color}%-38s${NC}\n" "${usageof}%"
echo -e "${CYAN}=========================================================${NC}"

# 网络接口地址+流量
echo -e "  ${CYAN}🌐 网络接口地址与流量:${NC}"
echo -e "$net_info" | while read -r line; do
    [ -n "$line" ] && printf "  ${WHITE}•  ${GREEN}%-44s${NC}\n" "$line"
done

echo -e "${CYAN}${BOLD}=========================================================${NC}\n"