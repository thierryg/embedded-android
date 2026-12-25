#!/bin/bash
# q11.sh - read vendor hooks, KABI reserve macros, debug_kinfo, dm-bow and ublk users in sources
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
H=$LAB/w/h; F=$H/ackdiff/files; A=$H/../aosp
echo "== hooks.h"; sed -n '/define DECLARE_RESTRICTED_HOOK/,/^#endif/p' $F/include/trace/hooks/vendor_hooks.h | head -20
echo "== kabi"; grep -nE "^#define" $F/include/linux/android_kabi.h | head -30; grep -rnoE "ANDROID_KABI_RESERVE\([0-9]\)" $F $H/common --include='*.h' -h | wc -l; grep -rlE "ANDROID_KABI_RESERVE\(" $H/common/include --include='*.h' | wc -l; grep -rnE "ANDROID_KABI_USE" $H/common/include --include='*.h' | grep -v android_kabi.h | head -5 | cut -c1-200
grep -nE "^#define|^ \* " $F/include/linux/android_vendor.h | head -20
echo "== debug_kinfo"; sed -n '/^struct kernel_info/,/^}/p' $F/drivers/android/debug_kinfo.h | head -50
echo "== dm-bow head"; sed -n 1,40p $F/drivers/md/dm-bow.c | head -40; grep -n "BOW\|bow" -r $A/system/vold/*.cpp $A/system/fs/fs_mgr/*.cpp 2>/dev/null | head -8 | cut -c1-200
echo "== dm-user users"; grep -rln "dm-user\|dm_user" $A/system/fs 2>/dev/null | head -6
echo "== ublk"; grep -rln "ublk" $A/system/fs $A/system/update_engine 2>/dev/null | head -8
