#!/bin/bash
# test.sh - drive the application from the shell and read its journal after each step.
cd "$(dirname "$0")" && . ../lib.sh
need_device
app=org.example.journal
uri=content://$app/events

# Print the journal, then empty it, so that each step shows only its own callbacks.
journal() {
    local rows
    rows=$(sh_user "content query --uri $uri --projection event:process:pid; content delete --uri $uri")
    sed -n 's/^Row: [0-9]* event=\(.*\), process=\(.*\), pid=\(.*\)/\2 \3 \1/p' <<<"$rows"
}
# in_order TEXT WORDS...: the words appear in this order in $log.
in_order() {
    local text=$1 pattern
    shift
    pattern=$(printf '%s.*' "$@")
    if tr '\n' ' ' <<<"$log" | grep -qE "$pattern"; then ok "$text"; else ko "$text: $log"; fi
}

install_apk bin/journal.apk >/dev/null
# The language of a package survives its removal: forget the one of a previous run.
sh_user "cmd locale set-app-locales $app --user 0"
log=$(journal); echo "$log"
in_order "a query starts the process, without any activity" Provider.onCreate Application.onCreate

# Print the activities of the other applications that came in front since the time $1.
others() {
    sh_root "logcat -b events -d -T '$1'" | grep wm_set_resumed_activity |
        grep -v -e "$app" -e launcher
}

# The life of the activity: visible, created again, then restored in another process.
# The journal of each step goes to a variable; the checks come later.
scenario() {
    sh_user "am force-stop $app; cmd locale set-app-locales $app --user 0
             am start -W -n $app/.MainActivity --ei count 5" >/dev/null; sleep 1
    visible=$(journal)
    sh_user "cmd locale set-app-locales $app --user 0 --locales fr"; sleep 2
    configured=$(journal); old=$(sh_user "pidof $app")
    # "am kill" ignores a process that is still visible: repeat it until the process is gone
    sh_user "input keyevent HOME
             for i in 1 2 3 4 5 6 7 8 9 10; do sleep 1; am kill $app; pidof $app || break; done
             am start -W -n $app/.MainActivity" >/dev/null
    restored=$(journal); new=$(sh_user "pidof $app")
}

# An application of another test may take the screen and stop ours: then begin again.
for attempt in 1 2 3 4 5; do
    since=$(sh_user "date '+%m-%d %H:%M:%S.000'")
    scenario
    [ -z "$(others "$since")" ] && break
    echo "attempt $attempt: another application took the screen"; sleep 3
done
log=$visible; echo "$log"
in_order "the activity becomes visible, then active" "Activity.onCreate title=Journal" onStart onResume
log=$configured; echo "$log"
in_order "a new configuration creates the activity again" onPause onStop \
    "onDestroy for a new configuration" "onCreate title=Journal de bord restored=5"
log=$restored; echo "$log"
in_order "after the death of the process, the state comes back" onStop Provider.onCreate "restored=5"
expect "it is another process" "yes" "$([ "$old" != "$new" ] && echo yes)"

sh_user "am startservice -n $app/.SumService --ei n 1000; sleep 2" >/dev/null
log=$(journal); echo "$log"
in_order "the service runs in its own process" "$app:worker [0-9]+ Service.onStartCommand sum\(1000\)=500500"

sh_user "am broadcast -a $app.POKE -p $app --es text hello; sleep 1" >/dev/null
log=$(journal); echo "$log"
in_order "the receiver of the manifest runs" "Receiver.onReceive hello"

sh_user "am force-stop $app; am broadcast -a $app.POKE -p $app --es text again; sleep 1" >/dev/null
log=$(journal); echo "$log"
expect "a stopped package receives no broadcast" "^0$" "$(grep -c again <<<"$log")"

sh_user "cmd locale set-app-locales $app --user 0; pm uninstall $app; rm -f $T/journal.apk" >/dev/null
finish
