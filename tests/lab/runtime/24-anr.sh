#!/system/bin/sh
# 24-anr.sh - device, root: block the main thread of org.example.states and collect the log of the ANR
p=org.example.states; am force-stop $p; logcat -c 2>/dev/null; ls /data/anr > /data/local/tmp/anr.before
am start -W -n "$p/.Life\$Screen" --ei block 40000 | grep Total; sleep 1
date +%H:%M:%S.%3N; input tap 300 600; sleep 30
logcat -d -b events | grep -E "am_anr|am_kill|am_proc_died" | cut -c7-260
logcat -d | grep -E "ActivityManager.*(ANR|Reason|PID|dump|Load)|InputDispatcher.*(ANR|not respond|Waited)|WindowManager.*ANR|StackTracesDumpHelper" | cut -c7-230 | head -20
ls /data/anr
dumpsys activity processes | grep -A3 "notResponding=true" | head
dumpsys activity exit-info $p | head -30
am force-stop $p; for f in $(ls /data/anr); do grep -q "^$f$" /data/local/tmp/anr.before || { grep -m1 -A12 "^Subject\|^----- pid" /data/anr/$f | head -14; grep -A12 '"main" prio' /data/anr/$f | head -14; rm /data/anr/$f; }; done; rm /data/local/tmp/anr.before
dumpsys activity exit-info $p | head -24
