#!/system/bin/sh
# ns.sh - compare the storage mounts seen by SystemUI, MediaProvider and ExternalStorage processes
su shell content call --uri content://media --method scan_volume --arg external_primary >/dev/null 2>&1; sleep 2
sqlite3 /data/data/com.android.providers.media.module/databases/external.db "select _data from files where _data like '%/Download/%'"
P=$(pidof com.android.systemui); grep -E " /storage|sdcard" /proc/$P/mountinfo | cut -c1-140 | sed 's/57C9-B897/XXXX-XXXX/'
echo ---; P=$(pidof com.android.providers.media.module); grep -E " /storage| /mnt/user" /proc/$P/mountinfo | cut -c1-140| sed 's/57C9-B897/XXXX-XXXX/'
echo ---; P=$(pidof com.android.externalstorage); grep -E " /storage| /mnt/user" /proc/$P/mountinfo | cut -c1-140| sed 's/57C9-B897/XXXX-XXXX/'
ls -l /proc/$(pidof com.android.providers.media.module)/fd | grep -c fuse
ps -T -p $(pidof com.android.providers.media.module) | grep -i fuse | head -5
dumpsys jobscheduler | grep -iE "MountServiceIdler|SmartStorage" | head -5 | cut -c1-160
dumpsys devicestoragemonitor | head -20
quota 2>/dev/null; repquota 2>/dev/null | head
su shell appops get com.android.dialer | grep -i storage
cmd appops query-op MANAGE_EXTERNAL_STORAGE allow
