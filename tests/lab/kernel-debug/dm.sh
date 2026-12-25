#!/bin/bash
# dm.sh - load and unload opal.ko on the shared device, and read the kernel log.
# Used by: ch. 46.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/46-char-driver; . ../lib.sh
push bin/opal.ko
sh_root "cat /proc/modules | wc -l; insmod $T/opal.ko; sleep 0.3; cd /sys/devices/platform/opal.0; pwd; cat uevent modalias; ls -l driver subsystem | cut -d' ' -f1,8-; cat misc/opal/uevent; ls -l /dev/opal; cat period_us; ls /sys/bus/platform/drivers/opal; rmmod opal; rm $T/opal.ko"
