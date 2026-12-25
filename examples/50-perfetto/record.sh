#!/bin/bash
# record.sh - record a trace while a command runs on the device.
#
# Usage: record.sh CONFIG OUTPUT COMMAND...
#   record.sh start.pbtxt start.pftrace am start -W -S -n org.example.opal.trace/.SlowActivity
[ $# -ge 3 ] || { sed -n '2,5s/^# \{0,1\}//p' "$0"; exit 1; }
config=$(realpath "$1") output=$(realpath "$2")
shift 2
cd "$(dirname "$0")" && . ../lib.sh
remote=/data/misc/perfetto-traces/record.pftrace      # the only directory where perfetto may write

# [snippet:record]
# perfetto reads its configuration from the standard input, a file of this machine. The option
# --background-wait returns when all the data sources have started: no event of the command is lost.
adb shell "echo $(base64 -w0 "$config") | base64 -d |
    perfetto --txt --background-wait -c - -o $remote" >/dev/null 2>&1
adb shell "$*"
until adb shell "perfetto --query 2>/dev/null | grep -q 'Tracing sessions: 0'"; do sleep 1; done
adb exec-out cat "$remote" > "$output"
# [/snippet]
adb shell rm "$remote"
