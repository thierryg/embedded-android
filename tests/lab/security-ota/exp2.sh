#!/bin/bash
# exp2.sh - incremental by streaming, reboot, merge; interrupted full update; cancel; bad slot
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
: "${REPO:?}" "${AA_WORK:?}"
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
G=$AA_WORK/g44; O=$G/exp2; mkdir -p $O
D=$REPO/examples
C=$D/cuttlefish/cvd.sh; OTA=$D/44-ota/ota.sh
say() { echo; echo "##### $(date +%T) $*"; }
quiet() { grep -v "^SELinux\|file_contexts\|^$"; }
wait_boot() { local i; for i in $(seq ${1:-150}); do [ "$($C adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && return; sleep 1; done; echo "NO BOOT"; }
snap() { $C sh 'dmctl list devices | grep -vE "com.android|loop|zram" | sort; echo; ls -l /metadata/ota /metadata/ota/snapshots; ps -A -o PID,NAME,RSS,ARGS | grep -E "snapuserd|update_engine" | grep -v grep; ls /dev/block | grep -E ublk; df -h /data /metadata | cat; getprop | grep -E "ota|snapuserd|virtual_ab"' 2>&1; }
trap '$C stop; $C start --noresume; $C stop' EXIT
say start; $C start --noresume || exit 1
$C sh 'lpdump --slot 1' > $O/lp0.txt; snap > $O/snap0.txt
$C sh 'logcat -c'
say "stream incremental"; time $OTA stream $G/ota-incremental.zip 2>&1 | quiet > $O/stream.txt; cat $O/stream.txt
$C sh 'logcat -d' > $O/log-apply.txt
say "state after apply"; $OTA state; snap > $O/snap1.txt; $C sh 'lpdump --slot 1' > $O/lp1.txt; $C sh 'snapshotctl dump' > $O/dump1.txt 2>&1
$C sh 'getprop ro.boot.slot_suffix; cat /metadata/ota/snapshots/system_dlkm_b | strings; ls -l /data/ota_package; bootctl get-snapshot-merge-status'
say "ota again while one waits for reboot"; $OTA apply $G/ota-incremental.zip 2>&1 | quiet | tail -4
say reboot; $C adb reboot; sleep 6
for i in $(seq 120); do $C adb shell true >/dev/null 2>&1 && break; sleep 0.5; done
$C sh 'for i in $(seq 60); do echo "$(cut -d" " -f1 /proc/uptime) boot=$(getprop sys.boot_completed) slot=$(getprop ro.boot.slot_suffix) ok=$(bootctl is-slot-marked-successful 1 >/dev/null; echo $?) merge=$(bootctl get-snapshot-merge-status) dm=$(dmctl table system_dlkm_b | tail -1 | cut -c1-60) snapuserd=$(pidof snapuserd)"; sleep 0.3; done' > $O/early.txt 2>&1
wait_boot; uniq -f1 $O/early.txt | head -40
say booted; $OTA state; snap > $O/snap2.txt;  $C sh 'snapshotctl dump' > $O/dump2.txt 2>&1
$C sh 'cat /system_dlkm/etc/opal-release; grep -E "incremental|date.utc" /system_dlkm/etc/build.prop; mount | grep dlkm; ls /metadata/ota'
$C sh 'logcat -d' > $O/log-boot.txt; $C sh 'dmesg' > $O/dmesg.txt
say "same incremental again"; $OTA check $G/ota-incremental.zip 2>&1 | quiet; $OTA apply $G/ota-incremental.zip 2>&1 | quiet | tail -4
say "full at 600 KB/s, update_engine killed"
$C sh 'logcat -c'
( $OTA stream $G/ota-full.zip 600 2>&1 | quiet > $O/kill1.txt ) & 
sleep 9; $C sh 'kill -9 $(pidof update_engine); sleep 1; pidof update_engine; ls /data/misc/update_engine/prefs; cat /data/misc/update_engine/prefs/update-state-next-operation'; wait; tail -4 $O/kill1.txt
say "same full again: resume"; $OTA stream $G/ota-full.zip 600 2>&1 | quiet > $O/kill2.txt; cat $O/kill2.txt
$C sh 'logcat -d -s update_engine' > $O/log-kill.txt
say "state"; $OTA state
say cancel; time $OTA cancel 2>&1 | quiet; $OTA state
$C sh 'logcat -d -s update_engine | tail -60' > $O/log-cancel.txt
say "now apply full and break the new slot"
$OTA apply $G/ota-full.zip 2>&1 | quiet | tail -3; $OTA state
$C sh 'dd if=/dev/zero of=/dev/block/by-name/vendor_boot_a bs=4096 count=64 2>&1; sync'
say reboot; $C adb reboot; sleep 8; wait_boot 240; $OTA state; $C sh 'getprop ro.boot.slot_suffix; getprop | grep -E "bootreason"'
$C log kernel 2>/dev/null | tail -c 400000 > $O/console.txt
say end
