#!/system/bin/sh
# q.sh - find which processes host the sensor, location and USB services, with their features
dumpsys --pid sensorservice; pidof system_server
dumpsys --pid location; dumpsys --pid usb
ps -T -p $(pidof system_server) | grep -iE "sensor|usb|gnss"
ls -l /vendor/etc/permissions/*sensor* /vendor/etc/permissions/*usb* /apex/*/etc/permissions/* 2>/dev/null | grep -iE "sensor|usb|gps|gnss|ir" | cut -c40-160
getprop | grep -iE "sensor|gnss|gps"
ls /vendor/lib64/hw | head -30
