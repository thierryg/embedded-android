#!/bin/bash
# try3.sh - check binder, SELinux, VINTF and fstab diagnostic commands, then search related AOSP sources
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
. $LAB/tmpI/env
t() { echo "--- $*"; timeout 25 bash $C sh "$*" </dev/null 2>&1 | grep -v "^\s*$" | head -${N:-3} | cut -c1-170; }
t 'service call activity 1598968902 | head -4'
t 'dumpsys --stability SurfaceFlinger activity; dumpsys --stability android.hardware.light.ILights/default; dumpsys --pid activity'
t 'ls /dev/binderfs/binder_logs'
t 'which vintf atrace; vintf 2>&1 | head -5'
t 'atrace --list_categories | grep -iE "binder|aidl"'
t 'logcat -b events -d | grep avc | head -2'
t 'logcat -d -b all | grep "SELinux" | head -2'
t 'ls /vendor/etc/vintf/manifest | head -3; ls /system/etc/vintf'
t 'getprop | grep -E "svc_debug_pid.logd|boottime.logd\]|init.svc.logd\]"; getprop -T ro.build.type'
t 'ls /vendor/etc/fstab* /system/etc/ueventd.rc /vendor/etc/ueventd.rc; grep -v "^#" /vendor/etc/fstab.cf.* | head -3'
t 'service check android.hardware.light.ILights/default'
t 'getprop ro.boot.selinux; ls /system/bin | grep -iE "propd|sysprop"'
grep -rnE "^check-vintf-all|check-vintf-all" $S/w/aosp/build/make/core/*.mk $S/w/aosp/build/make/core/Makefile | head -3
sed -n '/usage/,/^}/p' $S/w/aosp/system/sepolicy/tools/checkfc.c | head -30
grep -n '"modprobe\|modprobe' $S/w/aosp/system/core/init/builtins.cpp | head -3
grep -n "p FILE\|--" $S/w/aosp/system/core/init/host_init_verifier.cpp | head
grep -rn "enum BinderStability\|checkapi" $S/w/aosp/system/tools/aidl/options.cpp | head -5
