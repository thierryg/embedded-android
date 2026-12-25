#!/bin/bash
# more3.sh - check GKI hardening options, LSM structures, process limits and freezer timeout values
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/N
curl -s -m 30 -o k2/security.h https://raw.githubusercontent.com/aosp-mirror/kernel_common/android17-6.18/include/linux/security.h; grep -n "^struct lsm_prop " -A7 k2/security.h; curl -s -m 30 https://raw.githubusercontent.com/aosp-mirror/kernel_common/android17-6.18/include/linux/lsm/apparmor.h | tail -12
grep -nE "INIT_ON|KFENCE|SLAB_|HARDENED|LIST_|RANDOM|MODPROBE|HIBERNATION|HW_BREAK|USERFAULT|IO_URING|DEVMEM|SECCOMP|DEBUG_INFO_BTF|UID_|BUG_ON|ZERO_CALL|RODATA|SHUFFLE|BTI|MODULE_SIG" k/arch/arm64/configs/gki_defconfig
grep -n "DEFAULT_FREEZER_DEBOUNCE_TIMEOUT\|DEFAULT_MAX_PHANTOM" -r ../w/aosp/frameworks/base/services/core/java/com/android/server/am/ | head -5
grep -nE "op=|policy_name|DEFAULT" web/ipe.rst | head -24
C=$REPO/examples/cuttlefish/cvd.sh; export AA_WORK=$LAB/w
$C sh 'p=$(pidof com.android.launcher3 | cut -d" " -f1); [ -n "$p" ] || p=$(ls -d /sys/fs/cgroup/apps/uid_*/pid_* | head -1 | sed s/.*pid_//); grep -E "processes|open files|address" /proc/$p/limits; cat /proc/$p/cgroup; cat /proc/sys/kernel/pid_max; ls /sys/fs/cgroup/apps/uid_10084/; cat /sys/kernel/btf/vmlinux | wc -c; grep -h "" /sys/kernel/security/lockdown 2>&1'
grep -n "user_ns\|USER_NS" $REPO/book/chapters/40-security.md | head; sed -n '/sec-security-seccomp/,/^## /p' $REPO/book/chapters/40-security.md | head -70
