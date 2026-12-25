#!/bin/bash
# test.sh - build the timeline of the last boot of the device with both versions of the tool.
cd "$(dirname "$0")" && . ../lib.sh
need_device
work=$(mktemp -d "$AA_WORK/timeline.XXXXXX")
trap 'rm -r "$work"' EXIT
expect "the user shell does not see ro.boottime.*" "^0$" "$(sh_user "getprop | grep -c '^\[ro.boottime'")"
sh_root getprop >"$work/getprop"
sh_root "logcat -d -b events -v monotonic" >"$work/events"
python3 boot_timeline.py "$work/getprop" "$work/events" | tee "$work/python"
./boot_timeline.sh "$work/getprop" "$work/events" >"$work/bash"
cmp -s "$work/python" "$work/bash" && ok "same table in Python and bash" || ko "the tables differ"
expect "the stages of init are there" "on zygote-start" "$(cat "$work/python")"
expect "the end of the boot too" "sys.boot_completed=1" "$(cat "$work/python")"
finish
