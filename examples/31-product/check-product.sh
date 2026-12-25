#!/bin/bash
# check-product.sh - turn a virtual device into the opal product, by changing its partitions.
#
# Usage: check-product.sh [--keep]     about 4 minutes; --keep leaves the device running
#
# It starts the second virtual device (CVD_NUM=2), always a new one, and works on it alone. In a
# build, aosp/vendor/example/opal/product/opal_product.mk installs the same files.
cd "$(dirname "$0")" && . ../lib.sh
if [ -z "${OPAL_LOCKED:-}" ]; then
    OPAL_LOCKED=1 exec flock "$AA_WORK/cvd2.lock" "$PWD/check-product.sh" "$@"
fi
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
cvd=../cuttlefish/cvd.sh
kiosk=org.example.opal.kiosk
[ "${1:-}" = --keep ] || trap '$cvd stop >/dev/null' EXIT

# reboot_device: restart Android and wait for the end of the boot, as root
reboot_device() {
    adb reboot
    sleep 5
    for _ in $(seq 180); do
        [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break
        sleep 1
    done
    adb root >/dev/null; sleep 2
}
# put FILE DIRECTORY: copy a file to a system partition
put() {
    mkdir -p "$AA_WORK/cvd/push"
    cp "$1" "$AA_WORK/cvd/push/"
    sh_user "mkdir -p $2"
    adb push "push/$(basename "$1")" "$2/$(basename "$1")" >/dev/null 2>&1
    sh_user "chmod 644 $2/$(basename "$1")"
}

# expect_not LABEL REGEX TEXT: ok when TEXT does not match
expect_not() { if grep -Eq "$2" <<<"$3"; then ko "$1"; else ok "$1"; fi; }

echo "1. a new device, with writable partitions (overlayfs)"
$cvd start || exit 1
adb root >/dev/null; sleep 2
expect "before: no Doze" "^0$" "$(sh_user dumpsys deviceidle enabled deep)"
expect "before: printing" ": found" "$(sh_user service check print)"
adb disable-verity >/dev/null 2>&1
reboot_device
expect "the partitions are writable" "Remount succeeded" "$(adb remount 2>&1)"

echo "2. the files of the product"
put bin/OpalFrameworkOverlay.apk /product/overlay
put bin/OpalSettingsOverlay.apk /product/overlay
put ../31-kiosk/bin/opalkiosk.apk /product/app/OpalKiosk
put ../31-bootanimation/bin/bootanimation.zip /product/media
for directory in permissions sysconfig default-permissions; do
    put product/etc/$directory/opal-product.xml /product/etc/$directory
done
sh_user "echo ro.product.locale=fr-FR >> /product/etc/build.prop"
reboot_device
# Read now: the buffer has 256 KiB, and a debuggable build ignores persist.logd.size.
animation=$(sh_user "logcat -d -s BootAnimation")

echo "3. the overlays"
expect "Doze is enabled" "^1$" "$(sh_user dumpsys deviceidle enabled deep)"
expect "no wallpaper service" "wallpaper: not found" "$(sh_user service check wallpaper)"
expect "the overlay cannot be disabled" "mIsMutable\.+: false" \
    "$(sh_user "cmd overlay dump org.example.opal.product.framework")"
expect "value and origin of a resource" "^0$" \
    "$(sh_user "cmd overlay lookup android android:integer/config_longPressOnPowerBehavior")"

echo "4. the features"
features=$(sh_user pm list features)
expect "a new one" "feature:org.example.opal.kiosk" "$features"
expect_not "one removed" "android.software.print" "$features"
for service in print backup appwidget; do
    expect "the service $service did not start" "not found" "$(sh_user "service check $service")"
done
expect "no error at the start of system_server" "^$" \
    "$(sh_user 'logcat -d -b crash | grep -m3 "FATAL EXCEPTION IN SYSTEM"')"

echo "5. locale, boot animation, exemption"
expect "the language of the product" "fr-FR" "$(sh_user 'getprop ro.product.locale; am get-config | head -1')"
expect "our boot animation" "/product/media/bootanimation.zip( is loaded|/part[01],)" "$animation"
expect "the kiosk ignores Doze" "$kiosk" "$(sh_user "cmd deviceidle whitelist")"

echo "6. a new user: default permissions and settings"
user=$(sh_user pm create-user opal | grep -oE "[0-9]+$"); echo "user $user"
sh_user "am start-user -w $user" >/dev/null; sleep 3
expect "the permission is granted, and fixed" "CAMERA: granted=true, flags=\[.*SYSTEM_FIXED" \
    "$(sh_user "dumpsys package $kiosk | sed -n '/User $user:/,\$p' | grep CAMERA")"
expect "the default of a setting" "^600000$" \
    "$(sh_user "settings get --user $user system screen_off_timeout")"
sh_user "pm remove-user $user" >/dev/null

echo "7. the kiosk"
expect "it becomes the owner" "Device owner set" "$(sh_user "dpm set-device-owner $kiosk/.Admin")"
state() { sh_user "dumpsys activity activities | grep -E 'topResumed'; dumpsys activity | grep mLockTaskModeState"; }
for _ in $(seq 10); do  # the application must first receive onEnabled(), and set its policy
    sh_user "input keyevent HOME"; sleep 3
    [[ $(state) != *LOCKED* ]] || break
done
expect "it is the home screen" "$kiosk/.KioskActivity" "$(state)"
expect "locked" "mLockTaskModeState=LOCKED" "$(state)"
expect "another application cannot start" "Activity not started" \
    "$(sh_user "am start -a android.settings.SETTINGS 2>&1")"
expect "restrictions" "no_factory_reset" "$(sh_user "dumpsys user")"
[ -z "${SHOT:-}" ] || adb exec-out screencap -p >"$SHOT"
reboot_device; sleep 5
expect "the kiosk comes back after a reboot" "mLockTaskModeState=LOCKED" "$(state)"
expect "and its owner can leave" "Admin removed" "$(sh_user "dpm remove-active-admin $kiosk/.Admin")"
finish
