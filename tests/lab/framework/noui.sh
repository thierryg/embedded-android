#!/bin/bash
# noui.sh - memory and processes of a device without launcher, SystemUI, and keyboard (chapter 31)
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; P=$REPO
export AA_WORK=$S/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
cd $P/examples/31-kiosk && . ../lib.sh
cvd=../cuttlefish/cvd.sh
trap '$cvd stop >/dev/null' EXIT
reboot_device() {
    adb reboot; sleep 5
    for _ in $(seq 180); do [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 1; done
    adb root >/dev/null; sleep 2
}
measure() {
    sleep 60
    sh_user "ps -A -o NAME | grep -cv '^\['; dumpsys meminfo | grep -E 'Used RAM|Free RAM'; dumpsys meminfo | grep -A9 'Total PSS by process'; dumpsys -l | wc -l; pidof com.android.systemui com.android.launcher3 com.android.inputmethod.latin"
}
$cvd start || exit 1; adb root; sleep 2
echo "=== baseline after a reboot"; reboot_device; measure
sh_user "pm disable com.android.launcher3; pm disable com.android.systemui; pm disable com.android.inputmethod.latin; sleep 20; sync"
echo "=== no interface"; reboot_device; measure
sh_user "pm list packages -d; dumpsys window | grep -E 'mCurrentFocus|isKeyguardShowing'; dumpsys activity activities | grep topResumed"
sh_user "logcat -d -b crash | head -30; logcat -d | grep -iE 'keyguard service|SystemUI|systemUiServiceComponent' | head -20; service check statusbar; uptime"
sh_user "am start -W -a android.settings.SETTINGS; sleep 4; dumpsys activity activities | grep topResumed; dumpsys window | grep mCurrentFocus"
adb exec-out screencap -p > $S/e/noui.png
sh_user "input keyevent HOME; sleep 2; dumpsys activity activities | grep topResumed; input keyevent VOLUME_UP; pidof system_server; cat /proc/uptime"
echo "=== product check"
$cvd stop >/dev/null
for try in 1 2; do
    OPAL_LOCKED=1 $P/examples/31-product/check-product.sh > $S/e/check-product3.log 2>&1
    grep -q "launch_cvd failed" $S/e/check-product3.log || break
    df -h / | tail -1; sleep 60
done
grep -E "^FAIL|passed, " $S/e/check-product3.log
echo "=== end"
