#!/bin/bash
# try.sh - computer: try-ramdisk.sh with a modified and with the original init_boot
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/09-images; export AA_WORK=$LAB/w
time timeout 70 ./try-ramdisk.sh $AA_WORK/../b/chk/new.img "tail -n 2 /system/etc/ramdisk/build.prop"; echo "exit $?"
timeout 70 ./try-ramdisk.sh $AA_WORK/cvd/init_boot.img "tail -n 1 /system/etc/ramdisk/build.prop; ls /"; pgrep -af qemu-system | cut -c1-80
