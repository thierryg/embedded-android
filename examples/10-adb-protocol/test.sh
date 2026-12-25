#!/bin/bash
# test.sh - compare our clients, in Python and in bash, with adb
cd "$(dirname "$0")" && . ../lib.sh
need_device
adb shell true                                  # starts the server, and connects the device
work=$AA_WORK/cvd/proto
mkdir -p "$work"
trap 'rm -f "$work"/{big,pulled.py,pulled.sh}; sh_user "rm -f /data/local/tmp/proto.*"' EXIT
head -c 300000 /dev/urandom > "$work/big"
sum=$(md5sum < "$work/big" | cut -c1-32)
version=$(adb version | sed -n 's/^Android Debug Bridge version 1\.0\.//p')

for kind in py sh; do
    proto() { ./run.sh "adbproto.$kind" "$@"; }
    expect "$kind: version of the server" "^$version$" "$(proto version)"
    expect "$kind: list of the devices" "^127.0.0.1:6520.device$" "$(proto devices)"
    out=$(proto shell 'echo one; echo two >&2; exit 3' 2> /dev/null)
    expect "$kind: exit status, and standard output alone" "^one 3$" "$out $?"
    proto push big /data/local/tmp/proto.$kind
    expect "$kind: push of 300 KB" "^$sum" "$(sh_user "md5sum /data/local/tmp/proto.$kind")"
    proto pull /data/local/tmp/proto.$kind pulled.$kind
    expect "$kind: pull" "^$sum" "$(md5sum < "$work/pulled.$kind")"
    expect "$kind: error of the device" "No such file" "$(proto pull /nofile x 2>&1)"
    trace=$(proto direct 127.0.0.1:6520 "exec:echo hello" 2>&1 > /dev/null)
    echo "$trace" | cut -c1-70 | sed 's/^/    /'
    expect "$kind: messages of one service" "^CNXN CNXN OPEN OKAY WRTE OKAY CLSE $" \
        "$(echo "$trace" | awk '{ printf "%s ", $2 }')"
done
finish
