#!/system/bin/sh
# try: ACM + mass storage gadget on dummy_udc.0
G=/config/usb_gadget/try38
modprobe -d /system_dlkm/lib/modules cdc-acm; echo modprobe=$?
mkdir $G || exit 1
echo 0x1d6b > $G/idVendor
echo 0x0104 > $G/idProduct
mkdir $G/strings/0x409
echo opal > $G/strings/0x409/manufacturer
echo "Opal gadget" > $G/strings/0x409/product
mkdir $G/configs/c.1
mkdir $G/functions/acm.usb0
ln -s $G/functions/acm.usb0 $G/configs/c.1/
echo dummy_udc.0 > $G/UDC; echo bind=$?
sleep 2
cat /sys/class/udc/dummy_udc.0/state
ls -lZ /dev/ttyACM* /dev/ttyGS* /dev/bus/usb/*
cat /sys/bus/usb/devices/*/product
stty -F /dev/ttyGS0 raw -echo; stty -F /dev/ttyACM0 raw -echo
timeout 2 cat /dev/ttyACM0 & sleep 0.5; echo "hello from the gadget" > /dev/ttyGS0; wait
dumpsys usb | grep -A12 "host_manager"
echo "" > $G/UDC
rm $G/configs/c.1/acm.usb0
rmdir $G/configs/c.1 $G/functions/acm.usb0 $G/strings/0x409 $G
rmmod cdc_acm; echo rmmod=$?
ls /config/usb_gadget /dev/ttyACM* /dev/ttyGS*
