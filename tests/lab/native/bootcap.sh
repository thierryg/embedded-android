#!/bin/bash
# bootcap.sh - boots the second virtual device, then restarts it twice, and keeps the logs of each boot.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
C=$REPO/examples/cuttlefish/cvd.sh
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
D=$AA_WORK/data/boot2
grab() {   # grab N: logs of the boot number N
    $C adb logcat -d -b all -v uid -v monotonic > $D/logcat$1.txt 2>/dev/null
    $C sh dmesg > $D/dmesg$1.txt 2>/dev/null
    $C adb shell getprop > $D/getprop$1.txt 2>/dev/null
    $C sh 'bootstat -p' > $D/bootstat$1.txt 2>/dev/null
}
wait_boot() { until [ "$($C adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do sleep 1; done; }
$C start; sleep 12; grab 1
$C sh 'setprop persist.logd.size 16M; touch /data/bootchart/enabled'
$C adb reboot; sleep 6; $C host true; docker exec android-cvd2 true
for i in 1 2 3 4 5 6 7 8 9 10; do $C adb connect 127.0.0.1:6521 >/dev/null 2>&1; [ -n "$($C adb shell getprop ro.build.id 2>/dev/null)" ] && break; sleep 2; done
wait_boot; sleep 15; grab 2
$C sh 'tar -czf - -C /data/bootchart .' > $D/bootchart.tgz 2>/dev/null
$C sh 'rm /data/bootchart/enabled'
$C sh 'ls -la /data/bootchart; cat /proc/bootconfig | head -5' | head
$C stop
