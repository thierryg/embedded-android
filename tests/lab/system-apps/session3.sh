#!/bin/bash
# session3.sh - second device: enlarge the log during the boot (chapter 14), and "cvd.sh log" with two devices
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
C=$REPO/examples/cuttlefish/cvd.sh
trap '$C stop' EXIT
$C start || exit 1
a() { timeout 60 $C adb "$@" 2>&1 | tr -d '\r'; }
a shell logcat -g | head -4
a shell su root reboot; sleep 3
# wait-for-device, for a device on the network: connect again until adbd answers
until [ -n "$(timeout 3 $C adb shell echo here 2>/dev/null)" ]; do $C adb connect 127.0.0.1:6521 >/dev/null 2>&1; sleep 0.3; done
echo "adbd answers at $(a shell cut -d' ' -f1 /proc/uptime) s, sys.boot_completed=$(a shell getprop sys.boot_completed)"
a logcat -G 16M; a shell logcat -g | head -4
until [ "$(a shell getprop sys.boot_completed)" = 1 ]; do sleep 1; done; sleep 5
echo "after the boot: oldest line of main and system"; a shell "logcat -d -b main,system -v uptime | head -3"; a shell "logcat -d -b main,system | wc -l"
echo "log of device 1: $(CVD_NUM=1 $C log | head -c 60 | tr '\n' ' ')"; echo "log of device 2: $($C log | head -c 60 | tr '\n' ' ')"
echo "== end"
