#!/bin/bash
# test.sh - run each command of the tool, and watch the life of the process of an application.
cd "$(dirname "$0")" && . ../lib.sh
need_device
push apptool
push bin/apptool.apk
app=com.android.deskclock
tool="$T/apptool"

out=$(sh_user "$tool runtime")
echo "$out"
expect "it runs as the user shell, without application" "uid 2000, pid [0-9]+" "$out"
expect "its class loader reads CLASSPATH" "PathClassLoader" "$out"

out=$(sh_user "$tool procs")
tail -3 <<<"$out"
expect "ActivityManager answers through Binder" "^ *[0-9]+ +1000 +100 system" "$out"
count=$(sh_user "pm list packages" | wc -l)
expect "a Context without an application" "^android: $count packages" "$(sh_user "$tool packages")"

sh_user "am force-stop $app"
sh_user "$tool watch 12" >bin/watch.txt &
sleep 2
expect "the process has the name that we chose" "apptool" "$(sh_user "ps -A -o NAME" | grep -x apptool)"
sh_user "am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER $app" >/dev/null
sleep 1
sh_user "input keyevent HOME; sleep 1; am force-stop $app"
wait
grep "$app" bin/watch.txt
expect "the observer saw the start" "$app +started" "$(cat bin/watch.txt)"
expect "the observer saw the foreground" "$app +has the foreground" "$(cat bin/watch.txt)"
expect "the observer saw the end" "$app +died" "$(cat bin/watch.txt)"
sh_user "rm -f $T/apptool $T/apptool.apk"
finish
