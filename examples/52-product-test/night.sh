#!/bin/bash
# night.sh - a nightly job: boot a device, run the acceptance module and CTS modules, decide.
#
# Usage: night.sh [-k] [-w WAIVERS] [MODULE...]
#
#   -k   use the device that runs already, instead of a new one that is stopped at the end
#   -w   accepted failures (default: data/waivers.txt), see ../52-cts/report.sh
#
# Status 0: the image is good. The report, and the logs if it is not, go to $AA_WORK/night/DATE.
set -euo pipefail
cd "$(dirname "$0")"
. ../env.sh
cvd=../cuttlefish/cvd.sh keep="" waivers=data/waivers.txt
while getopts hkw: option; do
    case $option in
    k) keep=yes ;;
    w) waivers=$OPTARG ;;
    *) sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 1 ;;
    esac
done
shift $((OPTIND - 1))

# [snippet:night]
out=$AA_WORK/night/$(date +%F_%H%M)
mkdir -p "$out"
if [ -z "$keep" ]; then
    export CVD_NUM=2                               # never the device of a colleague
    exec 9>"$AA_WORK/cvd2.lock"; flock 9           # wait until nobody else uses it
    trap '$cvd stop >/dev/null' EXIT               # also after an error
    $cvd start                                     # with the images of the last build
fi

module=$AA_WORK/cvd/cts/android-cts/testcases/OpalProductTest
mkdir -p "$module/x86_64"
cp OpalProductTest.config "$module/"
cp bin/OpalProductTest "$module/x86_64/OpalProductTest64"
../52-cts/cts.sh run OpalProductTest "$@" >"$out/console.txt"

cp "$AA_WORK/cvd/cts/android-cts/results/latest/test_result.xml" "$out/"
if ../52-cts/report.sh -w "$waivers" "$out/test_result.xml" | tee "$out/summary.txt"; then
    exit 0
fi
# The answer to "why" must be saved before the device disappears.
$cvd adb logcat -d -b all >"$out/logcat.txt"
$cvd sh dmesg >"$out/kernel.txt"
$cvd adb shell dumpsys dropbox --print >"$out/dropbox.txt"
echo "logs in $out"
exit 1
# [/snippet]
