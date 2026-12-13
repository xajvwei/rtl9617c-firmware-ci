#!/bin/sh

RED="\033[31m"
GREEN="\033[32m"
YELLOW="\033[33m"
BLUE="\033[34m"
CYAN="\033[36m"
WHITE="\033[37m"
GRAY="\033[90m"
BOLD="\033[1m"
NC="\033[0m"

[ -r /etc/openwrt_release ] && . /etc/openwrt_release || true  # guarded: missing file must not abort profile.d sourcing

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
uptime=$(awk '{print int($1/86400)"天 "int(($1%86400)/3600)"小时 "int(($1%3600)/60)"分钟"}' /proc/uptime)

cpu_model=$(grep -m1 'model name' /proc/cpuinfo | sed -e 's/^.*://' -e 's/^ *//')
mem_total_mb=$((memory_total / 1024))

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
    rx_mb=$(awk -v b="$rx" 'BEGIN{printf "%.2f", b/1024/1024}')
    tx_mb=$(awk -v b="$tx" 'BEGIN{printf "%.2f", b/1024/1024}')
    line="${CYAN}${BOLD}${iface}:${NC} ${WHITE}${ip}${NC} (↓${GREEN}${rx_mb} MB${NC} / ↑${YELLOW}${tx_mb} MB${NC})"
    net_info="${net_info}${line}"$'\n'
done

TOP_SEP="================================================================"
MID_SEP="----------------------------------------------------------------"

echo -e "${CYAN}${BOLD}${TOP_SEP}${NC}"
printf "  ${CYAN}${BOLD}> OpenWrt 系统信息${NC}\n"
echo -e "${CYAN}${BOLD}${TOP_SEP}${NC}"

printf "  ${BLUE}${BOLD}[*] 系统时间    ${NC}${WHITE}%s${NC}\n" "$time_cur"
printf "  ${BLUE}${BOLD}[~] 运行时间    ${NC}${WHITE}%s${NC}\n" "$uptime"
printf "  ${BLUE}${BOLD}[@] CPU型号     ${NC}${WHITE}%s${NC}\n" "$cpu_model"
printf "  ${BLUE}${BOLD}[#] 总内存      ${NC}${WHITE}%s MB${NC}\n" "$mem_total_mb"
printf "  ${BLUE}${BOLD}[=] 设备架构    ${NC}${WHITE}%s${NC}\n" "$target_arch"
printf "  ${BLUE}${BOLD}[^] 内核版本    ${NC}${WHITE}%s${NC}\n" "$firmware_ver"
printf "  ${BLUE}${BOLD}[□] 分区使用    ${NC}${WHITE}%s / %s${NC}\n" "$overlay_used" "$overlay_total"

echo -e "${GRAY}${MID_SEP}${NC}"

printf "  ${BLUE}${BOLD}[%%] 系统负载    ${NC}${GREEN}%s${NC}\n" "$load_average"
printf "  ${BLUE}${BOLD}[&] 内存使用    ${NC}${GREEN}%s%%${NC}\n" "$memory_usage"
printf "  ${BLUE}${BOLD}[$] Swap使用    ${NC}${GREEN}%s%%${NC}\n" "$swap_mem"
printf "  ${BLUE}${BOLD}[▣] 磁盘使用    ${NC}${GREEN}%s%%${NC}\n" "$usageof"

echo -e "${GRAY}${MID_SEP}${NC}"

printf "  ${BLUE}${BOLD}[○] 网络接口${NC}\n"
printf "%s" "$net_info" | while IFS= read -r line; do
    [ -n "$line" ] && echo -e "      ${GRAY}├─${NC} ${line}"
done

echo -e "${CYAN}${BOLD}${TOP_SEP}${NC}\n"