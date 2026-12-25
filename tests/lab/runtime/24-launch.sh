#!/system/bin/sh
# 24-launch.sh - device, root: cold, warm and hot starts of org.example.states, with the log of the last one
p=org.example.states; input keyevent WAKEUP; wm dismiss-keyguard; for i in 1 2 3 4 5; do am force-stop $p; sleep 1; am start -W -n "$p/.Life\$Screen" | grep -E "Launch|Total"; sleep 1; input keyevent HOME; sleep 1; done
am start -W -n "$p/.Life\$Screen" | grep -E "Launch|Total"; input keyevent HOME; sleep 1;  input keyevent BACK; 
am start -W -n "$p/.Life\$Screen" -f 0x10008000 | grep -E "Launch|Total"; sleep 1; am force-stop $p; sleep 1
logcat -b all -T 1 > /data/local/tmp/l.txt & am start -W -n "$p/.Life\$Screen" | grep -E "Launch|Total"; sleep 2; kill $!
grep -E "example.states|Zygote.*Forked|Displayed|ActivityTaskManager|WindowManager.*tarting|TransitionController|transition" /data/local/tmp/l.txt | cut -c7-240 | head -60; rm /data/local/tmp/l.txt
dumpsys activity activities | grep -B2 -A12 "org.example.states" | head -40; am start-info-detailed-monitoring 2>&1 | head -3; dumpsys activity start-info $p | head -30; am force-stop $p
