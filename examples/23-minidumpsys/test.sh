#!/bin/bash
# test.sh - the output is that of dumpsys, the errors are reported.
cd "$(dirname "$0")" && . ../lib.sh
need_device
push bin/minidumpsys
run() { sh_user "$T/minidumpsys $*"; }
expect "same text as dumpsys" "^same$" \
    "$(sh_user "$T/minidumpsys battery 2>/dev/null >$T/mini.txt; dumpsys battery >$T/dumpsys.txt;
                cmp $T/mini.txt $T/dumpsys.txt && echo same; rm $T/mini.txt $T/dumpsys.txt")"
expect "arguments go to the service" "SystemServiceManager" "$(run system_server_dumper --list)"
expect "size, duration and status" "battery: [0-9]+ bytes in [0-9]+ ms, status 0" "$(run battery '2>&1 >/dev/null')"
expect "unknown service" "no service nothing" "$(run nothing 2>&1 '2>&1')"
run battery '2>/dev/null' | head -4
sh_user "rm $T/minidumpsys"
finish
