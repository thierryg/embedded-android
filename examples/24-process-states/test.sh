#!/bin/bash
# test.sh - the importance of a process follows its components, and a cached process is frozen.
cd "$(dirname "$0")" && . ../lib.sh
need_device
dir=$T/process-states
install_apk bin/states.apk
sh_user "mkdir -p $dir"
for f in adjwatch.sh scenario.sh; do
    push $f
    sh_user "mv $T/$f $dir/"
done
out=$(sh_root "sh $dir/scenario.sh")
echo "$out"
sh_root "rm -r $dir; am force-stop org.example.states"
sh_user "pm uninstall org.example.states; rm -f $T/states.apk" >/dev/null
# after STEP: the values of oom_score_adj between this step and the next one
after() { awk -v s="$1" '/ -- /{ on = index($0, s) > 0; next } on { printf "%s ", $2 }' <<<"$out"; }
expect "on the screen: 0" "(^| )0 " "$(after "start the activity")"
expect "after HOME: previous application, 700" " 700 " " $(after "button HOME")"
expect "foreground service: at most 250" "^([0-9]|[1-9][0-9]|1[0-9][0-9]|2[0-4][0-9]|250) " "$(after "make it")"
expect "then cached: 900 or more" "9[0-9][0-9]" "$(after "open another")"
expect "and frozen" "9[0-9][0-9] +/background +1" "$(sed -n '/open another/,/send a broadcast/p' <<<"$out")"
expect "the broadcast wakes it" "9[0-9][0-9] +/background +0" "$(sed -n '/send a broadcast/,$p' <<<"$out")"
expect "the provider starts first" "Provider.onCreate.*Application.onCreate.*Activity.onCreate" "$(sed '1,/^callbacks/d' <<<"$out" | tr '\n' ' ')"
finish
