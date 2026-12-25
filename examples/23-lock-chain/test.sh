#!/bin/bash
# test.sh - block threads on purpose, ask ART for a dump with SIGQUIT, find the culprit.
cd "$(dirname "$0")" && . ../lib.sh
need_device
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
push bin/locks.apk
before=$(sh_root "ls /data/anr")
sh_user "CLASSPATH=$T/locks.apk app_process / --nice-name=org.example.locks org.example.locks.Locks" >"$dir/out" &
sleep 4
pid=$(sh_user "pidof org.example.locks")
sh_root "kill -3 $pid"
sleep 2
after=$(sh_root "ls /data/anr")
trace=$(comm -13 <(sort <<<"$before") <(sort <<<"$after") | head -1)
sh_root "cat /data/anr/$trace" >"$dir/trace"
sh_root "kill $pid; rm /data/anr/$trace"
wait
sh_user "rm -f $T/locks.apk"
./lockchain.py "$dir/trace" >"$dir/py"
./lockchain.sh "$dir/trace" >"$dir/sh"
cat "$dir/py"
if cmp -s "$dir/py" "$dir/sh"; then ok "lockchain.py = lockchain.sh"; else ko "the outputs differ"; diff "$dir/py" "$dir/sh"; fi
expect "main waits because of the sleep of slow" 'main.*binder.*slow" Sleeping at java.lang.Thread.sleep' "$(tr '\n' ' ' <"$dir/py")"
expect "the deadlock is found" 'left.*right.*left" again: DEADLOCK' "$(tr '\n' ' ' <"$dir/py")"
finish
