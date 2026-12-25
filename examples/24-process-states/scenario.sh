#!/system/bin/sh
# scenario.sh - runs on the device as root: take the process of org.example.states through its
# states, while adjwatch.sh records them. Prints both, in the order of the time, then the callbacks.
dir=${0%/*}
p=org.example.states
# say TEXT: note what we do, with the same clock as adjwatch.sh
say() { echo "$(date +%H:%M:%S.%3N)  -- $*" >>"$dir/steps"; }

rm -f "$dir/steps"
input keyevent WAKEUP
wm dismiss-keyguard
am force-stop $p
sh "$dir/adjwatch.sh" $p 47 >"$dir/states" &
watch=$!
logcat -v raw -T 1 -s States:I >"$dir/callbacks" &
logcat=$!
{
    sleep 0.5
    say "start the activity"
    am start -W -n "$p/.Life\$Screen"
    sleep 2
    say "button HOME"
    input keyevent HOME
    sleep 7
    say "start a service"
    am start-service -n "$p/.Life\$Work"
    sleep 2
    say "make it a foreground service"
    am start-foreground-service -n "$p/.Life\$Work" --ez foreground true
    sleep 3
    say "stop the service"
    am stop-service -n "$p/.Life\$Work"
    sleep 2
    say "open another application, then wait"
    am start -W -n com.android.settings/.Settings
    input keyevent HOME
    sleep 17
    say "send a broadcast"
    am broadcast -n "$p/.Life\$Beacon"
} >/dev/null 2>&1 &
wait $watch
kill $logcat
sort "$dir/steps" "$dir/states"
echo "callbacks:"
grep " ms$" "$dir/callbacks"
rm "$dir/steps" "$dir/states" "$dir/callbacks"
