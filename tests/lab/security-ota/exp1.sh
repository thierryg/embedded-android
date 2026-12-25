#!/bin/bash
# exp1.sh - refusals, incremental update by streaming, reboot, merge (second device)
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
: "${REPO:?}" "${AA_WORK:?}"
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
G=$AA_WORK/g44; O=$G/exp1; mkdir -p $O
D=$REPO/examples
C=$D/cuttlefish/cvd.sh; OTA=$D/44-ota/ota.sh
say() { echo; echo "##### $(date +%T) $*"; }
wait_boot() { local i; for i in $(seq 150); do [ "$($C adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && return; sleep 1; done; echo "NO BOOT"; }
snap() { $C sh 'dmctl list devices | grep -vE "com.android|loop|zram" | sort; echo; ls -l /metadata/ota /metadata/ota/snapshots; ps -A -o PID,NAME,RSS,ARGS | grep -E "snapuserd|update_engine" | grep -v grep; ls /dev/block | grep -E ublk; df -h /data /metadata | cat; getprop | grep -E "ota|snapuserd|virtual_ab"' 2>&1; }
trap '$C stop' EXIT
say start; $C start --noresume || exit 1
say state0; $OTA state; snap > $O/snap0.txt; $C sh 'lpdump --slot 1' > $O/lp0.txt
for k in wrongsource wrongkey old; do say "apply $k"; time $OTA apply $G/ota-$k.zip 2>&1 | grep -v "^SELinux\|file_contexts" | tail -12; done
$C sh 'logcat -d -s update_engine' > $O/log-refused.txt; $C sh 'logcat -c'
say "state after refusals"; $OTA state
say "stream incremental"; time $OTA stream $G/ota-incremental.zip 2>&1 | grep -v "^SELinux\|file_contexts" > $O/stream.txt; tail -25 $O/stream.txt
$C sh 'logcat -d' > $O/log-apply.txt
say "state after apply"; $OTA state; snap > $O/snap1.txt; $C sh 'lpdump --slot 1' > $O/lp1.txt; $C sh 'snapshotctl dump' > $O/dump1.txt 2>&1
say reboot; $C adb reboot; sleep 8; wait_boot; 
say booted; $OTA state; snap > $O/snap2.txt;  $C sh 'snapshotctl dump' > $O/dump2.txt 2>&1
$C sh 'cat /system_dlkm/etc/opal-release; grep -E "incremental|date.utc" /system_dlkm/etc/build.prop; mount | grep dlkm'
for i in $(seq 40); do s=$($C sh 'bootctl get-snapshot-merge-status; update_engine_client --status 2>&1 | grep -E "CURRENT_OP|PROGRESS" | tr "\n" " "; cat /metadata/ota/state 2>/dev/null | strings | head -1' | tr '\n' ' '); echo "$(date +%T) $s"; sleep 3; [[ $s == none* ]] && [ $i -gt 6 ] && break; done
say "state after merge"; $OTA state; snap > $O/snap3.txt; $C sh 'logcat -d' > $O/log-boot.txt; $C sh 'dmesg' > $O/dmesg.txt
say "same incremental again"; $OTA check $G/ota-incremental.zip; $OTA apply $G/ota-incremental.zip 2>&1 | grep -v "^SELinux\|file_contexts" | tail -6
$C sh 'logcat -d -s update_engine | tail -40' > $O/log-again.txt
say end
