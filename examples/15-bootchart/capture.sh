#!/bin/bash
# capture.sh DIRECTORY - record one boot of the device: enable the chart, restart, copy the files.
. "$(cd "$(dirname "$0")" && pwd)/../lib.sh"
[ $# = 1 ] || { echo "usage: capture.sh DIRECTORY" >&2; exit 1; }
mkdir -p "$1"
sh_root "touch /data/bootchart/enabled"
adb reboot
sleep 5
until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do
    [ -n "${AA_ADB:-}" ] || adb connect "127.0.0.1:$((6519 + ${CVD_NUM:-1}))" >/dev/null 2>&1
    sleep 1
done
sleep 5 # init stops the recording when sys.boot_completed becomes 1
adb exec-out "su root tar -C /data/bootchart -cf - ." </dev/null | tar -xf - -C "$1"
sh_root "rm /data/bootchart/enabled"
ls -l "$1"
