#!/bin/bash
# nohal.sh - second device: remove one HAL package at a time, restart, record what stops.
# Used by: ch. 48, table of the removed HALs; data of 48-bringup.
# nohal.sh - second device: remove one HAL package at a time, reboot, look at what happens.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
C=$REPO/examples/cuttlefish/cvd.sh
O=$AA_WORK/h/nohal; mkdir -p $O
# leave a clean second device: the disks are created again from the images
trap '$C stop; $C start --resume=false; $C stop' EXIT
$C start --resume=false
boot() { # wait for the end of a boot, at most $1 s; print the time or "no"
    local t=0
    sleep 8
    while [ $t -lt $1 ]; do
        [ "$(timeout 8 $C adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { echo "$t"; return; }
        sleep 3; t=$((t + 3))
    done
    echo no
}
timeout 60 $C adb root; sleep 3; timeout 60 $C adb remount 2>&1 | tail -3
timeout 60 $C adb reboot; echo "after remount: $(boot 120)"
timeout 60 $C adb root; sleep 3; timeout 60 $C adb remount 2>&1 | tail -2
$C sh 'touch /vendor/x && echo writable; rm -f /vendor/x; mkdir -p /vendor/saved' | tee $O/w
grep -q writable $O/w || exit 1
for h in "$@"; do
    n=${h//[*{\} ]/}
    $C sh "cd /vendor/apex; for f in $h; do mv \$f /vendor/saved/; done; ls /vendor/saved | wc -l; sync"
    timeout 60 $C adb reboot
    r=$(boot 100)
    echo "== $h: $r"
    timeout 20 $C adb shell getprop > $O/$n.prop 2>/dev/null
    timeout 30 $C adb logcat -d -b all > $O/$n.log 2>/dev/null
    grep -aE "Waited one second for|Waiting for service|FATAL EXCEPTION IN SYSTEM|crash_dump.*system_server|Service .* (exited|killed|crashed)" $O/$n.log | sed 's/^[0-9-]* [0-9:.]* *[0-9]* *[0-9]* //' | sort | uniq -c | sort -rn | head -8 | cut -c1-200
    timeout 60 $C adb root >/dev/null 2>&1 || { echo "no adb any more, end"; exit; }; sleep 2
    $C sh "mount -o remount,rw /vendor 2>/dev/null; mv /vendor/saved/* /vendor/apex/; ls /vendor/saved | wc -l; sync"
done
