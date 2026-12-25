#!/system/bin/sh
# 21-calendar-start.sh - device, root: cold starts of Calendar with verify and speed, interleaved
P=com.android.calendar
A="-a android.intent.action.MAIN -c android.intent.category.LAUNCHER"
for r in 1 2 3 4; do for m in verify speed; do
 pm compile -m $m -f $P >/dev/null; sleep 1
 for i in 1 2 3 4; do am force-stop $P; sleep 1; echo $m $(am start -W $A $P 2>&1 | grep TotalTime); done
done; done
am force-stop $P; pm compile --reset $P; input keyevent HOME
