#!/bin/bash
# ex.sh - check how installation reacts to two APK variants, named nopage and deflated
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/04b-apk-inspect; . ../lib.sh; need_device
for f in nopage deflated; do echo "$f: $(install_apk $AA_WORK/K/ex/$f.apk | cut -c1-250)"; sh_user "pm uninstall org.example.sample" >/dev/null; done; sh_user "rm -f $T/nopage.apk $T/deflated.apk"
