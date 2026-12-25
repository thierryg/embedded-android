#!/bin/bash
# t.sh - install a small test APK, start its activity, read its logcat lines, then uninstall it
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
. $REPO/examples/lib.sh
install_apk $LAB/w/t1/bin/t1.apk; sh_user am start -W -n org.example.t1/org.example.A; adb logcat -d -s T1:I | tail -2; sh_user pm uninstall org.example.t1
