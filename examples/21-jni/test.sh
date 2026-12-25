#!/bin/bash
# test.sh - run the measurement in app_process and check the order of the costs.
cd "$(dirname "$0")" && . ../lib.sh
need_device
push bin/jnibench.apk
out=$(sh_user "CLASSPATH=$T/jnibench.apk app_process /system/bin org.example.jnibench.Main $T/jnibench.apk")
echo "$out"
# cost NAME: the time of a call in tenths of a nanosecond
cost() { awk -v n="$1" '$1 == n { print $2 * 10 }' <<<"$out"; }
normal=$(cost native) fast=$(cost @FastNative) critical=$(cost @CriticalNative)
[ "$fast" -lt "$normal" ] && ok "@FastNative is cheaper than an ordinary native method" || ko "$fast $normal"
[ "$critical" -le "$fast" ] && ok "@CriticalNative is cheaper than @FastNative" || ko "$critical $fast"
expect "100000 local references fit in the table" "kept: 100000" "$out"
expect "NewGlobalRef gives a global reference" "kept reference: 2" "$out"
expect "an exception raised in C is caught in Java" "caught: thrown by C" "$out"
sh_user "rm -f $T/jnibench.apk"
finish
