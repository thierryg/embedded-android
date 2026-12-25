#!/bin/bash
# test.sh - find the same error twice: with jdb in an application, with lldb in a native program.
cd "$(dirname "$0")" && . ../lib.sh
need_device
for tool in jdb socat; do
    command -v $tool >/dev/null || { echo "49-debugger: SKIP, $tool is not installed"; exit 0; }
done
server=$(ls "$AA_WORK"/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/lib/clang/*/lib/linux/x86_64/lldb-server)

expect "install the application" Success "$(install_apk bin/meter.apk)"
a=$(./jdb.sh)
echo "$a" | grep -E "^Breakpoint hit|^  \[[1-3]\]| = |^Step"
expect "jdb: the breakpoint is reached" 'Breakpoint hit: .*MeterActivity.add' "$a"
expect "jdb: the backtrace" '\[2\] org.example.opal.meter.MeterActivity.average' "$a"
expect "jdb: the value of an array element" 'this.samples\[0\] = 100' "$a"
expect "jdb: the first sum is the second sample" 'this.sum = 120' "$a"
sh_user "pm uninstall org.example.opal.meter" >/dev/null

push bin/meter
push "$server" lldb-server
a=$(./lldb.sh)
echo "$a" | grep -E "stop reason = breakpoint|sum =|count =|\(int\)"
expect "lldb: the breakpoint is reached" 'stop reason = breakpoint 1.1' "$a"
expect "lldb: three samples only" 'count = 3' "$a"
expect "lldb: an expression" '\(int\) \$0 = 105' "$a"
sh_user "rm -f $T/meter $T/lldb-server $T/meter.apk"
finish
