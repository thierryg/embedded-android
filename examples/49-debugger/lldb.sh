#!/bin/bash
# lldb.sh - debug the native program: start it under lldb-server, connect, stop, read the variables.
#
# Usage: lldb.sh           (lldb-server and the program must be in /data/local/tmp)
cd "$(dirname "$0")" && . ../lib.sh
port=5039
lldb=${NDKBIN:-$AA_WORK/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin}/lldb.sh

# [snippet:lldb]
adb shell "cd $T; ./lldb-server gdbserver 127.0.0.1:$port ./meter" >/dev/null 2>&1 &
adb forward "tcp:$port" "tcp:$port" >/dev/null
# [/snippet]
if [ -z "${AA_ADB:-}" ]; then
    ./relay.sh "$port" &
    relay=$!
fi
sleep 2
"$lldb" --batch \
    -o "target create bin/meter" \
    -o "gdb-remote 127.0.0.1:$port" \
    -o "breakpoint set --file meter.cpp --source-pattern-regexp 'the breakpoint'" \
    -o "continue" \
    -o "bt" \
    -o "frame variable *this" \
    -o "expression sum / (count + 1)" \
    -o "kill" 2>&1
adb forward --remove "tcp:$port"
[ -z "${relay:-}" ] || kill "$relay"
adb shell pkill -x meter        # when the connection failed, the program is still there
exit 0
