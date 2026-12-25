#!/bin/bash
# test.sh - show the traps of scripts around adb, one by one, then check adbkit.sh.
cd "$(dirname "$0")" && . ../lib.sh
need_device
adb shell true # connects the server to the virtual device
export ADB=$PWD/cfadb.sh ANDROID_SERIAL=${ANDROID_SERIAL:-127.0.0.1:6520}
[ -z "${AA_ADB:-}" ] || unset ANDROID_SERIAL
kit=./adbkit.sh
tmp=$(mktemp -d)
trap 'rm -r "${tmp:?}"' EXIT

# [snippet:stdin]
printf 'one\ntwo\nthree\n' > "$tmp/list"
eaten=$(while read -r word; do $ADB shell echo "$word"; done < "$tmp/list")
whole=$(while read -r word; do $ADB shell echo "$word" </dev/null; done < "$tmp/list")
# [/snippet]
expect "adb shell eats the input of the loop" '^one$' "$(tr '\n' ' ' <<<"$eaten" | sed 's/ $//')"
expect "with </dev/null, or adb shell -n, the loop is complete" '^one two three $' "$(tr '\n' ' ' <<<"$whole")"

status() { "$@" >/dev/null 2>&1 </dev/null; echo $?; }
expect "adb shell returns the status of the command" '^3$' "$(status $ADB shell 'exit 3')"
expect "but not with -x, the old protocol" '^0$' "$(status $ADB shell -x 'exit 3')"
expect "nor with exec-out" '^0$' "$(status $ADB exec-out 'exit 3')"
expect "a pipe hides a failure" '^0$' "$(status $ADB shell 'false | true')"
expect "pipefail shows it" '^1$' "$(status $ADB shell 'set -o pipefail; false | true')"

expect "words lose their spaces" '^a b$' "$($ADB shell echo 'a   b' </dev/null)"
expect "quoted twice, they keep them" '^a   b$' "$($ADB shell "echo 'a   b'" </dev/null)"
bytes=$($ADB shell -tt 'echo a' </dev/null | od -An -c | tr -d ' \n')
expect "a terminal turns the end of line into CR LF" '^a\\r\\n$' "$bytes"
expect "without one, the bytes are intact" '^a\\n$' "$($ADB shell 'echo a' </dev/null | od -An -c | tr -d ' \n')"

expect "devices" "^${ANDROID_SERIAL:-.}" "$($kit devices)"
expect "each" ': 37' "$($kit each shell getprop ro.build.version.sdk)"
expect "run keeps quotes, spaces, and dollars" "^it's  \\\$HOME \*$" "$($kit run echo "it's  \$HOME *" </dev/null)"
expect "run returns the status" '^7$' "$(status $kit run sh -c 'exit 7')"
expect "boot" '^0$' "$(status $kit boot 30)"
$kit shot "$tmp/shot.png"
expect "shot" 'PNG image data, [0-9]+ x [0-9]+' "$(file -b "$tmp/shot.png")"
expect "log refuses an unknown package" 'org.example.nothing is not installed' "$($kit log org.example.nothing -d 2>&1)"
expect "log of the package of the settings" '^0$' "$(status $kit log com.android.settings -d -t 5)"
$kit save /system/etc/selinux "$tmp/selinux.tar"
expect "save keeps the owners" 'root/root .*plat_sepolicy.cil' "$(tar -tvf "$tmp/selinux.tar")"
port=$($kit port localabstract:adbkit)
expect "port" '^[0-9]+$' "$port"
$ADB forward --remove "tcp:$port" </dev/null
finish
