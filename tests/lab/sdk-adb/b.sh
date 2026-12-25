#!/bin/bash
# b.sh - search the AOSP build system for SDK add-on rules and print the sample add-on files
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
ls build/make/core/tasks build/make/core/tasks/tools
grep -rn "SDK_ADDON\|sdk-addon\|sdk_addon" build development device/sample | grep -v "^build/make/core/product" | cut -c1-180
echo ---; cat device/sample/products/*.mk; ls -R device/sample/sdk_addon device/sample/frameworks; cat device/sample/frameworks/PlatformLibrary/Android.bp; cat device/sample/sdk_addon/* 2>/dev/null | head -60
