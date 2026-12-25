#!/bin/bash
# session4.sh - does "logcat -G" just after the restart keep the first lines of the boot? (chapter 14, second device)
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
C=$REPO/examples/cuttlefish/cvd.sh
trap '$C stop' EXIT
$C start || exit 1
a() { timeout 60 $C adb "$@" 2>&1 | tr -d '\r'; }
ready() { until [ "$(a shell getprop sys.boot_completed)" = 1 ]; do sleep 1; done; sleep 5; }
report() { echo "$1: first line of each buffer, number of lines"; for b in main system events; do
    echo "  $b: $(a shell "logcat -d -b $b -v monotonic | grep -v '^-' | head -1" | cut -c1-90)  [$(a shell "logcat -d -b $b | wc -l")]"; done; }
ready; report "size by default, first start"
# exactly the commands of the chapter
a reboot; timeout 60 $C adb wait-for-disconnect; echo "wait-for-disconnect: $?"
timeout 90 $C adb wait-for-device; echo "wait-for-device: $?"; a logcat -G 16M
echo "uptime when the size changed: $(a shell "cut -d' ' -f1 /proc/uptime")"; a shell "logcat -g -b main"
ready; report "16 MB, after the restart"
echo "== end"
