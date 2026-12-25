#!/bin/bash
# test.sh - record the start of the slow application and explain it.
cd "$(dirname "$0")" && . ../lib.sh
need_device
./get-tools.sh || { echo "50-perfetto: SKIP, trace_processor cannot be downloaded"; exit 0; }

expect "install the application" Success "$(install_apk bin/opaltrace.apk)"
a=$(./record.sh start.pbtxt bin/start.pftrace am start -W -S -n org.example.opal.trace/.SlowActivity)
expect "the start is cold" "LaunchState: COLD" "$a"
a=$(./startup.py bin/start.pftrace)
echo "$a"
expect "the trace contains the start" "^org.example.opal.trace: cold start, [0-9.]+ ms" "$a"
expect "the application marked its sections" "1 x  opal:decode" "$a"
expect "the wait of 150 ms was ended by a timer" "1[5-9][0-9]\.[0-9] ms .*opal:waitForDevice woken by" "$a"
expect "a hundred questions to the package manager" " 100 x  IPackageManager::hasSystemFeature" "$a"
expect "same report with bash" "^$" "$(./startup.sh bin/start.pftrace | diff - <(echo "$a"))"
sh_user "am force-stop org.example.opal.trace; pm uninstall org.example.opal.trace; rm -f $T/opaltrace.apk" >/dev/null
finish
