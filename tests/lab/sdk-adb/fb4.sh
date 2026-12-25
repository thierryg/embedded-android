#!/bin/bash
# fourth pass on the second device: writing in the fastboot of the bootloader (no unlock, which wipes)
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w; C="bash $S/tmpI/cvd-I.sh"
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
D=$S/w/cvd
trap '$C stop' EXIT
trap 'exit 1' TERM INT
echo "start $(date +%T)"; $C start || exit 1; echo "up $(date +%T)"
q() { timeout ${T:-15} docker exec -i -u $(id -u) -e HOME=$D -w $D android-cvd2 "$@" </dev/null 2>&1; }
c() { echo "\$ $*"; q "$@" | head -14; echo "[status ${PIPESTATUS[0]}] $(date +%T)"; }
A="bin/adb -s 127.0.0.1:6521"; F="bin/fastboot -s tcp:127.0.0.1:6521"
c $A reboot bootloader; sleep 6
for i in 1 2 3 4 5 6 7 8; do T=4 q $F getvar version | grep '^version' && break; sleep 2; done; date +%T
c $F getvar has-slot:vendor_boot; c $F getvar slot-successful:a; c $F getvar slot-unbootable:a; c $F getvar slot-retry-count:a
c $F flash nosuch init_boot.img; T=40; c $F flash init_boot_b init_boot.img; c $F --slot other flash init_boot init_boot.img
c $F erase nosuch; c $F set_active b; c $F getvar current-slot; c $F set_active a; c $F getvar current-slot
c $F create-logical-partition opal_a 4194304; c $F fetch vendor_boot_a v4-I.img; c $F gsi status; c $F getvar partition-size:system_a
c $F reboot fastboot; sleep 6; for i in 1 2 3 4 5 6 7 8; do T=4 q $F getvar is-userspace | grep '^is-user' && break; sleep 2; done; date +%T
c $F reboot bootloader; sleep 6; for i in 1 2 3 4 5 6 7 8; do T=4 q $F getvar is-userspace | grep '^is-user' && break; sleep 2; done; date +%T
T=40; c $F boot boot.img; sleep 5; date +%T
for i in $(seq 60); do q bin/adb disconnect 127.0.0.1:6521 >/dev/null; q bin/adb connect 127.0.0.1:6521 >/dev/null; [ "$(q $A shell getprop sys.boot_completed)" = 1 ] && break; sleep 1; done
c $A shell getprop sys.boot.reason; date +%T
con() { q bin/adb disconnect 127.0.0.1:6521 >/dev/null; q bin/adb connect 127.0.0.1:6521 >/dev/null; }
up() { for i in $(seq 60); do con; [ "$(q $A shell getprop sys.boot_completed)" = 1 ] && break; sleep 1; done; date +%T; }
c $A root; sleep 2; con; T=60; c $A remount -R; sleep 8; up; c $A root; sleep 2; con; c $A remount
echo "end $(date +%T)"
