#!/bin/bash
# test.sh - read two recorded reports, then the log of the running device.
cd "$(dirname "$0")" && . ../lib.sh

a=$(./triage.py data/bugreport.txt)
echo "$a" | cut -c1-120
expect "bugreport: the device" "device +aosp_cf_x86_64_only_phone-userdebug 17 " "$a"
expect "bugreport: the buffer main covers less time than radio" "18:06:23 to .* main" "$a"
expect "bugreport: an error found by GWP-ASan" "54 x ./crash uaf: \[GWP-ASan\]: Use After Free" "$a"
expect "bugreport: an ANR" "anr +1 x org.example.states: Broadcast" "$a"
expect "bugreport: same page with bash" "^$" "$(./triage.sh data/bugreport.txt | diff - <(echo "$a"))"

a=$(./triage.py < data/logcat.txt)
expect "logcat: an exception in Java" "java +1 x org.example.opal.meter: android.app.RemoteServiceException" "$a"
expect "logcat: same page with bash" "^$" "$(./triage.sh < data/logcat.txt | diff - <(echo "$a"))"

need_device
log=$(mktemp)
adb logcat -d -b all > "$log"
a=$(./triage.py "$log")
expect "running device: the period of the buffers" "period .* main" "$a"
expect "running device: same page with bash" "^$" "$(./triage.sh "$log" | diff - <(echo "$a"))"
rm "$log"
finish
