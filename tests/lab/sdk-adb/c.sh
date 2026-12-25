#!/bin/bash
# c.sh - print the Soong SDK library code and search for API update and check targets
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
sed -n 330,560p build/soong/java/sdk_library.go
echo ======; grep -n "update-api\|current-api\|checkapi\|update-current" -r build/soong/java build/soong/android build/soong/ui frameworks/base/api build/make/core --include=*.go --include=*.mk --include=*.bp | cut -c1-200 | head -60
