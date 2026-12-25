#!/bin/bash
# pol.sh - copy the policy of the device
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
: "${REPO:?}" "${AA_WORK:?}"

C=$REPO/examples/cuttlefish/cvd.sh
$C sh 'ls -l /system/etc/selinux /system_ext/etc/selinux /product/etc/selinux /vendor/etc/selinux /odm/etc/selinux /system/etc/selinux/mapping /sys/fs/selinux 2>/dev/null; getenforce; cat /sys/fs/selinux/policyvers; ls /sys/fs/selinux/class | wc -l; cat /vendor/etc/selinux/plat_sepolicy_vers.txt; getprop | grep -i sepol; dmesg | grep -i selinux | head -20; sesearch 2>&1 | head -1; which sepolicy-analyze'
