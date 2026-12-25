#!/bin/bash
# jdb.sh - debug the Java application: it waits, we attach, stop in a method, and read its fields.
#
# Usage: jdb.sh            (the package must be installed)
cd "$(dirname "$0")" && . ../lib.sh
package=org.example.opal.meter port=8700

# [snippet:jdb]
adb shell am start -D -n "$package/.MeterActivity" >/dev/null     # -D: wait for a debugger
until pid=$(adb shell pidof "$package" | tr -d '\r'); [ -n "$pid" ]; do sleep 0.5; done
sleep 2
adb forward "tcp:$port" "jdwp:$pid" >/dev/null
# [/snippet]
if [ -z "${AA_ADB:-}" ]; then
    ./relay.sh "$port" &
    relay=$!
fi
sleep 1
# The commands are sent slowly: jdb has no script mode, and a breakpoint needs time to be reached.
{   sleep 2; echo "stop in $package.MeterActivity.add"
    sleep 1; echo "resume"
    sleep 6; echo "where"
    sleep 1; echo "print this.samples[0]"
    sleep 1; echo "print this.count"
    sleep 1; echo "clear $package.MeterActivity.add"
    sleep 1; echo "step up"
    sleep 1; echo "print this.sum"
    sleep 1; echo "cont"
    sleep 1; echo "quit"
} | jdb -attach "localhost:$port" -sourcepath src 2>&1 | sed 's/^\(> \|main\[1\] \)*//'
adb forward --remove "tcp:$port"
[ -z "${relay:-}" ] || kill "$relay"
adb shell am force-stop "$package"
