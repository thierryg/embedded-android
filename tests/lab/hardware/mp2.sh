#!/system/bin/sh
# mp2.sh - compare MediaStore database rows with file ownership, project quota attributes and FUSE state
echo x > /sdcard/Download/root.txt
su shell sh -c 'echo x > /sdcard/Download/shell.txt'
ls -l /data/media/0/Download
sqlite3 /data/data/com.android.providers.media.module/databases/external.db "select _id,_data,owner_package_name,media_type from files where _data like '%/Download/%'"
su shell content query --uri content://media/external/file --projection _id:_data:owner_package_name --where "_display_name=\'shell.txt\'"
mkdir -p /sdcard/Android/data/com.android.dialer; lsattr -pd /data/media/0/Android/data/com.android.dialer; ls -ld /data/media/0/Android/data/com.android.dialer; pm list packages -U com.android.dialer; rmdir /sdcard/Android/data/com.android.dialer
rm /sdcard/Download/root.txt; su shell rm /sdcard/Download/shell.txt
dumpsys mount | grep -iE "fuse|passth|Primary|quota" | head
dumpsys media.providers 2>/dev/null | head -3
bpftool 2>/dev/null; ls -l /sys/fs/bpf | grep -i fuse
