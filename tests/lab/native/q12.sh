#!/bin/bash
# q12.sh - inspect device-mapper, mount namespaces, init threads, SELinux policy and mounts on the device
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/10-hello; . ../lib.sh
sh_root 'dmctl list devices | head -30; echo; dmctl table system_a; dmctl table system-verity | cut -c1-200; ls -l /dev/block/mapper/by-uuid 2>/dev/null | head -3; losetup -a | wc -l'
echo ---; sh_root 'for p in 1 $(pidof ueventd) $(pidof vold) $(pidof logd) $(pidof apexd) $(pidof zygote64) $(pidof servicemanager) $(pidof keystore2); do echo "$p $(readlink /proc/$p/ns/mnt) $(tr "\0" " " </proc/$p/cmdline | cut -c1-50) $(cat /proc/$p/attr/current)"; done'
echo ---; sh_root 'ps -A -o PID,PPID,LABEL,ARGS | grep -E "init|ueventd" | head; ls -l /proc/1/fd | cut -c1-140; ls /proc/1/task | wc -l; for t in /proc/1/task/*; do cat $t/comm; done'
echo ---; sh_root 'ls -l /system/etc/selinux /vendor/etc/selinux | cut -c1-120; ls -l /sys/fs/selinux/policy; cat /sys/fs/selinux/enforce /sys/fs/selinux/policyvers; cat /vendor/etc/selinux/precompiled_sepolicy.plat_sepolicy_and_mapping.sha256 /system/etc/selinux/plat_sepolicy_and_mapping.sha256'
echo ---; sh_root 'mount | grep -E " / | /system|/vendor|/product|/odm|/metadata|/data |/apex |/linkerconfig|/mnt |bootstrap" | cut -c1-150; grep -c . /proc/1/mounts'
echo ---; sh_root 'ls -l /system/bin/init /init; ls /dev/__properties__ | head -4; cat /vendor/etc/fstab.cf.f2fs.hctr2 | cut -c1-200; ls /first_stage_ramdisk 2>&1 | head -3'
