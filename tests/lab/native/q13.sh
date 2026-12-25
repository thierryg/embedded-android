#!/bin/bash
# q13.sh - check ODM SELinux policy, apexd properties, APEX metadata, device-mapper and loop devices
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/10-hello; . ../lib.sh
sh_root 'ls -l /odm/etc/selinux; head -c 80 /odm/etc/selinux/precompiled_sepolicy.plat_sepolicy_and_mapping.sha256; getprop | grep -iE "apexd|mount.*data|two_mount"; ls /metadata /metadata/apex 2>&1 | head -30; dmctl list devices | grep -i apex | head; mount | grep -c "/apex/"; losetup -a | head -5'
