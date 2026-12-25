#!/bin/bash
# q9.sh - read Android kernel changes to FUSE, incfs, f2fs, netfilter, USB, binder and SELinux
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
H=$LAB/w/h; F=$H/ackdiff/files; D=$H/dd.sh; A=$H/../aosp
echo "== fuse Kconfig"; grep -A12 "config FUSE_BPF" $F/fs/fuse/Kconfig; echo "== fuse uapi"; $D include/uapi/linux/fuse.h 60 "^\+" | head -40
echo "== incfs Kconfig"; sed -n 1,30p $F/fs/incfs/Kconfig
echo "== f2fs"; $D fs/f2fs/f2fs.h 60 "^\+.*(ANDROID|define)" | head -14
echo "== idletimer"; $D net/netfilter/xt_IDLETIMER.c 40 "^\+.*(uid|netlink|kobject|uevent)" | head -14
echo "== f_acc"; sed -n 1,12p $F/drivers/usb/gadget/function/android_f_accessory.c | head -14; grep -n "f_accessory\|USB_CONFIGFS_F_ACC" -r $F/drivers/usb/gadget/Kconfig | head -4
echo "== binder.c"; $D drivers/android/binder.c 400 "^\+.*(ANDROID|trace_android|static|define)" | cut -c1-100 | head -30
echo "== uapi binder"; $D include/uapi/linux/android/binder.h 40 "^\+"
echo "== selinux"; ls $F/security 2>/dev/null; $D security/selinux/hooks.c 30 "^\+" | head -20
