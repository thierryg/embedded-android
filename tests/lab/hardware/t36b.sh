#!/bin/bash
# t36b.sh - check background network rules per UID with ping and nc, and local network permissions
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/36-bpf-maps; . ../lib.sh
echo "== shell"; sh_user "ping -c 2 -W 1 192.168.97.1 | tail -2"
sh_root "$T/netmaps rules 10069; $T/netmaps rules 10070; bpftool map dump pinned /sys/fs/bpf/netd_shared/map_netd_local_net_access_map | head -60"
sh_user "cmd connectivity set-background-networking-enabled-for-uid 10069 true; cmd connectivity set-background-networking-enabled-for-uid 10070 true"
sh_root "$T/netmaps rules 10069"
echo "== calendar, allowed"; sh_root "su 10069 ping -c 1 -W 1 192.168.97.1 2>&1 | tail -2; su 10069 ping -c 1 -W 1 8.8.8.8 2>&1 | tail -2"
echo "== camera2, allowed"; sh_root "su 10070 ping -c 1 -W 1 192.168.97.1 2>&1 | tail -2; su 10070 ping -c 1 -W 1 8.8.8.8 2>&1 | tail -2; su 10070 nc -w 2 192.168.97.1 53 </dev/null; echo nc \$?; su 10110 nc -w 2 192.168.97.1 53 </dev/null; echo nc \$?"
sh_user "cmd connectivity set-background-networking-enabled-for-uid 10069 false; cmd connectivity set-background-networking-enabled-for-uid 10070 false"
sh_root "$T/netmaps rules 10069; dumpsys package com.android.camera2 | grep -E 'targetSdk|LOCAL_NET|INTERNET'; dumpsys package com.android.calendar | grep -E 'targetSdk|LOCAL_NET|INTERNET'"
