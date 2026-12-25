#!/bin/bash
# adbkit.sh - the pieces that scripts around adb need, without the usual traps.
#
# Usage: adbkit.sh devices                 serial numbers of the devices that are ready
#        adbkit.sh each ARGS...            run "adb ARGS" on all of them, at the same time
#        adbkit.sh run COMMAND [ARG...]    run a command; each argument arrives as it is
#        adbkit.sh boot [SECONDS]          wait for the end of the boot (default 180)
#        adbkit.sh shot FILE.png           take a screenshot
#        adbkit.sh log PACKAGE [ARGS...]   log of the processes of one application
#        adbkit.sh save DIRECTORY FILE.tar copy a directory of the device, as root, in one stream
#        adbkit.sh port TARGET             forward a free port to TARGET and print its number
#
# Environment: ADB, the program to run (default adb); ANDROID_SERIAL selects the device.
set -euo pipefail
ADB=${ADB:-adb}

# [snippet:quote]
# quote WORDS...: protect each word for the shell of the device
quote() {
    local word
    for word; do
        printf "'%s' " "${word//\'/\'\\\'\'}"
    done
}
# [/snippet]

# devices: the second column says device, unauthorized, offline, recovery...
devices() { "$ADB" devices </dev/null | awk 'NR > 1 && $2 == "device" { print $1 }'; }

# [snippet:each]
# each ARGS...: one adb per device; the status is 0 if all of them succeed
each() {
    local serial job status=0 jobs=()
    while read -r serial; do
        "$ADB" -s "$serial" "$@" </dev/null 2>&1 | sed "s|^|$serial: |" &
        jobs+=($!)
    done < <(devices)
    [ ${#jobs[@]} -gt 0 ] || { echo "adbkit: no device" >&2; return 1; }
    for job in "${jobs[@]}"; do
        wait "$job" || status=1
    done
    return $status
}
# [/snippet]

# [snippet:boot]
# boot SECONDS: "adb wait-for-device" returns long before the framework is ready
boot() {
    local end=$((SECONDS + ${1:-180}))
    until [ "$("$ADB" shell getprop sys.boot_completed </dev/null 2>/dev/null | tr -d '\r')" = 1 ]; do
        [ $SECONDS -lt $end ] || { echo "adbkit: no complete boot in time" >&2; return 1; }
        sleep 1
    done
}
# [/snippet]

# shot FILE: exec-out has no terminal, so it changes no byte; it has no exit status either
shot() {
    "$ADB" exec-out screencap -p </dev/null > "$1"
    [ "$(head -c 8 "$1" | od -An -tx1 | tr -d ' \n')" = 89504e470d0a1a0a ] ||
        { echo "adbkit: $1 is not a PNG image" >&2; return 1; }
}

# log PACKAGE ARGS...: an application may have several processes, all with the same UID
log() {
    local package=$1 uid
    shift
    uid=$("$ADB" shell pm list packages -U "$package" </dev/null | tr -d '\r' |
        sed -n "s/^package:$package uid:\([0-9]*\).*/\1/p")
    [ -n "$uid" ] || { echo "adbkit: $package is not installed" >&2; return 1; }
    "$ADB" shell "logcat --uid=$uid $(quote "$@")" </dev/null
}

# save DIRECTORY FILE: tar keeps owners, modes, and links, which adb pull does not
save() {
    "$ADB" exec-out "su root tar -C $(quote "$1") -cf - . 2>/dev/null" </dev/null > "$2"
    tar -tf "$2" >/dev/null || { echo "adbkit: the archive is not complete" >&2; return 1; }
}

command=${1:-help}
[ $# = 0 ] || shift
case $command in
devices | each) "$command" "$@" ;;
run)  "$ADB" shell "$(quote "$@")" ;;
boot) boot "$@" ;;
shot) shot "${1:?name of the file}" ;;
log)  log "${1:?name of the package}" "${@:2}" ;;
save) save "${1:?directory}" "${2:?name of the archive}" ;;
port) "$ADB" forward tcp:0 "${1:?target, for example localabstract:name}" </dev/null ;;
*)    sed -n '4,13s/^# \{0,1\}//p' "$0" >&2; exit 2 ;;
esac
