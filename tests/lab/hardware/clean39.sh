#!/system/bin/sh
# clean39.sh - forget a test adopted volume and remove its leftover encryption key directories
sm forget 4AF3-1914
U=d38f39d6-aff9-4718-a6a9-33ffd79aa600
rmdir /data/misc/vold/volume_keys/$U && rmdir /data/misc/vold/volume_keys
ls -d /data/misc_de/0/vold/volume_keys/* /data/misc_ce/0/vold/volume_keys/* 2>/dev/null
rmdir /data/misc_de/0/vold/volume_keys/$U /data/misc_ce/0/vold/volume_keys/$U && rmdir /data/misc_de/0/vold/volume_keys /data/misc_ce/0/vold/volume_keys
rm -f /data/local/tmp/ethconf.apk
ls -R /data/misc_de/0/vold; ls /mnt/expand /data/misc/vold
dumpsys mount | grep -A2 VolumeRecord: | grep type | cut -c1-40
