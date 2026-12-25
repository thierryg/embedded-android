#!/bin/bash
# v2.sh - check f2fs tools and the vivid virtual video driver: parameters, udev rules and users
which f2fs_io make_f2fs fsck.f2fs mke2fs losetup
f2fs_io 2>&1 | grep -A8 -i shutdown | head -14
v4l2-ctl -d /dev/video0 --info | grep -v "Bus info"
v4l2-ctl --help 2>&1 | head -12
lsmod | grep -iE "vivid|video|v4l" 
modinfo /vendor_dlkm/lib/modules/vivid.ko | grep -E "depends|parm" | cut -c1-150 | head -30
grep -E "video|media" /vendor/etc/ueventd.rc /system/etc/ueventd.rc
fuser /dev/video0
grep -n vivid /vendor_dlkm/lib/modules/modules.*  2>/dev/null | cut -c1-200 | head
