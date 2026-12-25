#!/bin/bash
# cvd2a.sh - load opal.ko in the second device, and test it.
# Used by: ch. 46.
# test opal.ko in the second Android device
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
H=$AA_WORK/h; P=$REPO; C=$P/examples/cuttlefish/cvd.sh
$C start; mkdir -p $AA_WORK/cvd/push; cp $H/m2/opal.ko $AA_WORK/cvd/push/
$AA_WORK/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/clang --target=x86_64-linux-android35 -O2 -o $AA_WORK/cvd/push/opalctl $P/examples/46-char-driver/opalctl.c
for f in opal.ko opalctl; do $C adb push push/$f /data/local/tmp/$f; done
$C adb shell chmod 755 /data/local/tmp/opalctl
$C sh 'cd /data/local/tmp; insmod opal.ko; echo insmod=$?; ls -lZ /dev/opal; ./opalctl read 3; ./opalctl test; cat /sys/devices/platform/opal.0/overruns; ls /sys/devices/platform/opal.0; dmesg | tail -5; lsmod | grep opal; cat /proc/sys/kernel/tainted'
$C adb shell /data/local/tmp/opalctl info
$C sh 'cd /data/local/tmp; for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do rmmod opal; insmod opal.ko; ./opalctl read 5 >/dev/null; done; rmmod opal; dmesg | grep -iE "BUG|WARN|Oops" | tail; dmesg | grep avc | tail -5'
$C stop
