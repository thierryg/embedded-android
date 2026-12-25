#!/bin/bash
# measure.sh - compare three ways to draw the same screen: views of Android, a WebView, Flutter.
#
# Usage: measure.sh [ROUNDS]      default 7 cold starts of each screen
#
#   displayed   from the intent to the first frame of the window (TotalTime of "am start -W")
#   complete    from the intent to reportFullyDrawn(): the content is on the screen
#   PSS         memory of the processes of the application, renderer of the WebView included
#
# Each figure of time is "best / median". Every round starts the three screens one after the other,
# so that a change of the load of the machine touches them equally, and the order turns at each
# round, so that no screen always comes first. The packages are installed, then removed.
cd "$(dirname "$0")" && . ../lib.sh
rounds=${1:-7}
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
screens="views:org.example.baseline:.ViewsActivity:baseline web:org.example.baseline:.WebActivity:baseline \
flutter:org.example.cross:.MainActivity:cross"

# to_ms TEXT: convert the "+1s234ms" of the log to milliseconds
to_ms() { sed -E 's/^\+(([0-9]+)s)?(([0-9]+)ms)?$/\2 \4/' <<<"$1" | awk '{ print NF == 2 ? $1 * 1000 + $2 : $1 }'; }
# stats FILE: best and median of one number per line
stats() { sort -n "$1" | awk '{ v[NR] = $1 } END { print v[1] " / " v[int((NR + 1) / 2)] }'; }
# pss PACKAGE: sum, in MB, of the processes PACKAGE and PACKAGE:anything
pss() {
    local sum=0 pid kb
    for pid in $(sh_user "ps -A -o PID,NAME" | awk -v p="$1" '$2 == p || index($2, p ":") == 1 { print $1 }'); do
        kb=$(sh_root "dumpsys meminfo $pid" | awk '/TOTAL PSS/ { print $3; exit }')
        sum=$((sum + ${kb:-0}))
    done
    echo $((sum / 1024))
}

need_device
for apk in baseline cross; do install_apk bin/$apk.apk >/dev/null; done
for _ in $(seq "$rounds"); do
    for screen in $screens; do
        IFS=: read -r name package activity apk <<<"$screen"
        start=$(sh_user "am force-stop $package; sleep 1; am start -W -n $package/$activity; sleep 3")
        ms=$(awk '/^TotalTime/ { print $2 }' <<<"$start")
        # only the lines of this activity: another application may start at the same time
        full=$(sh_user "logcat -d -b main -v raw -s ActivityTaskManager:I" | grep -F "Fully drawn $package/$activity" |
            tail -1 | grep -oE '\+[0-9sm]+$')
        [ "$name" = views ] && full="+${ms}ms"        # views are complete at the first frame
        # a round counts only if both times are known: something else may take the screen
        if [ -n "$ms" ] && [ -n "$full" ]; then
            echo "$ms" >> "$work/$name.displayed"
            to_ms "$full" >> "$work/$name.complete"
            pss "$package" >> "$work/$name.pss"
        fi
        sh_user "am force-stop $package"
    done
    read -r first rest <<<"$screens"
    screens="$rest $first"
done
printf '%-10s %6s %16s %16s %8s %8s\n' screen rounds 'displayed (ms)' 'complete (ms)' 'PSS MB' 'APK KB'
for screen in $screens; do
    IFS=: read -r name package activity apk <<<"$screen"
    [ -f "$work/$name.pss" ] || { echo "$name: no complete round"; continue; }
    printf '%-10s %6s %16s %16s %8s %8s\n' "$name" "$(wc -l < "$work/$name.pss")" "$(stats "$work/$name.displayed")" "$(stats "$work/$name.complete")" \
        "$(stats "$work/$name.pss" | sed 's,.* / ,,')" "$(($(stat -c %s "bin/$apk.apk") / 1024))"
done
sh_user "pm uninstall org.example.baseline; pm uninstall org.example.cross; rm -f $T/baseline.apk $T/cross.apk" >/dev/null
