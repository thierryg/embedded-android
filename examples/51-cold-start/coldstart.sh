#!/bin/bash
# coldstart.sh - measure cold starts of an application in several variants, interleaved.
#
# Usage: coldstart.sh [-n ROUNDS] COMPONENT NAME=COMMAND [NAME=COMMAND...] > times.txt
#   coldstart.sh -n 20 org.example.opal.trace/.SlowActivity \
#       'verify=cmd package compile -m verify -f org.example.opal.trace' \
#       'speed=cmd package compile -m speed -f org.example.opal.trace'
#
# In each round, each variant is prepared by its command, then the application is started once.
# One line per start: ROUND NAME MILLISECONDS. Round 0 is not printed: it fills the caches.
cd "$(dirname "$0")" && . ../lib.sh
rounds=20
[ "$1" = -n ] && { rounds=$2; shift 2; }
[ $# -ge 2 ] || { sed -n '2,10s/^# \{0,1\}//p' "$0"; exit 1; }
component=$1; shift

# [snippet:rounds]
for round in $(seq 0 "$rounds"); do
    for variant in "$@"; do
        adb shell "${variant#*=}" >/dev/null </dev/null
        # -S stops the application first; -W waits for the first frame and prints the time.
        answer=$(adb shell am start -W -S -n "$component" </dev/null | tr -d '\r')
        grep -q "LaunchState: COLD" <<<"$answer" || { echo "not a cold start" >&2; continue; }
        time=$(sed -n 's/^TotalTime: //p' <<<"$answer")
        [ "$round" = 0 ] || echo "$round ${variant%%=*} $time"
        sleep 1                               # let the system finish the work of this start
    done
done
# [/snippet]
adb shell am force-stop "${component%%/*}"
