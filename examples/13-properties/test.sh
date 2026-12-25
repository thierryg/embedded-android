#!/bin/bash
# test.sh - read the properties without libc, then wait for changes with libc.
cd "$(dirname "$0")" && . ../lib.sh
need_device
push bin/propdump; push bin/propwatch
areas=/dev/__properties__
out=$(sh_root "$T/propdump $areas/u:object_r:build_prop:s0")
tail -4 <<<"$out"
release=$(sh_user getprop ro.build.version.release)
expect "propdump finds the same value as getprop" "^ro.build.version.release +serial 0x[0-9a-f]+ \[$release\]" "$out"
expect "it prints a summary of the area" "build_prop:s0: [0-9]+ properties, [0-9]+ of [0-9]+ bytes" "$out"
all=$(sh_root "$T/propdump $areas/u:* 2>/dev/null | grep -c ' serial 0x'")
known=$(sh_root "getprop | grep -c '^\['")
echo "propdump: $all properties, getprop: $known"
[ $((all - known)) -ge -5 ] && [ $((all - known)) -le 40 ] && ok "both see the same properties" || ko "$all and $known"
out=$(sh_user "$T/propwatch 3 & sleep 1; setprop debug.aa.one hello; sleep 0.3; setprop debug.aa.one world; wait")
echo "$out"
expect "propwatch sees a new property" "debug.aa.one = \[hello\]" "$out"
expect "and a new value" "debug.aa.one = \[world\]" "$out"
out=$(sh_user "setprop ro.build.version.release 1 2>&1; getprop ro.build.version.release")
expect "a read-only property keeps its value" "$release$" "$out"
finish
