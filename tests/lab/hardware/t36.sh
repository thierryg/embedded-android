#!/bin/bash
# t36.sh - read netd BPF maps and check that blocking an application network stops its ping
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/36-bpf-maps; . ../lib.sh
push bin/netmaps
sh_root "$T/netmaps uids; $T/netmaps ifaces; $T/netmaps rules | head -20; $T/netmaps tags | head; for u in 2000 1000 10070 10101 10110; do $T/netmaps perms \$u; done"
sh_user "$T/netmaps uids"
uid=$(sh_user "pm list packages -U com.android.calendar" | grep -oE 'uid:[0-9]+' | cut -d: -f2); echo "calendar $uid"
sh_root "$T/netmaps perms $uid"
sh_root "su $uid ping -c 1 -W 1 192.168.97.1 2>&1 | tail -3"
sh_user "cmd connectivity set-chain3-enabled true; cmd connectivity set-package-networking-enabled false com.android.calendar"
sh_root "$T/netmaps rules | head -3; $T/netmaps rules $uid"
sh_root "su $uid ping -c 1 -W 1 192.168.97.1 2>&1 | tail -3"
sh_user "cmd connectivity set-package-networking-enabled true com.android.calendar; cmd connectivity set-chain3-enabled false"
sh_root "$T/netmaps rules $uid"
sh_root "su $uid ping -c 1 -W 1 192.168.97.1 2>&1 | tail -3"
