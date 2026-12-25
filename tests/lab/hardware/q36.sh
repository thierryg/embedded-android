#!/system/bin/sh
# q36.sh - print network state: BPF pins, ethernet, routes, Wi-Fi, iptables and netd
ls /sys/fs/bpf/netd_shared /sys/fs/bpf/tethering | paste -sd' ' | fold -w 180 -s
echo; dumpsys ethernet; cmd ethernet help
ip -br addr | sed -E 's/([0-9a-f]{2}:){5}[0-9a-f]{2}/XX/g'; ip rule; ip route show table all | head -40
cmd wifi status; cmd connectivity help
iptables-save | head -60
dumpsys netd | head -80
