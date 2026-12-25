#!/bin/bash
# second display, users, and a device without its interface
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; P=$REPO
export AA_WORK=$S/w
cd $P/examples/31-kiosk && . ../lib.sh
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
cvd=../cuttlefish/cvd.sh
trap '$cvd stop >/dev/null' EXIT
reboot_device() {
    adb reboot; sleep 5
    for _ in $(seq 180); do [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 1; done
    adb root >/dev/null; sleep 2
}
measure() {
    sleep 60
    sh_user "service list | head -1; ps -A | grep -vc '\]\$'; free -m | head -2; dumpsys meminfo | grep -E 'Total RAM|Free RAM|Used RAM'; dumpsys meminfo | grep -A12 'Total PSS by process'; dumpsys -l | wc -l"
}
$cvd start || exit 1; adb root; sleep 2
echo "=== second display"
sh_user "settings put global overlay_display_devices 480x320/120; sleep 3; dumpsys display | grep -E 'mDisplayId=|DisplayDeviceInfo' | cut -c1-140; dumpsys SurfaceFlinger --display-id; am start --display 2 com.android.settings; sleep 3; sleep 2; dumpsys activity activities | grep -E '^Display|topResumed'; dumpsys window displays | grep -E 'Display: mDisplayId|init=' ; cmd display 2>&1 | head -30"
adb exec-out screencap -p > $S/e/disp0.png
sh_user "settings delete global overlay_display_devices; cmd window shell 2>&1 | head -40; cmd window tracing 2>&1 | head"
echo "=== users"
sh_user "pm create-user visitor; am switch-user 10; sleep 8; am get-current-user; ps -A -o USER,NAME | grep u10_ | wc -l; ls /data/user; pm remove-user 10; am switch-user 0; sleep 6; pm list users"
echo "=== baseline"
reboot_device; measure
echo "=== no interface"
sh_user "pm disable com.android.launcher3; pm disable com.android.systemui; pm disable com.android.inputmethod.latin; pm list packages -d"
reboot_device; measure
sh_user "logcat -d -b crash | head -20; dumpsys window | grep -iE 'mKeyguard|showing' | head; dumpsys activity activities | grep -E topResumed; getprop init.svc.bootanim; logcat -d | grep -iE 'keyguard|systemui' | head -20; am start -W -a android.settings.SETTINGS; sleep 2"
adb exec-out screencap -p > $S/e/noui.png
echo "=== stop surfaceflinger"
sh_user "dumpsys SurfaceFlinger | head -5; getprop | grep -E 'ro.surface_flinger' "
echo "=== product check"
$cvd stop >/dev/null
OPAL_LOCKED=1 $P/examples/31-product/check-product.sh > $S/e/check-product2.log 2>&1
tail -1 $S/e/check-product2.log
echo "=== end"
