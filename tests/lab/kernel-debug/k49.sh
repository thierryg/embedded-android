#!/bin/bash
# k49.sh - second device: provoke a kernel panic, then read pstore, the boot reason and DropBox.
# Used by: ch. 49, "When the kernel dies".
# k49.sh - second device: a kernel panic and what remains, then the watchdog of the system server
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
C=$REPO/examples/cuttlefish/cvd.sh
O=$AA_WORK/h/k49
trap '$C stop; $C start --resume=false; $C stop' EXIT      # leave clean disks
boot() { local t=0; sleep 8; while [ $t -lt $1 ]; do
    [ "$(timeout 8 $C adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { echo "$t"; return; }; sleep 3; t=$((t + 3)); done; echo no; }
$C start --resume=false; date
timeout 20 $C sh 'echo c > /proc/sysrq-trigger' ; echo "panic sent"
echo "boot after panic: $(boot 120)"; date
$C sh 'getprop ro.boot.bootreason; getprop sys.boot.reason; getprop ro.boot.bootreason.last; ls -la /sys/fs/pstore; getprop | grep -i bootreason; dumpsys dropbox | tail -20' > $O/after 2>&1
$C sh 'cat /sys/fs/pstore/console-ramoops-0' > $O/console 2>&1
$C sh 'cat /sys/fs/pstore/dmesg-ramoops-0' > $O/dmesg 2>&1
$C sh 'cat /sys/fs/pstore/pmsg-ramoops-0 | strings | tail -20' > $O/pmsg 2>&1
$C sh 'dumpsys dropbox --print SYSTEM_LAST_KMSG | head -60' > $O/dropbox_kmsg 2>&1
$C sh 'logcat -d -b events | grep -E "boot_progress|bootstat|boot_reason" | head' > $O/ev 2>&1
date; echo "end"
