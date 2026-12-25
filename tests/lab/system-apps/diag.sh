#!/bin/bash
# diag.sh - second device: which boot broadcasts reach the two applications after a real restart?
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
C=$REPO/examples/cuttlefish/cvd.sh
trap '$C stop' EXIT
$C start || exit 1
a() { timeout 60 $C adb shell "$@" 2>&1 | tr -d '\r'; }
for f in L_up L_am; do $C adb install -r push/$f.apk | tail -1; done
U=org.example.opal.updater M=org.example.opal.apps
a "for p in $U $M; do am start -W -n \$p/.MainActivity | grep Status; dumpsys package \$p | grep -oE 'stopped=[a-z]+|notLaunched=[a-z]+' | head -2; done; input keyevent HOME; sleep 2; svc power reboot"
sleep 8
until [ "$(timeout 5 $C adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do $C adb connect 127.0.0.1:6521 >/dev/null 2>&1; sleep 1; done
for i in 1 2 3 4 5 6 7 8 9 10; do
    echo "== $(a 'cut -d. -f1 /proc/uptime') s"
    a "for p in $U $M; do dumpsys package \$p | grep -oE 'stopped=[a-z]+' | head -1; pidof \$p; done; su root dumpsys jobscheduler | grep -E 'JOB .*opal'"
    a "logcat -d | grep -E 'Start proc.*opal|OpalUpdater|OpalApps' | cut -c1-200 | tail -6"
    sleep 12
done
a "su root dumpsys activity broadcasts history" > $S/L/diag-broadcasts.txt
a "logcat -d -b all" > $S/L/diag-logcat.txt
grep -nE "act=android.intent.action.(LOCKED_)?BOOT_COMPLETED" $S/L/diag-broadcasts.txt | head
grep -E "BOOT_COMPLETED" $S/L/diag-logcat.txt | grep -v "^.* D " | cut -c1-260 | head -20
