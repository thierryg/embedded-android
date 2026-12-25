#!/bin/bash
# test.sh - decode the partition misc of the device, then images made by hand.
cd "$(dirname "$0")" && . ../lib.sh
work=$(mktemp -d "${TMPDIR:-/tmp}/misc.XXXXXX")
trap 'rm -r "$work"' EXIT
# compare NAME: both versions must print the same text for $work/NAME
compare() {
    python3 misc.py "$work/$1" >"$work/$1.py.txt"
    cmp -s "$work/$1.py.txt" <(./misc.sh "$work/$1") && ok "$1: same output in Python and bash" || ko "$1: outputs differ"
}
# An image as "adb reboot recovery" leaves it, with a request to wipe the data.
head -c 65536 /dev/zero >"$work/request"
printf 'boot-recovery' | dd of="$work/request" conv=notrunc status=none
printf 'recovery\n--wipe_data\n' | dd of="$work/request" bs=1 seek=64 conv=notrunc status=none
compare request
expect "the command and its arguments are decoded" "recovery --wipe_data" "$(cat "$work/request.py.txt")"
expect "an empty image has no slots" "no control block" "$(cat "$work/request.py.txt")"
need_device
adb exec-out "su root dd if=/dev/block/by-name/misc bs=64k count=1 status=none" </dev/null >"$work/device"
compare device
cat "$work/device.py.txt"
expect "the control block of the slots is valid" "2 slots, active _[ab], CRC good" "$(cat "$work/device.py.txt")"
slot=$(sh_user getprop ro.boot.slot_suffix)
expect "the slot that has started is marked successful" "slot ${slot#_} .*successful 1" "$(cat "$work/device.py.txt")"
finish
