#!/bin/bash
# test-system.sh - the library as a part of the system: a JAR in /system/framework, declared in
# /system/etc/permissions, then updated, then removed. A native library is made public in the
# same way. /system must be writable, so the test uses the second virtual device.
cd "$(dirname "$0")" && . ../lib.sh
. ./report.sh
[ -z "${AA_ADB:-}" ] || { echo "test-system.sh: SKIP, only on Cuttlefish"; exit 0; }
need_device
export CVD_NUM=2 CVD_MEM=${CVD_MEM:-3072} CVD_CPUS=${CVD_CPUS:-3}
CVD=../cuttlefish/cvd.sh
exec 9>"$AA_WORK/cvd2.lock"
flock 9 # one user of the second device at a time

# booted: wait until Android has started
booted() {
    until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do
        "$CVD" adb connect 127.0.0.1:6521 >/dev/null 2>&1
        sleep 1
    done
}
# framework: restart the framework, which reads the files of /system/etc/permissions only once
framework() {
    sh_root "stop; setprop sys.boot_completed 0; start"
    booted
    until sh_user "pm path android" | grep -q package:; do sleep 1; done
}
# put FILE PATH: copy a file into the system image
put() {
    push "$1" file.tmp
    sh_root "cp $T/file.tmp $2 && chmod 644 $2 && chown root:root $2 && restorecon $2 2>/dev/null && rm $T/file.tmp"
}

"$CVD" start || exit 1
trap '"$CVD" stop >/dev/null' EXIT
adb root >/dev/null; sleep 2; "$CVD" adb connect 127.0.0.1:6521 >/dev/null
adb remount -R 2>&1 | tail -1       # disables dm-verity, creates the overlays, restarts
sleep 5; booted
adb root >/dev/null; sleep 2; "$CVD" adb connect 127.0.0.1:6521 >/dev/null
adb remount 2>&1 | tail -1

title "1. the library is a part of the system"
jar=/system/framework/org.example.greeting.jar
xml=/system/etc/permissions/org.example.greeting.xml
put bin/greeting-1-dex.jar $jar
put system/org.example.greeting.xml $xml
put bin/libgreeting.example.so /system/lib64/libgreeting.example.so
put system/public.libraries-example.txt /system/etc/public.libraries-example.txt
framework
out=$(sh_user "dumpsys package libraries" | grep greeting); echo "$out"
expect "the package manager knows the library" "\(jar\) $jar" "$out"
expect "and the native library" "\(so\) libgreeting.example.so" "$out"
install uses; expect "the application is accepted" "Success" "$out"
report uses direct
expect "the class comes from the system" "PathClassLoader.* $jar" "$out"
report uses native
expect "the native library is accessible" "Hello from libgreeting.example.so" "$out"
install jar; report jar native
expect "but not without <uses-native-library>" "UnsatisfiedLinkError" "$out"

title "2. an update of the system"
put bin/greeting-2-dex.jar $jar
framework
report uses direct
expect "the application runs the new version, without an update" "compiled against version 1, runs version 2" "$out"
install fallback; report fallback direct
expect "the library of the system hides the copy of the application" "runs version 2" "$out"

title "3. the library disappears from the system"
sh_root "rm $xml $jar"
framework
# An application that is not a part of the system and misses a required library is deleted with
# its data when the package manager starts: SharedLibrariesImpl.updateAllSharedLibrariesLPw()
out=$(sh_user "pm list packages $APP"); echo "$out"
expect "the application that requires it was deleted" "^package:$APP.fallback package:$APP.jar $" \
    "$(sort <<<"$out" | tr '\n' ' ')"
report fallback direct
expect "the one that contains a copy uses it" "runs version 1" "$out"
expect "from its own file" "same loader as the application" "$out"
finish
