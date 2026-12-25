#!/bin/bash
# test.sh - the kiosk application without the ownership: it must run, and say that it is not the
# owner. The complete test, with a locked device, is "make check-product" in ../31-product.
cd "$(dirname "$0")" && . ../lib.sh
need_device
app=org.example.opal.kiosk
trap 'sh_user "pm uninstall $app; rm -f $T/opalkiosk.apk" >/dev/null' EXIT

install_apk bin/opalkiosk.apk >/dev/null
expect "the package can become an administrator" "$app/.Admin" \
    "$(sh_user "cmd package query-receivers --brief -a android.app.action.DEVICE_ADMIN_ENABLED")"
expect "it is a candidate for the home screen" "$app/.KioskActivity" \
    "$(sh_user "cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.HOME")"
sh_user "logcat -c -b main; am start -W -n $app/.KioskActivity" >/dev/null; sleep 1
expect "it runs, but does not own the device" "resumed, owner false" "$(sh_user logcat -d -s OpalKiosk)"
expect "nothing is locked" "mLockTaskModeState=NONE" "$(sh_user "dumpsys activity | grep mLockTaskModeState")"
sh_user "am force-stop $app"
finish
