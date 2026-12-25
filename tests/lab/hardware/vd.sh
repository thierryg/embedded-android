#!/system/bin/sh
# vd.sh - create a virtual disk, format it as public volume, and follow vold with sm
echo "== checkpoint"; sm supports-checkpoint; vdc checkpoint needsCheckpoint; echo needs=$?; vdc checkpoint supportsFileCheckpoint; echo file=$?; vdc checkpoint supportsBlockCheckpoint; echo block=$?
cat /sys/fs/fuse/features/*; ls /sys/fs/fuse/features
logcat -d | grep -iE "fuse" | grep -viE "adbd|avc" | cut -c1-200 | head -20
getprop persist.sys.virtual_disk; ls -ls /data/misc/vold/
T=$(date '+%m-%d %H:%M:%S.000')
sm set-virtual-disk true; sleep 2; sm list-disks; sm list-disks adoptable; ls -ls /data/misc/vold/
D=$(sm list-disks | grep disk:7); echo "D=$D"
sm partition $D public; sleep 3; sm list-volumes all
losetup -a 2>/dev/null | cut -c1-120
ls -l /dev/block/vold/; grep "vold/public:7" /proc/mounts | cut -c1-200
V=$(sm list-volumes public | grep public:7 | cut -d' ' -f1); echo V=$V
U=$(sm list-volumes public | grep public:7 | cut -d' ' -f3)
echo hello > /storage/$U/hello.txt; ls -l /storage/$U/ /mnt/media_rw/$U/
sm unmount $V; sm list-volumes public
sm mount $V; sm list-volumes public
logcat -d -T "$T" | grep -E " vold|StorageManagerService" | cut -c1-220 | head -60
sm set-virtual-disk false; sleep 2; sm list-disks; sm list-volumes all; ls -ls /data/misc/vold/
dumpsys mount | sed -n '/VolumeRecords/,/^$/p' | cut -c1-200 | head -40
