#!/bin/bash
# fb1.sh - test adb remount, disable-verity and fastboot commands in fastbootd and bootloader modes
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w; P=$REPO; C=$P/examples/cuttlefish/cvd.sh
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
D=$S/w/cvd
trap '$C stop' EXIT
echo "start $(date +%T)"; $C start || exit 1; echo "up $(date +%T)"
c() { echo "\$ $*"; timeout ${T:-60} docker exec -i -u $(id -u) -e HOME=$D -w $D android-cvd2 "$@" </dev/null; echo "[status $?] $(date +%T)"; }
A="bin/adb -s 127.0.0.1:6521"
F="bin/fastboot -s tcp:127.0.0.1:6521"
c $A devices
c $A shell getprop ro.boot.veritymode; c $A shell getprop ro.boot.slot_suffix; c $A shell 'grep " / " /proc/mounts'
c $A remount
c $A root; sleep 2; c $A connect 127.0.0.1:6521; c $A shell id -u
c $A disable-verity
c $A remount
c $A reboot
T=5 c $A get-state
T=120 c $A wait-for-disconnect
T=120; c bin/adb connect 127.0.0.1:6521; c $A wait-for-device; 
until [ "$(docker exec -u $(id -u) -e HOME=$D -w $D android-cvd2 $A shell getprop sys.boot_completed </dev/null 2>/dev/null | tr -d '\r')" = 1 ]; do sleep 1; docker exec -u $(id -u) -e HOME=$D -w $D android-cvd2 bin/adb connect 127.0.0.1:6521 >/dev/null 2>&1 </dev/null; done; date +%T
T=60
c $A shell getprop ro.boot.veritymode; c $A root; sleep 2; c bin/adb connect 127.0.0.1:6521
c $A remount; c $A shell 'grep -E " (/|/system|/vendor|/product) " /proc/mounts; df -h /system /vendor'; c $A shell 'echo hello > /system/etc/opal.txt; ls -lZ /system/etc/opal.txt'
c $A enable-verity
c $A shell cmd overlay list | head -5
echo "== fastbootd"; c $A reboot fastboot
sleep 25
T=60; c $F getvar all
c $F getvar is-userspace; c $F getvar current-slot; c $F getvar has-slot:system; c $F getvar partition-size:system_a; c $F getvar is-logical:system_a; c $F getvar partition-type:userdata
c $F getvar max-download-size; c $F getvar super-partition-name; c $F getvar unlocked; c $F getvar snapshot-update-status; c $F getvar max-fetch-size;c $F getvar nosuch
c $F devices; c bin/fastboot devices
c $F create-logical-partition opal_a 4194304; c $F getvar partition-size:opal_a; c $F resize-logical-partition opal_a 8388608; c $F getvar partition-size:opal_a
head -c 1048576 /dev/urandom > $D/opal-test.img
c $F flash opal_a opal-test.img; c $F delete-logical-partition opal_a
c $F fetch vendor_boot_a vb.img; ls -la $D/vb.img; rm -f $D/vb.img
c $F fetch boot_a b.img; rm -f $D/b.img $D/opal-test.img
c $F gsi status; c $F oem nosuch; c $F flashing get_unlock_ability; c $F flashing lock; c $F oem device-info
c $F set_active b; c $F getvar current-slot; c $F getvar slot-unbootable:b; c $F getvar slot-successful:a; c $F getvar slot-retry-count:a; c $F set_active a
c $F snapshot-update cancel; c $F erase misc; c $F flash nosuch init_boot.img; c $F flash --slot=b init_boot init_boot.img; c $F --slot all flash init_boot init_boot.img
c $F boot boot.img; c $F -S 64K flash init_boot init_boot.img
c $F getvar battery-voltage; c $F getvar cpu-abi; c $F getvar version-os
echo "== bootloader"; c $F reboot bootloader
sleep 25
T=30; c $F getvar all; c $F getvar is-userspace; c $F getvar version; c $F oem format; c $F getvar product; c $F flashing unlock; c $F getvar unlocked
tail -30 $D/cuttlefish/instances/cvd-2/logs/kernel.log 2>/dev/null
c $F reboot; sleep 30; c bin/adb connect 127.0.0.1:6521; c $A shell getprop sys.boot_completed
echo "end $(date +%T)"
