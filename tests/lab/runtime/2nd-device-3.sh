#!/bin/bash
# 2nd-device-3.sh - computer: second device, memhog against lmkd (chapter 25), second Watchdog kill (chapter 23)
# watchdog_timeout_millis below is NOT the name of the setting (it is system_server_watchdog_timeout_ms): no effect, the delay stayed 180 s
# session 3 on the second device: what lmkd does when a native program eats the memory
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"; P=$REPO S=$LAB
export AA_WORK=$S/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
C=$P/examples/cuttlefish/cvd.sh; O=$S/w/build/d2
$C start > $O/start3.txt 2>&1
R() { $C adb shell su root sh -c "'$1'" </dev/null 2>&1 | tr -d '\r'; }
sleep 30
R 'input keyevent 82; wm dismiss-keyguard'
$C adb push $S/w/cvd/push/memhog /data/local/tmp/ 2>&1 | tail -1
R 'ls -la /data/local/tmp/memhog' | grep -q memhog || { echo "push failed"; $C stop; exit 1; }
R 'chmod 755 /data/local/tmp/memhog; for a in com.android.settings/.Settings com.android.dialer/.main.impl.MainActivity com.android.contacts/.activities.PeopleActivity com.android.calendar/.AllInOneActivity com.android.messaging/.ui.conversationlist.ConversationListActivity com.android.gallery3d/.app.GalleryActivity com.android.deskclock/.DeskClock; do am start -n $a >/dev/null 2>&1; sleep 4; done; input keyevent HOME; sleep 15'
echo "== before"
R 'dumpsys activity lru | cut -c1-110; free -m; grep -E "MemAvail|SwapFree" /proc/meminfo; cat /proc/pressure/memory; logcat -b all -c'
echo "== eat"
R 'timeout 90 /data/local/tmp/memhog eat 4400 900 > /data/local/tmp/eat.txt; echo exit $?; awk "NR % 8 == 1" /data/local/tmp/eat.txt; tail -2 /data/local/tmp/eat.txt; date; sleep 2'
echo "== after"
R 'free -m; grep -E "MemAvail|SwapFree" /proc/meminfo; cat /proc/pressure/memory; dumpsys activity lru | cut -c1-110'
R 'logcat -d -b all' > $O/lmk-logcat.txt
grep -E "lowmemorykiller|killinfo|am_kill|am_proc_died|am_low_mem|am_mem_factor|Killed process|oom-kill" $O/lmk-logcat.txt | cut -c1-260 | head -120
R 'dmesg | grep -iE "oom-kill|Killed process|invoked" | tail -5'
R 'dumpsys activity exit-info | grep -E "reason=3 " | head -5; rm /data/local/tmp/memhog /data/local/tmp/eat.txt'
echo "== watchdog setting"
R 'settings put global watchdog_timeout_millis 15000; sleep 8; settings get global watchdog_timeout_millis; logcat -d -b all | grep "Watchdog timeout updated" | tail -1; date'
( R 'am hang --allow-restart' > $O/hang3.txt & )
( timeout 200 $C adb logcat -b all -v threadtime 2>/dev/null | grep -aE "atchdog|WATCHDOG|boot_progress_system_run|zygote" > $O/wd3-live.txt & )
for i in $(seq 1 45); do sleep 4; n=$(R 'getprop sys.system_server.start_count'); [ "$n" = 2 ] && break; done
R 'date; getprop sys.system_server.start_count; sleep 20; settings delete global watchdog_timeout_millis'
$C stop
