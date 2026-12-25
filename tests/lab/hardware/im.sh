#!/system/bin/sh
# im.sh - run idle maintenance, then print f2fs segments, storage services and persistent data block
T=$(date '+%m-%d %H:%M:%S.000')
time su shell sm idle-maint run
cat /sys/fs/f2fs/dm-17/dirty_segments /sys/fs/f2fs/dm-17/free_segments
logcat -d -T "$T" | grep -iE " vold" | cut -c1-160 | head -20
service list | grep -E "persistent_data|storagestats|mount"; ls -l /dev/block/by-name | grep -iE "frp|persist|misc|metadata" | cut -c40-140; getprop ro.frp.pst
dumpsys persistent_data_block | head -8
dumpsys storaged | wc -l; su shell dumpsys diskstats | grep -vE "Package|Cache Sizes|App|\[" | head -20
su shell dumpsys mount | sed -n '1,20p' | cut -c1-140 | sed 's/57C9-B897/XXXX-XXXX/'
