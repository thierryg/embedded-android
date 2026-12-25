#!/bin/bash
# cfadb.sh - the adb of the running Cuttlefish, with its standard input (cvd.sh does not pass it).
#
# The test gives it to adbkit.sh as ADB; with AA_ADB=adb it runs the adb of this machine.
. "$(dirname "$0")/../env.sh"
[ -z "${AA_ADB:-}" ] || exec "$AA_ADB" "$@"
dir=$AA_WORK/cvd
exec docker exec -i -u "$(id -u)" -e HOME="$dir" -e ANDROID_SERIAL="${ANDROID_SERIAL:-}" -w "$dir" \
    "$AA_CVD" bin/adb "$@"
