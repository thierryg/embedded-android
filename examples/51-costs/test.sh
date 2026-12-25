#!/bin/bash
# test.sh - run the measurements, and verify what must be true on every device.
cd "$(dirname "$0")" && . ../lib.sh

need_device
push bin/costs
a=$(sh_user "cd $T && ./costs; ls costs.tmp; rm costs" 2>&1)
echo "$a"
# Print the cost of the operation whose name starts with $1.
cost() { awk -v name="$1" 'index($0, name) == 1 { print $NF }' <<<"$a"; }
expect "thirteen operations are measured" "^13$" "$(grep -cE '  +[0-9]+$' <<<"$a")"
expect "a mutex without waiting is cheaper than a system call" yes \
    "$([ "$(cost mutex)" -lt "$(cost 'system call')" ] && echo yes)"
expect "a Binder call costs more than 20 system calls" yes \
    "$([ "$(cost Binder)" -gt $((20 * $(cost 'system call'))) ] && echo yes)"
expect "fsync costs more than 1000 copies from the page cache" yes \
    "$([ "$(cost write\ 4)" -gt $((1000 * $(cost read\ 4))) ] && echo yes)"
expect "no file remains" "No such file" "$a"
finish
