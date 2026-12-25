#!/bin/bash
# q6.sh - read how vold formats f2fs, and the userdata entry of the Cuttlefish fstab
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
sed -n 100,215p system/vold/fs/F2fs.cpp
grep -rn "zoned\|device_alias" system/fs/fs_mgr/libfstab/*.cpp system/fs/fs_mgr/*.cpp | cut -c1-140 | head -16
grep -n "userdata" device/google/cuttlefish/shared/config/fstab.in; cat device/google/cuttlefish/shared/config/sed.f2fs | cut -c1-300
