#!/bin/bash
# cow.sh - format of the COW files, cleanup action, ublk selection
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp/system
F=$(find fs/fs_mgr/libsnapshot/include -name cow_format.h); echo $F; sed -n '/kCowMagicNumber/,/^} __attr.*CowHeaderV3/p' $F | grep -vE '^$' | head -330
sed -n 1,200p fs/fs_mgr/libsnapshot/libsnapshot_cow/README.txt
grep -rn "ublk.enabled\|UblkEnabled\|disable_ublk" fs/fs_mgr/libsnapshot/*.cpp fs/fs_mgr/libsnapshot/*.h update_engine/aosp/*.cc core/init/*.cpp | cut -c1-190 | head -30
