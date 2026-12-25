#!/system/bin/sh
# q35.sh - list camera service state, processes, video devices and files of the emulated camera HAL
dumpsys media.camera | head -150
ps -AZ | grep -i camera
service list | grep -i camera
getprop | grep -i camera
ls -l /dev/video* 2>/dev/null
ls /apex/com.google.emulated.camera.provider.hal/ /apex/com.google.emulated.camera.provider.hal/etc /apex/com.google.emulated.camera.provider.hal/bin/hw
