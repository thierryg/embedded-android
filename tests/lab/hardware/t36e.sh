#!/bin/bash
# t36e.sh - plug a simulated ethernet cable, set a static address, and observe routes after unplug
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/36-ethernet; . ../lib.sh
push ethtool; push cable.sh; push bin/ethtool.apk
sh_root "ls -l /data/misc/apexdata/com.android.tethering/misc/ethernet 2>&1"
sh_root "$T/ethtool list 2>&1"
sh_root "sh $T/cable.sh plug eth9 10.9.0.1/24 2>&1; cat $T/cable.pid; ip -br link show eth9"
sh_root "$T/ethtool static eth9 10.9.0.2/24 10.9.0.1 2>&1; $T/ethtool list 2>&1"
(sh_root "$T/ethtool watch 9 10.9.0.1 7777 2>&1") &
sleep 6
sh_root "ip rule | grep eth9; ip route show table eth9; $T/cable.sh link down"
wait
sh_root "dumpsys connectivity | grep eth9 | head -3 | cut -c1-400; $T/cable.sh unplug eth9 2>&1; ls -l /data/misc/apexdata/com.android.tethering/misc/ethernet 2>&1; ip -br link show eth9 2>&1"
