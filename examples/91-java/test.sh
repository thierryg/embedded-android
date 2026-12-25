#!/bin/bash
# test.sh - run the primer in Android, without installing it, and check what it prints.
cd "$(dirname "$0")" && . ../lib.sh
need_device
push bin/primer.apk
out=$(sh_user "CLASSPATH=$T/primer.apk app_process /system/bin org.example.primer.Primer")
echo "$out"
expect "bytes are signed" "byte -16, as unsigned 240, b >> 4 = -1, b >>> 28 = 15" "$out"
expect "a reference is copied, not the array" "a\[0\] = 42, length 3" "$out"
expect "== compares references" "s == t: false, s.equals\(t\): true" "$out"
expect "object, anonymous class, lambda" "1 2 3, Constant = 1" "$out"
expect "the bounds of arrays are checked" "caught: length=4; index=4" "$out"
expect "close() runs before the handler" "closed caught: .* finally" "$(tr '\n' ' ' <<<"$out")"
expect "records have a value" "Point\[x=1, y=2\]=2}, equal: true" "$out"
expect "the lock protects the counter" "counter = 40000" "$out"
expect "reflection" "release [0-9]+" "$out"
expect "Kotlin reads the Java object" "Reading\(name=constant, value=7\), 0xff, equal: false" "$out"
expect "null is part of the type" "one digit, 3, -1" "$out"
sh_user "rm -f $T/primer.apk"
finish
