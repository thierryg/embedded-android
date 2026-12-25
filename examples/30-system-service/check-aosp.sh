#!/bin/bash
# check-aosp.sh - check, without building Android, what aosp/ contains.
#
# Usage: check-aosp.sh [TREE]     TREE: a checkout of AOSP, Android 17 QPR2 (default: $AA_WORK/aosp)
#
# It verifies that the two patches still apply, and that the interface that they add compiles.
cd "$(dirname "$0")" && . ../lib.sh
tree=${1:-$AA_WORK/aosp}
for file in frameworks/base/core/java/android/content/Context.java system/sepolicy/private/service.te; do
    [ -f "$tree/$file" ] || { echo "30-system-service: SKIP, $tree does not contain $file"; exit 0; }
done
for pair in frameworks/base:0001-opal-framework system/sepolicy:0002-opal-sepolicy; do
    patch=aosp/${pair#*:}.patch
    if out=$(patch -p1 --force --dry-run -d "$tree/${pair%:*}" <"$patch" 2>&1); then
        ok "$patch applies to ${pair%:*} ($(grep -c '^checking' <<<"$out") files)"
    else
        ko "$patch: $out"
    fi
done
work=$(mktemp -d)
# The new files only: in a directory without the others, patch skips those that it must modify.
patch -p1 --force -d "$work" <aosp/0001-opal-framework.patch >/dev/null 2>&1
out=$("$AA_WORK/tools/bin/aidl" --lang=java --min_sdk_version=35 -I "$work/core/java" -o "$work" \
    "$work/core/java/android/opal/IOpalManager.aidl" 2>&1 && cat "$work/android/opal/IOpalManager.java")
expect "aidl generates the check of the permission" \
    "enforcePermission\(android.Manifest.permission.CONTROL_OPAL" "$out"
finish
