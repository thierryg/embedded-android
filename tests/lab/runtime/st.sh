#!/system/bin/sh
# st.sh - measure Calendar startup time and compiled code size with verify and speed compiler filters
P=com.android.calendar
A="-a android.intent.action.MAIN -c android.intent.category.LAUNCHER"
for m in verify speed; do
 pm compile -m $m -f $P >/dev/null
 echo "== $m $(ls -l /data/dalvik-cache/x86_64/ | grep Calendar.apk | awk '{s+=$5} END {print s}')"
 for i in 1 2 3 4 5 6 7 8; do am force-stop $P; sleep 1; am start -W $A $P 2>&1 | grep -E "LaunchState|TotalTime" | tr '\n' ' '; echo; done
done
am force-stop $P; pm compile --reset $P
input keyevent HOME
