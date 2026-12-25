#!/bin/bash
# a.sh - search the AOSP tree for SDK repository and add-on rules, and print the sample device
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
grep -rnE "sdk_repo|sdk_addon|sdk-repo|sdk_addon|PRODUCT_SDK" build development device/sample sdk packages/modules/common tools/mainline device/google/cuttlefish device/generic/goldfish 2>/dev/null | grep -v _test.go | cut -c1-200 | head -80
echo; cat sdk/files/README_add-ons.txt; ls -R device/sample | head -80; cat device/sample/README* | head -150
