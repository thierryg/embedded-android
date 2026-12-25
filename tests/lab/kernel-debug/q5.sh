#!/bin/bash
# q5.sh - search AOSP for EROFS compression options, fstab files and zoned storage support
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
cat device/google/cuttlefish/shared/erofs_compress_hints.txt | head; grep -rn "erofs" build/make/core/Makefile | grep -iE "comp|pcluster|share" | head -8
sed -n 1,60p device/google/cuttlefish/shared/config/fstab* 2>/dev/null | head -5; ls device/google/cuttlefish/shared/config | tr '\n' ' '; ls device/google/cuttlefish/shared/config/ | grep fstab
grep -rn "zoned\|device_aliasing\|fscompress\|DYNAMIC_AVAIL\|get_zoned" system/core/fs_mgr/*.cpp system/core/fs_mgr/libfstab/*.cpp system/vold/model/*.cpp system/vold/fs/*.cpp 2>/dev/null | cut -c1-150 | head -24
ls system/fs system/extras | tr '\n' ' '
