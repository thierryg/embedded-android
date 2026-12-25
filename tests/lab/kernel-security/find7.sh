#!/bin/bash
# find7.sh - read the kernel LSM hooks for file open, the SELinux checks and the AVC sizes
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
K=$LAB/N/k
cd $K
echo "== open path hooks"; grep -nE "security_" fs/open.c fs/namei.c | head -60
echo "== capability call_int_hook"; grep -n "define call_int_hook" -A25 security/security.c | head -60
grep -n "^int security_file_open" -B22 -A6 security/security.c
echo "== selinux open"; grep -n "^static int selinux_file_open" -A32 security/selinux/hooks.c; grep -n "^static int selinux_inode_permission" -A70 security/selinux/hooks.c
echo "== avc sizes"; grep -nE "define AVC_|avc_cache_threshold" security/selinux/avc.c
grep -n "LSM_ORDER_\|DEFINE_LSM\|DEFINE_EARLY_LSM" -r security kernel/bpf
