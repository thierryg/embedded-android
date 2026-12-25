#!/system/bin/sh
# left.sh - check the device for leftovers of the hardware tests: files, modules, mounts and settings
ls /data/local/tmp
pm list packages | grep -E "ethconf"
lsmod | grep -E "vivid|cdc_acm|dummy_hcd"
losetup -a | grep -v apex | head -3
mount | grep -E "powercut|configfs/usb" | head
sm list-volumes all | grep -c public
settings get system accelerometer_rotation
settings get global airplane_mode_on
dumpsys devicestoragemonitor | grep level
cmd netpolicy get restrict-background
pidof vold system_server audioserver cameraserver | wc -w
