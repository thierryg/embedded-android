#!/bin/bash
# hals.sh - which HALs does the running device declare, and are they really there?
#
# Usage: hals.sh [ADB_COMMAND]      default: adb. The device must accept "su root" (userdebug build).
#
# Same report as hals.py: instances declared in the vendor manifest, registered in servicemanager,
# and packages of the compatibility matrix that the device does not declare.
export LC_ALL=C
[ "$1" = -h ] || [ "$1" = --help ] && { sed -n '2,7s/^# \{0,1\}//p' "$0"; exit 1; }
adb=${1:-adb}
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT

$adb shell service list | awk 'NR > 1 { sub(/:$/, "", $2); print $2 }' | sort -u > "$work/registered"
# "   DM        FCM         android.hardware.power.IPower/default (@7)"
$adb shell su root vintf | sed '/^======== Device HAL Manifest/,$d' | grep -E '\.I[A-Za-z0-9_]+/[^ ]+ \(' > "$work/vintf"
grep -E '^ +DM ' "$work/vintf" | sed -E 's/^.* ([^ ]+) \(.*/\1/' | sort -u > "$work/declared"
sed -E 's/\.I[A-Za-z0-9_]+\/.*//' "$work/declared" | sort -u > "$work/here"
grep ' FCM ' "$work/vintf" | sed -E 's/^.* ([^ ]+) \(.*/\1/; s/\.I[A-Za-z0-9_]+\/.*//' |
    grep '^android\.hardware\.' | sort -u > "$work/known"

echo "declared     $(wc -l < "$work/declared") instances of $(wc -l < "$work/here") packages"
echo "registered   $(comm -12 "$work/declared" "$work/registered" | wc -l)"
comm -23 "$work/declared" "$work/registered" | sed 's/^/  not there  /'
absent=$(comm -23 "$work/known" "$work/here" | sed 's/^android\.hardware\.//')
echo "not declared $(wc -w <<< "$absent") packages of the matrix: $(echo $absent)"
