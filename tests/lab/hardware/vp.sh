#!/system/bin/sh
# vp.sh - adopt a virtual disk as private storage, move an application there, then forget it
T=$(date '+%m-%d %H:%M:%S.000')
pm install -r /data/local/tmp/ethconf.apk
sm set-virtual-disk true; sleep 2
sm partition disk:7,600 private; echo part=$?; sleep 3; sm list-volumes all
grep expand /proc/mounts | cut -c1-200
U=$(sm list-volumes private | grep private:7 | cut -d' ' -f3)
ls /mnt/expand/$U; df -h /mnt/expand/$U | tail -1
/system/bin/sgdisk --print /dev/block/vold/disk:7,600 2>/dev/null | tail -4
dmctl list devices | grep -iE "private|7,"; dmctl table private:7,602 2>/dev/null | cut -c1-120
ls -l /data/misc/vold
pm path org.example.ethconf; pm move-package org.example.ethconf $U; pm path org.example.ethconf
dumpsys package org.example.ethconf | grep -E "volumeUuid|codePath"
pm move-package org.example.ethconf internal; pm path org.example.ethconf
pm uninstall org.example.ethconf
sm benchmark private:7,602 2>&1 | tail -3
sm set-virtual-disk false; sleep 2; sm list-volumes all
dumpsys mount | sed -n '/^Volumes:/,/^mUserS/p' | grep -A4 -iE "VolumeRecord" | head
sm forget $U; echo forget=$?
sleep 1; ls -lR /data/misc/vold; sm list-disks; sm list-volumes all; pm list volumes 2>/dev/null
logcat -d -T "$T" | grep -E " vold *:" | grep -E "sgdisk|--new|--typecode|--zap|dm-crypt|cryptsetup|make_f2fs|default-key|Generat|key" | cut -c1-160 | head -40
