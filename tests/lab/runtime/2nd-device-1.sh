#!/bin/bash
# 2nd-device-1.sh - computer: second device, log of a first boot, kill of system_server, first Watchdog test
# session 1 on the second device: boot log, USAP, crash of system_server, watchdog
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"; P=$REPO S=$LAB
export AA_WORK=$S/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
C=$P/examples/cuttlefish/cvd.sh; O=$S/w/build/d2
$C start > $O/start.txt 2>&1
R() { $C adb shell su root sh -c "'$1'" </dev/null 2>&1 | tr -d '\r'; }
sleep 5
R 'logcat -d -b all' > $O/boot-logcat.txt
R 'dmesg' > $O/boot-dmesg.txt
R 'getprop' > $O/getprop.txt
R 'input keyevent 82; wm dismiss-keyguard'
echo "== launch without usap"; for i in 1 2 3 4; do R 'am force-stop com.android.settings; sleep 1; am start -W -n com.android.settings/.Settings | grep TotalTime'; done
echo "== usap"
R 'setprop dalvik.vm.usap_pool_enabled true; sleep 61; am force-stop com.android.settings; am start -W -n com.android.settings/.Settings | grep TotalTime; sleep 5; ps -A -o PID,PPID,RSS,LABEL,NAME | grep -E "usap|zygote"; grep -E "^(Pss|Rss|Private_Dirty)" /proc/$(pidof usap64 | cut -d" " -f1)/smaps_rollup'
for i in 1 2 3 4; do R 'am force-stop com.android.settings; sleep 4; am start -W -n com.android.settings/.Settings | grep TotalTime'; done
R 'logcat -d | grep -iE "usap" | tail -30'
R 'setprop dalvik.vm.usap_pool_enabled false'
echo "== hang"
R 'logcat -c; getprop | grep sys.system_server; echo; date; (am hang --allow-restart >/dev/null 2>&1 &) ; sleep 110; date; getprop | grep sys.system_server; ls -la /data/anr /data/tombstones; dumpsys dropbox | tail -20'
R 'logcat -d -b all' > $O/watchdog-logcat.txt
sleep 20
echo "== crash"
R 'logcat -c; pidof system_server zygote64; kill -9 $(pidof system_server); sleep 25; pidof system_server zygote64; getprop | grep -E "sys.system_server|sys.boot_completed|dev.bootcomplete"'
R 'logcat -d -b all' > $O/crash-logcat.txt
$C stop
