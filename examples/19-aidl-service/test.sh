#!/bin/bash
# test.sh - start the service as root, call it from C++ and Java, with Binder and RPC Binder.
cd "$(dirname "$0")" && . ../lib.sh
out=$(./checkapi.sh)
echo "$out"
expect "a method in the middle breaks the interface" "INCOMPATIBLE  a new method in the middle" "$out"
need_device
for file in meterd meter opalmeter.apk; do push bin/$file; done
port=$((20000 + RANDOM % 10000)) # the previous one may still be in TIME_WAIT

out=$(sh_root "cd $T; ./meterd & sleep 0.5; ./meter read 1; ./meter read 9; ./meter label 'test bench'
    ./meter watch 3; nice -n -10 ./meter read 2; ./meter log; dumpsys opal.meter --short; ./meter bench 1000
    ./meter wait & sleep 0.3; kill %1; sleep 0.5; ./meter read 0")
echo "$out"
expect "a parcelable comes back" "^Sample\{channel: 1, unit: PERCENT, value: 21.5" "$out"
expect "an error of the service" "EX_SERVICE_SPECIFIC\): '1: no such channel'" "$out"
expect "the callback receives 3 samples" "^Sample\{channel: 2,.*label: test bench" "$out"
expect "a file descriptor in a reply" "^subscription finished" "$out"
expect "the server runs with the priority of the caller" "^read\(2\) from pid .* nice -10" "$out"
expect "dumpsys calls dump()" "^opal.meter: 4 calls, label \"test bench\"" "$out"
expect "the client is told of the death" "^the service died" "$out"

out=$(sh_root "cd $T; ./meterd >/dev/null & sleep 0.5; ./meter bench 1 >/dev/null
    (sleep 5; kill %1) & CLASSPATH=$T/opalmeter.apk timeout 20 app_process / org.example.opal.MeterClient 1000")
echo "$out"
expect "Java: the callback runs on a Binder thread" "onSample on thread binder:PID_[0-9]" "$out"
expect "Java: linkToDeath()" "^binderDied\(\)" "$out"

out=$(sh_root "cd $T; ./meterd -r $port &
    until ./meter -r $port read >/dev/null || [ \$((i = i + 1)) -gt 20 ]; do sleep 0.2; done
    ./meter -r $port watch 2; ./meter -r $port bench 500
    ./meter -r $port log; kill %1")
echo "$out"
expect "RPC Binder: the same interface on a socket" "^Sample\{channel: 1, unit: PERCENT" "$out"
expect "RPC Binder: no file descriptor without a UNIX socket" "FDS_NOT_ALLOWED" "$out"
# "su shell" would keep the SELinux domain of su: call the client from the real shell domain.
sh_root "nohup $T/meterd >/dev/null 2>&1 &"
sleep 0.5
expect "SELinux hides the service from the shell domain" "no such service, or not allowed" \
    "$(sh_user "$T/meter read 1")"
sh_root "kill \$(pidof meterd)"
sh_user "rm -f $T/meterd $T/meter $T/opalmeter.apk"
finish
