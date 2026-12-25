# lib.sh - functions for the tests of the examples. Source it from test.sh: . ../lib.sh
#
#   need_device          skip the test when no Android device is running
#   adb ARGS...          adb of the running Cuttlefish; with AA_ADB=adb, the adb of this machine
#   sh_user COMMAND      run a command in Android as the user "shell"
#   sh_root COMMAND      the same as root (needs a userdebug build)
#   push FILE [NAME]     copy a program to /data/local/tmp and make it executable
#   install_apk FILE     install a package and grant its permissions
#   ok TEXT, ko TEXT     report a result
#   expect TEXT PATTERN VALUE     compare a value with a regular expression
#   finish               print the summary and set the exit status
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$HERE/env.sh"
passed=0 failed=0
T=/data/local/tmp

adb() {
    if [ -n "${AA_ADB:-}" ]; then "$AA_ADB" "$@"; else "$HERE/cuttlefish/cvd.sh" adb "$@"; fi
}
sh_user() { adb shell "$@" </dev/null | tr -d '\r'; }
sh_root() { adb shell su root sh -c "'$(printf '%s' "$*" | sed "s/'/'\\\\''/g")'" </dev/null | tr -d '\r'; }

push() {
    local name=${2:-$(basename "$1")}
    if [ -n "${AA_ADB:-}" ]; then
        "$AA_ADB" push "$1" "$T/$name" >/dev/null 2>&1
    else # this adb runs in the container, which only sees $AA_WORK/cvd
        mkdir -p "$AA_WORK/cvd/push"
        cp "$1" "$AA_WORK/cvd/push/$name"
        adb push "push/$name" "$T/$name" >/dev/null 2>&1
    fi
    sh_user "chmod 755 $T/$name"
}
install_apk() {
    push "$1"
    sh_user "pm install -r -t -g $T/$(basename "$1"); rm -f $T/$(basename "$1")"
}
need_device() {
    [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && return
    echo "$(basename "$PWD"): SKIP, no Android device (examples/cuttlefish/cvd.sh start)"
    exit 0
}
ok() { passed=$((passed + 1)); echo "ok   $1"; }
ko() { failed=$((failed + 1)); echo "FAIL $1"; }
expect() {
    if grep -qE -- "$2" <<<"$3"; then ok "$1"; else ko "$1: expected /$2/, got: $(head -c 300 <<<"$3")"; fi
}
finish() { echo "$(basename "$PWD"): $passed passed, $failed failed"; [ "$failed" = 0 ]; }
