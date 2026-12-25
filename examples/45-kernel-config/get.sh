#!/bin/bash
# get.sh - fetch the requirements of Android for some kernels: kernel/configs of AOSP.
#
# Usage: get.sh      three directories of kernel/configs go to bin/configs
# The letter is the release (s = 12, t = 13, u = 14, v = 15, b = 16, c = 17), then the kernel.
set -euo pipefail
cd "$(dirname "$0")"
REV=0fa04baabcdbb9583a8441936679932a81b325de      # kernel/configs in the build of the book
url=https://android.googlesource.com/kernel/configs/+
for dir in t/android-5.10 b/android-6.12 c/android-6.18; do
    mkdir -p "bin/configs/$dir"
    for file in android-base.config android-base-conditional.xml; do
        [ -e "bin/configs/$dir/$file" ] && continue
        for wait in 5 20 60 0; do
            curl -fsSL "$url/$REV/$dir/$file?format=TEXT" | base64 -d > "bin/configs/$file.part" && break
            sleep $wait
        done
        mv "bin/configs/$file.part" "bin/configs/$dir/$file"
    done
done
