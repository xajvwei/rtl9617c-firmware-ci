#!/bin/sh
# scripts/system_info.sh — 登录欢迎信息（新版，带颜色输出）
# 源码; 编译时部署为 /etc/profile.d/99-system-info.sh (ash 兼容: printf + 仅 TTY 发颜色码)

RED=""
GREEN=""
YELLOW=""
BLUE=""
CYAN=""
WHITE=""
GRAY=""
BOLD=""
NC=""
if [ -t 1 ]; then
    RED=$(printf '\033[31m')
    GREEN=$(printf '\033[32m')
    YELLOW=$(printf '\033[33m')
    BLUE=$(printf '\033[34m')
    CYAN=$(printf '\033[36m')
    WHITE=$(printf '\033[37m')
    GRAY=$(printf '\033[90m')
    BOLD=$(printf '\033[1m')
    NC=$(printf '\033[0m')
fi

[ -r /etc/openwrt_release ] && . /etc/openwrt_release || true

memory_total=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)
memory_avail=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)
swap_total=$(awk '/^SwapTotal:/ {print $2}' /proc/meminfo)
swap_free=$(awk '/^SwapFree:/ {print $2}' /proc/meminfo)

memory_usage=0
if [ -n "$memory_total" ] && [ "$memory_total" -gt 0 ] && [ -n "$memory_avail" ]; then
    memory_usage=$(( (memory_total - memory_avail) * 100 / memory_total ))
fi

swap_mem=0
if [ -n "$swap_total" ] && [ "$swap_total" -gt 0 ]; then
    swap_mem=$(( (swap_total - swap_free) * 100 / swap_total ))
fi

usageof=$(df -h / 2>/dev/null | awk '/\// {print $(NF-1)}' | tr -d '%')
load_average=$(awk '{print $1}' /proc/loadavg)
time_cur=$(date)
uptime=$(awk '{d=int($1/86400); h=int(($1%86400)/3600); m=int(($1%3600)/60); printf "%d天 %d小时 %d分钟", d, h, m}' /proc/uptime)

cpu_model=$(grep -m1 'model name' /proc/cpuinfo | sed -e 's/^.*://' -e 's/^ *//')
mem_total_mb=$(( ${memory_total:-0} / 1024 ))

target_arch=""
case "$DISTRIB_ARCH" in
    x86_64)
        if [ -d /sys/firmware/efi ]; then
            target_arch="x86_64 - UEFI"
        else
            target_arch="x86_64 - BIOS"
        fi
        ;;
    *)
        target_arch="$DISTRIB_ARCH"
        ;;
esac

firmware_ver=$(uname -r)
overlay_used="-"
overlay_total="-"
if df -h /overlay >/dev/null 2>&1; then
    overlay_used=$(df -h /overlay | awk '/overlay/ {print $3}')
    overlay_total=$(df -h /overlay | awk '/overlay/ {print $2}')
fi

net_info=""
for iface in $(/sbin/ip -4 addr show 2>/dev/null | awk '/inet / && $2 !~ /127.0.0.1/ {print $NF}'); do
    ip=$(/sbin/ip -4 addr show "$iface" 2>/dev/null | awk '/inet / {sub(/\/.*/,"",$2); print $2; exit}')
    rx=$(cat /sys/class/net/"$iface"/statistics/rx_bytes 2>/dev/null)
    tx=$(cat /sys/class/net/"$iface"/statistics/tx_bytes 2>/dev/null)
    rx_mb=$(awk -v b="${rx:-0}" 'BEGIN{printf "%.2f", b/1024/1024}')
    tx_mb=$(awk -v b="${tx:-0}" 'BEGIN{printf "%.2f", b/1024/1024}')
    line="${CYAN}${BOLD}${iface}:${NC} ${WHITE}${ip}${NC} (↓${GREEN}${rx_mb} MB${NC} / ↑${YELLOW}${tx_mb} MB${NC})"
    net_info="${net_info}${line}
"
done

TOP_SEP="================================================================"
MID_SEP="----------------------------------------------------------------"

printf "%s%s%s\n" "$CYAN" "$BOLD" "$TOP_SEP"
printf "  %s%s> OpenWrt 系统信息%s\n" "$CYAN" "$BOLD" "$NC"
printf "%s%s%s\n" "$CYAN" "$BOLD" "$TOP_SEP"

printf "  %s%s[*] 系统时间    %s%s%s\n" "$BLUE" "$BOLD" "$NC" "$WHITE" "$time_cur"
printf "  %s%s[~] 运行时间    %s%s%s\n" "$BLUE" "$BOLD" "$NC" "$WHITE" "$uptime"
printf "  %s%s[@] CPU型号     %s%s%s\n" "$BLUE" "$BOLD" "$NC" "$WHITE" "$cpu_model"
printf "  %s%s[#] 总内存      %s%s%s MB%s\n" "$BLUE" "$BOLD" "$NC" "$WHITE" "$mem_total_mb" "$NC"
printf "  %s%s[=] 设备架构    %s%s%s%s\n" "$BLUE" "$BOLD" "$NC" "$WHITE" "$target_arch" "$NC"
printf "  %s%s[^] 内核版本    %s%s%s%s\n" "$BLUE" "$BOLD" "$NC" "$WHITE" "$firmware_ver" "$NC"
printf "  %s%s[□] 分区使用    %s%s%s / %s%s\n" "$BLUE" "$BOLD" "$NC" "$WHITE" "$overlay_used" "$overlay_total" "$NC"

printf "%s%s%s\n" "$GRAY" "$MID_SEP" "$NC"

printf "  %s%s[%%] 系统负载    %s%s%s%s\n" "$BLUE" "$BOLD" "$NC" "$GREEN" "$load_average" "$NC"
printf "  %s%s[&] 内存使用    %s%s%s%%%s\n" "$BLUE" "$BOLD" "$NC" "$GREEN" "$memory_usage" "$NC"
printf "  %s%s[$] Swap使用    %s%s%s%%%s\n" "$BLUE" "$BOLD" "$NC" "$GREEN" "$swap_mem" "$NC"
printf "  %s%s[▣] 磁盘使用    %s%s%s%%%s\n" "$BLUE" "$BOLD" "$NC" "$GREEN" "$usageof" "$NC"

printf "%s%s%s\n" "$GRAY" "$MID_SEP" "$NC"

printf "  %s%s[○] 网络接口%s\n" "$BLUE" "$BOLD" "$NC"
printf "%s" "$net_info" | while IFS= read -r line; do
    [ -n "$line" ] && printf "      %s%s%s %s\n" "$GRAY" "├─" "$NC" "$line"
done

printf "%s%s%s\n\n" "$CYAN" "$BOLD" "$TOP_SEP"
