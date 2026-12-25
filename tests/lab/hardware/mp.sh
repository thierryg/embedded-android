#!/system/bin/sh
# mp.sh - check which owner MediaStore records for files created by root and by shell
echo x > /sdcard/Download/root.txt
su shell sh -c 'echo x > /sdcard/Download/shell.txt'
sleep 1
content query --uri content://media/external/file --projection _id:_data:owner_package_name --where "_data like '%/Download/%.txt'"
rm /sdcard/Download/root.txt; su shell rm /sdcard/Download/shell.txt
sleep 1
content query --uri content://media/external/file --projection _id:_data:owner_package_name --where "_data like '%/Download/%.txt'"
lsattr -pd /data/media/0/Download /data/media/0/Android/data /data/media/0/Android/data/* /data/data/com.android.dialer 2>&1 | head
su shell cmd device_config list storage_native_boot | head
dumpsys diskstats | head -12
ls /data/data/com.android.providers.media.module/databases
