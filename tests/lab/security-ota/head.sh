#!/bin/bash
# head.sh - first bytes of the real full package, analyzed with the example
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
: "${REPO:?}" "${AA_WORK:?}"
G=$AA_WORK/g44
P=$REPO/examples/44-payload
U=https://ci.android.com/builds/submitted/17174557/aosp_cf_x86_64_only_phone-userdebug/latest/raw/aosp_cf_x86_64_only_phone-ota-17174557.zip
[ -s $G/ota-head.bin ] || curl -sSfL -r 0-8388607 -o $G/ota-head.bin $U
time $P/payload.py info $G/ota-head.bin > $G/full-info.txt
time $P/payload.sh info $G/ota-head.bin > $G/full-info-sh.txt
cmp $G/full-info.txt $G/full-info-sh.txt && echo SAME
cat $G/full-info.txt
find $G/ota -type f 2>/dev/null | while read -r f; do echo "== $f"; done
cat $G/ota/META-INF/com/android/metadata $G/ota/payload_properties.txt
find $G/tf -maxdepth 2 | head -40; tail -4 $G/fetch.log
