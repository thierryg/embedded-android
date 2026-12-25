#!/system/bin/sh
# 24-launch-times.sh - device, root: seven cold starts with their event logs, for the figure of the launch
p=org.example.states; for i in 1 2 3 4 5 6 7; do am force-stop $p; sleep 1.5; logcat -b events,main,system -T 1 > /data/local/tmp/l$i.txt & am start -W -n "$p/.Life\$Screen" | grep Total; sleep 1.5; kill $!; input keyevent HOME; sleep 1; done
dumpsys activity start-info $p | grep -E "timestamps|startType" | head -14
cat /proc/loadavg; am force-stop $p
