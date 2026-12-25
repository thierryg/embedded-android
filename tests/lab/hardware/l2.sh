#!/bin/bash
# l2.sh - investigate a leftover loop device: modules, disks, mounts, kernel messages and file inode
grep -h -E "dummy_hcd" /vendor/lib/modules/modules.load /vendor_dlkm/lib/modules/modules.load /vendor/etc/init/hw/*.rc 2>/dev/null
grep -c . /proc/modules
sm list-disks
losetup /dev/block/loop75
ls -l /data/misc/vold
grep loop75 /proc/mounts /proc/partitions
dmesg | grep -iE "loop75" | tail -3
find /data -xdev -inum 5377 2>/dev/null
