#!/bin/bash
# st.sh - survey storage: df, mounts, volumes, vold processes, fstab, properties and permissions
echo "== df"; df -h | grep -vE "apex|tmpfs" | cut -c1-120
echo "== mounts"; grep -E " (/data|/storage|/mnt|/metadata|/sdcard)" /proc/mounts | grep -vE "/data/user|/data_mirror" | cut -c1-260
echo "== sm"; sm list-volumes all; sm list-disks; sm help 2>&1 | head -50
echo "== vdc"; ps -A -o USER,PID,PPID,NAME | grep -E " (vold|storaged|fuse|fsck)|media.module|externalstorage"
echo "== fstab"; cat /vendor/etc/fstab.* 2>/dev/null | grep -vE "^#|^$" | cut -c1-260 | head -40
echo "== props"; getprop | grep -iE "fuse|sdcard|quota|vold|storage|ro.crypto|f2fs|checkpoint" | cut -c1-120
echo "== quota"; ls -ld /data/media /data/media/0 /data/media/0/DCIM /mnt/user/0/emulated/0 /storage/emulated/0/DCIM; ls -l /sdcard /storage
