#!/bin/bash
# test.sh - query the real service manager, then play client and server in a private world.
cd "$(dirname "$0")" && . ../lib.sh
need_device
for program in sm server client states world; do push bin/$program rb-$program; done

expect "handle 0 answers" "handle 0 is alive" "$(sh_user $T/rb-sm ping)"
expect "the services are listed" "^[23][0-9]{2} services" "$(sh_user $T/rb-sm list)"
expect "a handle and its interface" "handle [0-9]+, interface android.app.IActivityManager" \
    "$(sh_user $T/rb-sm get activity)"

before=$(sh_root "grep -c binderfs /proc/1/mountinfo")
out=$(sh_root "cd $T; timeout 20 ./rb-world sh -c 'timeout 15 ./rb-server /dev/binder & sleep 0.2;
    timeout 10 ./rb-client /dev/binder; wait'")
echo "$out"
expect "call, object, one-way, death" "call to the dead object: 1, BR_DEAD_REPLY" "$out"
out=$(sh_root "cd $T; timeout 30 ./rb-world ./rb-states /dev/binder")
echo "$out"
expect "a frozen process refuses the call" "frozen process: +BR_FROZEN_REPLY" "$out"
expect "a private servicemanager is alone" "Found 1 services" \
    "$(sh_root "$T/rb-world -s service list")"
expect "the mounts of the system did not change" "^$before$" \
    "$(sh_root "grep -c binderfs /proc/1/mountinfo")"
sh_user "rm -f $T/rb-sm $T/rb-server $T/rb-client $T/rb-states $T/rb-world"
finish
