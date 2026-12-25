#!/bin/bash
# rot.sh - check whether an APK with a rotated signing key installs as update, and back again
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/04b-apk-inspect; . ../lib.sh; need_device; W=$AA_WORK/K
p=$(LD_LIBRARY_PATH=$AA_WORK/tools/lib64 $AA_WORK/tools/bin/aapt2 dump packagename $W/k0.apk); echo $p
for f in k0 rotated k0; do echo "$f: $(install_apk $W/$f.apk 2>&1 | cut -c1-200)"; done
sh_user "pm uninstall $p; rm -f $T/k0.apk $T/rotated.apk"
