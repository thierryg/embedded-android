#!/bin/bash
# t36o.sh - print BPF network maps, routing rules, connectivity diagnostics and data saver state
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/36-bpf-maps; . ../lib.sh
push bin/netmaps
sh_root "$T/netmaps uids | sort -k4 -n -r | head -6; $T/netmaps ifaces; $T/netmaps rules 10069; $T/netmaps rules | head -8; $T/netmaps perms 10069; $T/netmaps perms 10070; $T/netmaps perms 2000; $T/netmaps tags | head -5; rm $T/netmaps"
echo == diag; sh_root "dumpsys connectivity --diag | head -40"
echo == rules; sh_root "ip rule; ip route show table buried_eth0; ip route get 8.8.8.8 mark 0x10064"
echo == ndc; sh_root "ndc 2>&1 | head -5; which ndc tcpdump; dumpsys connectivity --short 2>&1 | head -20; ls -l /sys/fs/bpf/netd_shared | head -4; cmd netpolicy set restrict-background true; bpftool map dump pinned /sys/fs/bpf/netd_shared/map_netd_data_saver_enabled_map; cmd netpolicy set restrict-background false; dumpsys netpolicy | grep -i 'restrict background\|Metered ifaces' | head"
