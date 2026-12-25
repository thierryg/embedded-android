#!/bin/bash
# third pass on the second device: fastboot of the bootloader, sideload, remount -R
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w; C="bash $S/tmpI/cvd-I.sh"
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
D=$S/w/cvd
trap '$C stop' EXIT
trap 'exit 1' TERM INT
echo "start $(date +%T)"; $C start || exit 1; echo "up $(date +%T)"
q() { timeout ${T:-15} docker exec -i -u $(id -u) -e HOME=$D -w $D android-cvd2 "$@" </dev/null; }
c() { echo "\$ $*"; q "$@"; echo "[status $?] $(date +%T)"; }
A="bin/adb -s 127.0.0.1:6521"
F="bin/fastboot -s tcp:127.0.0.1:6521"
con() { q bin/adb disconnect 127.0.0.1:6521 >/dev/null 2>&1; q bin/adb connect 127.0.0.1:6521 >/dev/null 2>&1; }
wstate() { for i in $(seq 60); do con; [ "$(q $A get-state 2>/dev/null)" = $1 ] && { echo "state $1 $(date +%T)"; return; }; sleep 1; done; echo "NO STATE $1"; }
wadb() { for i in $(seq 90); do [ "$(q $A shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { echo "booted $(date +%T)"; return 0; }; con; sleep 1; done; echo "NO BOOT"; return 1; }
echo "== bootloader"; c $A reboot bootloader; sleep 12
for i in 1 2 3 4 5 6; do T=6 q $F getvar version 2>&1 | grep '^version' && break; sleep 2; done; date +%T
c $F getvar all
for v in is-userspace version product unlocked slot-count current-slot has-slot:boot max-download-size partition-type:boot_a partition-size:boot_a version-bootloader serialno secure nosuch; do T=6 c $F getvar $v; done
T=8; c $F oem format; c $F oem help; c $F flashing unlock; c $F flashing get_unlock_ability; c $F flash nosuch init_boot.img
T=30; c $F flash init_boot_b init_boot.img; c $F fetch vendor_boot_a v-I.img; T=8; c $F set_active b; c $F getvar current-slot; c $F set_active a
c $F reboot fastboot; sleep 10; for i in 1 2 3 4 5 6; do T=6 q $F getvar is-userspace 2>&1 | grep '^is-user' && break; sleep 2; done; date +%T
T=15; c $F reboot; sleep 5; wadb; c $A shell getprop sys.boot.reason
echo "== sideload"; c $A reboot sideload; sleep 8; wstate sideload; c bin/adb devices; c $A shell id; echo x > $D/x-I.zip; T=40 c $A sideload x-I.zip; rm -f $D/x-I.zip; sleep 3; con; c bin/adb devices; c $A get-state; c $A reboot; sleep 5; wadb
echo "== remount -R"; c $A root; sleep 2; con; T=60 c $A remount -R; sleep 5; wadb; c $A root; sleep 2; con; T=60 c $A remount; c $A shell 'df -h /system | tail -1'
echo "== framework"; date +%s.%N; c $A shell stop; c $A shell start; sleep 1; wadb; date +%T
c $A shell 'setprop persist.sys.locale fr-FR; getprop persist.sys.locale'
echo "end $(date +%T)"
