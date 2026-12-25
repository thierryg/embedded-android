#!/bin/bash
# fastboot through cvd.sh, on the second device
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/cuttlefish; export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
trap './cvd.sh stop' EXIT
./cvd.sh start || exit 1
try() { for i in $(seq 12); do timeout 5 ./cvd.sh fastboot "$@" 2>&1 | grep -m1 ':' && return; sleep 2; done; echo "no answer: $*"; }
./cvd.sh adb reboot bootloader; sleep 8; try getvar product; try getvar is-userspace; try getvar current-slot
timeout 10 ./cvd.sh fastboot reboot fastboot; sleep 8; try getvar is-userspace
timeout 10 ./cvd.sh fastboot reboot; sleep 5
for i in $(seq 90); do ./cvd.sh adb connect 127.0.0.1:6521 >/dev/null 2>&1; [ "$(timeout 5 ./cvd.sh adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 1; done
echo "android again: $(./cvd.sh adb shell getprop ro.build.id)"
