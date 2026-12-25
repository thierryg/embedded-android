#!/bin/bash
# sc.sh - test what an application user can read and write in shared storage, then clean up
U=10064,10064,9997
su shell sh -c 'echo secret > /sdcard/Download/report.pdf; cp /system/etc/hosts /sdcard/Pictures/photo.jpg'
mkdir -p /sdcard/Android/data/org.example.other
echo "--- app lists Download"; su $U ls -l /sdcard/Download
echo "--- app reads"; su $U cat /sdcard/Download/report.pdf
su $U cat /sdcard/Pictures/photo.jpg
su $U ls /sdcard/Android/data; su $U ls /sdcard/Android/data/org.example.other
echo "--- app creates"; su $U sh -c 'echo mine > /sdcard/Download/mine.txt; ls -l /sdcard/Download; cat /sdcard/Download/mine.txt; echo x > /sdcard/top.txt; echo x > /sdcard/Pictures/note.txt; echo x > /sdcard/Download/report.pdf'
echo "--- shell"; su shell ls /sdcard/Download
su $U rm /sdcard/Download/mine.txt; su shell rm /sdcard/Download/report.pdf /sdcard/Pictures/photo.jpg; rmdir /sdcard/Android/data/org.example.other
su shell content delete --uri content://media/external/file --where "_display_name like 'fusecost%'"
su shell content delete --uri content://media/external/file --where "_display_name in ('.fusecost','shell.txt','report.pdf','photo.jpg','mine.txt')"
sqlite3 /data/data/com.android.providers.media.module/databases/external.db "select _data from files where _data like '%/Download/%' or _data like '%/Pictures/%'"
ls -a /sdcard/Download /sdcard/Pictures /sdcard/Android/data

rmdir /sdcard/Android/data/com.android.shell/files /sdcard/Android/data/com.android.shell; ls -a /sdcard/Android/data
