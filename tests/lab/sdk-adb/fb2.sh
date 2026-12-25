#!/bin/bash
# fastboot tests on the second device
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w; C="bash $S/tmpI/cvd-I.sh"
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
D=$S/w/cvd
trap '$C stop' EXIT
trap 'exit 1' TERM INT
echo "start $(date +%T)"; $C start || exit 1; echo "up $(date +%T)"
q() { timeout ${T:-20} docker exec -i -u $(id -u) -e HOME=$D -w $D android-cvd2 "$@" </dev/null; }
c() { echo "\$ $*"; q "$@"; echo "[status $?] $(date +%T)"; }
A="bin/adb -s 127.0.0.1:6521"
F="bin/fastboot -s tcp:127.0.0.1:6521"
docker exec android-cvd2 ip -6 -br addr | head -3
wfb() { for i in $(seq 40); do q $F getvar product 2>&1 | grep -q '^product: .' && { echo "fastboot answers after $i tries, $(date +%T)"; return 0; }; sleep 1; done; echo "NO FASTBOOT"; return 1; }
wadb() { for i in $(seq 90); do q bin/adb connect 127.0.0.1:6521 >/dev/null 2>&1; [ "$(q $A shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { echo "booted $(date +%T)"; return 0; }; sleep 1; done; echo "NO BOOT"; return 1; }
head -c 1048576 /dev/urandom > $D/opal-test.img
echo "== fastbootd"; c $A reboot fastboot
if wfb; then
c $F getvar all
for v in is-userspace current-slot has-slot:system partition-size:system_a is-logical:system_a is-logical:boot_a partition-type:userdata max-download-size super-partition-name unlocked snapshot-update-status max-fetch-size nosuch battery-voltage cpu-abi version-os version slot-count product; do c $F getvar $v; done
c $F devices; c bin/fastboot devices
c $F create-logical-partition opal_a 4194304; c $F getvar partition-size:opal_a; c $F resize-logical-partition opal_a 8388608; c $F getvar partition-size:opal_a
c $F flash opal_a opal-test.img; c $F -S 256K flash opal_a opal-test.img; c $F delete-logical-partition opal_a
T=60 c $F fetch vendor_boot_a vb-I.img; ls -la $D/vb-I.img; cmp $D/vb-I.img $D/vendor_boot.img; rm -f $D/vb-I.img
c $F fetch boot_a b-I.img; rm -f $D/b-I.img
c $F gsi status; c $F oem nosuch; c $F flashing get_unlock_ability; c $F flashing lock; c $F oem device-info; c $F oem postwipedata userdata
c $F set_active b; c $F getvar current-slot; for v in slot-unbootable:b slot-successful:a slot-successful:b slot-retry-count:a; do c $F getvar $v; done;  c $F --set-active=a; c $F set_active a; c $F getvar current-slot
c $F snapshot-update cancel; c $F flash nosuch init_boot.img; T=60 c $F --slot=b flash init_boot init_boot.img; T=60 c $F --slot all flash init_boot init_boot.img
c $F boot boot.img; c $F flash vendor_boot:default ramdisk.img
c $F getvar dmesg 2>&1 | head -5
c $F -v getvar version
echo "== bootloader"; c $F reboot bootloader
sleep 3; if wfb; then c $F getvar all; for v in is-userspace version product unlocked slot-count has-slot:boot max-download-size nosuch; do c $F getvar $v; done; c $F oem format; c $F oem help; c $F flashing unlock; c $F flashing get_unlock_ability;  c $F flash nosuch init_boot.img; T=60 c $F flash init_boot_b init_boot.img;  c $F set_active b; c $F getvar current-slot; c $F set_active a; T=60 c $F boot boot.img; sleep 5; else docker exec -u $(id -u) android-cvd2 sh -c 'tail -30 /var/tmp/cvd/1000/*/home/cuttlefish/instances/cvd-2/logs/kernel.log'; fi
fi
T=30; q $F reboot; wadb; c $A shell getprop ro.boot.bootreason; c $A shell getprop sys.boot.reason; c $A shell getprop ro.boot.slot_suffix
echo "== recovery"; c $A reboot recovery; sleep 25; q bin/adb connect 127.0.0.1:6521;  c bin/adb devices; c $A shell id; c $A get-state; c $A reboot sideload; sleep 25; q bin/adb connect 127.0.0.1:6521; c bin/adb devices; c $A shell id;  echo x > $D/x-I.zip; c $A sideload x-I.zip; rm -f $D/x-I.zip; c $A reboot; wadb
echo "== dsu etc"; c $A shell 'svc power reboot recovery-nosuch'; sleep 3; wadb; c $A shell getprop sys.boot.reason
echo "== remount quick"; c $A root; sleep 2; q bin/adb connect 127.0.0.1:6521; T=60 c $A remount -R; sleep 3; wadb; c $A root; sleep 2; q bin/adb connect 127.0.0.1:6521; c $A remount; c $A shell 'grep overlay /proc/mounts'; c $A shell 'echo hello > /system/etc/opal.txt; ls -lZ /system/etc/opal.txt; df -h | grep -E "scratch|overlay"; lpdump 2>/dev/null | grep -A4 scratch'; c $A enable-verity
rm -f $D/opal-test.img
echo "end $(date +%T)"
