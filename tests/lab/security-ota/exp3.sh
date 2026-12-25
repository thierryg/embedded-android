#!/bin/bash
# exp3.sh - the complete package of the build (1.19 GB), streamed, installed, merged
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
: "${REPO:?}" "${AA_WORK:?}"
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
G=$AA_WORK/g44; O=$G/exp3; mkdir -p $O
D=$REPO/examples
C=$D/cuttlefish/cvd.sh; OTA=$D/44-ota/ota.sh; Z=$G/real/ota.zip
say() { echo; echo "##### $(date +%T) $*"; }
quiet() { grep -v "^SELinux\|file_contexts\|^$"; }
wait_boot() { local i; for i in $(seq ${1:-150}); do [ "$($C adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && return; sleep 1; done; echo "NO BOOT"; }
snap() { $C sh 'dmctl list devices | grep -vE "com.android|loop|zram" | sort; echo; ls -l /metadata/ota /metadata/ota/snapshots; ps -A -o PID,NAME,RSS,ARGS | grep -E "snapuserd|update_engine" | grep -v grep; ls /dev/block | grep -E ublk; df -h /data /metadata | cat; getprop | grep -E "ota|snapuserd|virtual_ab"' 2>&1; }
trap '$C stop; $C start --noresume; $C stop' EXIT
[ $(($(stat -f -c '%a*%S/1000000' /tmp))) -gt 10500 ] || { echo "not enough disk"; exit 1; }
say start; $C start --noresume || exit 1
$C sh 'logcat -G 16M; logcat -c'
$OTA show $Z; say check; time $OTA check $Z 2>&1 | quiet
say stream; ( while sleep 2; do $C sh 'echo "$(cut -d" " -f1 /proc/uptime) $(ps -A -o NAME,RSS,%CPU | grep -E "^update_engine|^snapuserd|dex2oat" | tr -s " " | tr "\n" " ") free=$(grep MemAvail /proc/meminfo | tr -dc 0-9)"'; done > $O/load.txt 2>&1 ) & W=$!
# First try: kill update_engine when 40 % of the package is installed
( for i in $(seq 600); do p=$($C sh 'logcat -d -s update_engine | grep -c "overall progress [4-9][0-9]%"' | tail -1 | tr -dc 0-9); [ "${p:-0}" -gt 0 ] && break; sleep 1; done
  $C sh 'logcat -d -s update_engine | grep "overall progress" | tail -1; cat /data/misc/update_engine/prefs/update-state-next-operation; echo; kill -9 $(pidof update_engine)' ) > $O/killed.txt 2>&1 &
K=$!
time $OTA stream $Z 2>&1 | quiet > $O/stream0.txt; wait $K; cat $O/killed.txt; grep -v DOWNLOADING $O/stream0.txt
say "same package again: resume"; sleep 2
time $OTA stream $Z 2>&1 | quiet > $O/stream.txt; kill $W; grep -v DOWNLOADING $O/stream.txt; grep -c DOWNLOADING $O/stream.txt
$C sh 'logcat -d' > $O/log-apply.txt
say "state after apply"; $OTA state; snap > $O/snap1.txt; $C sh 'lpdump --slot 1' > $O/lp1.txt; $C sh 'snapshotctl dump' > $O/dump1.txt 2>&1; df -h /tmp | tail -1
say reboot; $C adb reboot; sleep 6
for i in $(seq 120); do $C adb shell true >/dev/null 2>&1 && break; sleep 0.5; done
$C sh 'logcat -G 16M; for i in $(seq 400); do s=$(bootctl get-snapshot-merge-status); echo "$(cut -d" " -f1 /proc/uptime) boot=$(getprop sys.boot_completed) ok=$(bootctl is-slot-marked-successful 1 >/dev/null; echo $?) merge=$s pct=$(update_engine_client --help >/dev/null 2>&1; snapshotctl dump 2>/dev/null | grep -iE "Merge|percent" | tr "\n" " ") snapuserd=$(ps -A -o NAME,RSS,%CPU | grep "^snapuserd" | tr -s " " | tr "\n" " ")"; [ "$s" = none ] && [ $i -gt 30 ] && break; sleep 0.4; done' > $O/early.txt 2>&1 &
W=$!; wait_boot; say booted; $OTA state; snap > $O/snap2.txt; $C sh 'dumpsys package dexopt | head -30' > $O/dexopt.txt; wait $W
say "after merge"; $OTA state; snap > $O/snap3.txt; $C sh 'logcat -d' > $O/log-boot.txt; $C sh 'dmesg' > $O/dmesg.txt
uniq -f1 $O/early.txt | cut -c1-230 | head -70
say "complete incremental: 129002 bytes for 14 partitions"
$C sh 'logcat -c'
time $OTA stream $AA_WORK/ota/complete-incremental.zip 2>&1 | quiet > $O/stream2.txt; grep -v DOWNLOADING $O/stream2.txt | grep -v VERIFYING
$C sh 'logcat -d' > $O/log-inc.txt; $OTA state; snap > $O/snap4.txt; $C sh 'snapshotctl dump' > $O/dump4.txt 2>&1; $C sh 'lpdump --slot 0' > $O/lp4.txt
say end
