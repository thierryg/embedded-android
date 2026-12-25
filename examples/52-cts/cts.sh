#!/bin/bash
# cts.sh - run some modules of the official CTS on the virtual device, without the 30 GB of the
# archive.
#
# Usage: cts.sh fetch                 the harness and its Java (470 MB), into $AA_WORK/cvd/cts
#        cts.sh list [REGEX]          the modules of the archive, with their size in MB
#        cts.sh get MODULE...         fetch modules, for example CtsGestureTestCases
#        cts.sh run MODULE...         run them; the report is in .../cts/android-cts/results
#        cts.sh retry SESSION         run again the tests of a session that failed or did not run
#        cts.sh console ARGS...       another command of cts-tradefed, for example: list results
#
# The options of "run" protect a device that is shared: no reboot, no change of the
# preconditions. A run for a certification must not use them.
set -euo pipefail
. "$(dirname "$0")/../env.sh"
here=$(cd "$(dirname "$0")" && pwd)
url=https://dl.google.com/dl/android/cts/android-cts-17.2_r1-linux_x86-x86.zip
# The container of the second device when CVD_NUM is 2, as in cvd.sh. Not in AA_CVD: this variable is
# exported, and cvd.sh, called at the end of a run, would add the number again.
container=$AA_CVD
[ "${CVD_NUM:-1}" = 1 ] || container=$AA_CVD$CVD_NUM
dir=$AA_WORK/cvd/cts cts=$AA_WORK/cvd/cts/android-cts

# Fetch the files that match the expressions.
fetch() { "$here/zipget.sh" "$url" "$dir" "$@"; }

# Run cts-tradefed in the container of the device, where its adb is. DISABLE_CLEARCUT=1 stops the
# statistics of use that Trade Federation sends to Google.
tradefed() {
    mkdir -p "$dir/home"
    docker exec -u "$(id -u)" -w "$dir" -e HOME="$dir/home" \
        -e PATH="$AA_WORK/cvd/bin:/usr/bin:/bin" -e DISABLE_CLEARCUT=1 -e USE_ATS=false \
        "$container" "$cts/tools/cts-tradefed" "$@"
}

case ${1:-} in
fetch) fetch '^android-cts/tools/' '^android-cts/jdk/(?!jmods|lib/src.zip|legal)' \
           '^android-cts/testcases/CtsDeviceInfo/' ;;
list)  "$here/zipget.sh" "$url" | awk -F'[ /]' '$4 == "testcases" && NF > 5 { size[$5] += $2 }
           END { for (name in size) printf "%8.1f %s\n", size[name] / 1e6, name }' |
           sort -k2 | grep -E -- "${2:-.}" ;;
get)   shift; for module; do fetch "^android-cts/testcases/$module/"; done ;;
# [snippet:run]
run | retry)
    if [ "$1" = run ]; then
        shift
        command=(cts --primary-abi-only --disable-reboot --skip-preconditions
            --skip-all-system-status-check)
        for module; do command+=(--include-filter "$module"); done
    else
        command=(retry --retry "$2")                    # the options are those of the session
    fi
    tradefed run commandAndExit "${command[@]}" >"$dir/console.txt" 2>&1 || true
    # The status of cts-tradefed is 0 even if it refuses the command: look for the results.
    sed -n '/= Results =/,/End of Results/p' "$dir/console.txt" | grep . ||
        { grep -E "^Failed|Exception" "$dir/console.txt" >&2; exit 1; }
# [/snippet]
    # What the run leaves behind: two directories, two settings, and no lock screen any more.
    "$here/../cuttlefish/cvd.sh" adb shell 'rm -rf /sdcard/device-info-files
        rm -rf /sdcard/dynamic-config-files; settings delete global package_verifier_enable
        settings delete global verifier_engprod; locksettings set-disabled false' >/dev/null
    ;;
console) shift; tradefed "$@" 2>&1 | grep -vE "^[0-9-]+ [0-9:]+ [VDIWE]/|^$|^\s+at |^java" ;;
*)     sed -n '2,12s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
