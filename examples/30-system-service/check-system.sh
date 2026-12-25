#!/bin/bash
# check-system.sh - run the opal service inside system_server, without building Android.
#
# Usage: check-system.sh [--keep]      about 3 minutes; --keep leaves the device running
#
# It needs a userdebug device whose partitions can be modified, so it starts the second virtual
# device (CVD_NUM=2), always a new one, and works on it alone. What a product does in its
# makefiles is done here with "adb remount" and files:
#   the class path of system_server    PRODUCT_SYSTEM_SERVER_JARS       (classpath.sh)
#   the class to start                 an overlay of the framework
#   the policy                         SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS (etc/opal_sepolicy.cil)
cd "$(dirname "$0")" && . ../lib.sh
if [ -z "${OPAL_LOCKED:-}" ]; then
    OPAL_LOCKED=1 exec flock "$AA_WORK/cvd2.lock" "$PWD/check-system.sh" "$@"
fi
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
cvd=../cuttlefish/cvd.sh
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

echo "1. a new device, with writable system partitions (overlayfs)"
$cvd start || exit 1
adb root >/dev/null; sleep 2
adb disable-verity >/dev/null 2>&1
reboot_device
expect "the partitions are writable" "Remount succeeded" "$(adb remount 2>&1)"

echo "2. the files"
adb exec-out cat /system/etc/classpaths/systemserverclasspath.pb > bin/before.pb
./classpath.sh bin/before.pb 2 /system_ext/framework/opal-service.jar > bin/systemserverclasspath.pb
put bin/systemserverclasspath.pb /system/etc/classpaths
put bin/opal-service.jar /system_ext/framework
put bin/org.example.opal.jar /system_ext/framework
put bin/libopal_service_jni.so /system_ext/lib64
put etc/org.example.opal.xml /system_ext/etc/permissions
put bin/OpalResources.apk /system_ext/priv-app/OpalResources
put bin/OpalDemo.apk /system_ext/priv-app/OpalDemo
put bin/OpalOverlay.apk /product/overlay
put etc/opal_sepolicy.cil /data/local/tmp
# The hash differs from the one of the precompiled policy, so init compiles the policy again.
sh_user "cd /system_ext/etc/selinux
    cat /data/local/tmp/opal_sepolicy.cil >> system_ext_sepolicy.cil
    echo 'opal u:object_r:opal_service:s0' >> system_ext_service_contexts
    echo modified > system_ext_sepolicy_and_mapping.sha256"
reboot_device

echo "3. the service"
expect "SELinux is enforcing" "Enforcing" "$(sh_user getenforce)"
expect "the class path has the jar" "/system_ext/framework/opal-service.jar" \
    "$(sh_user 'cat /data/system/environ/classpath')"
expect "system_server started the class" "Starting org.example.opal.server.OpalService" \
    "$(sh_user 'logcat -d -s SystemServiceManager:I')"
expect "the service is registered" "opal: found" "$(sh_user service check opal)"
expect "it lives in system_server" "^$(sh_user pidof system_server)$" "$(sh_user dumpsys --pid opal)"
expect "the native library is loaded" "/system_ext/lib64/libopal_service_jni.so" \
    "$(sh_user 'cat /proc/$(pidof system_server)/maps')"

echo "4. the application, then a caller without the permission"
sh_user am start -W -n org.example.opal.demo/.OpalDemoActivity --ei level 77 >/dev/null; sleep 2
log=$(sh_user logcat -d -s OpalDemo)
expect "the application reads the level" "OpalDemo: level 50" "$log"
expect "it changes the level" "OpalDemo: now 77" "$log"
expect "it receives the event" "OpalDemo: event 77" "$log"
dump=$(sh_user dumpsys opal); echo "$dump"
expect "dumpsys names the caller" "50 -> 77 by uid 10[0-9]+" "$dump"
adb unroot >/dev/null; sleep 3
expect "the shell may read" "^77$" "$(sh_user cmd opal get)"
expect "the shell may not write" "has org.example.opal.permission.CONTROL" "$(sh_user cmd opal set 5)"

echo "5. the level survives a reboot"
reboot_device
expect "restored from the settings" "level=77" "$(sh_user dumpsys opal)"
finish
