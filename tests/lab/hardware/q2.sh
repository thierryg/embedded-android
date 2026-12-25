#!/system/bin/sh
# q2.sh - test concurrent sensor readers and a dummy USB gadget with two serial ports
cd /data/local/tmp
./sensors -t 1 -r 50 -n 200 & ./sensors -t 1 -r 100 -n 200
wait
./sensors -t 11 -r 50 -n 100 & sleep 1; dumpsys sensorservice | sed -n '/^Sensor Device/,/^Sensor List/p'; dumpsys sensorservice | sed -n '/^Active sensors/,/^Socket/p'; wait
G=/config/usb_gadget/two
modprobe -d /system_dlkm/lib/modules cdc-acm >/dev/null 2>&1
mkdir $G; echo 0x1d6b > $G/idVendor; echo 0x0104 > $G/idProduct
mkdir $G/configs/c.1 $G/functions/acm.usb0 $G/functions/acm.usb1
ln -s $G/functions/acm.usb0 $G/configs/c.1/; ln -s $G/functions/acm.usb1 $G/configs/c.1/
echo dummy_udc.0 > $G/UDC; sleep 1
ls /dev/ttyACM*; ls -d /sys/bus/usb/devices/1-1:* ; dumpsys usb | sed -n '/host_manager/,/port_manager/p' | grep -c "interfaces=\|alternate_setting"
echo "" > $G/UDC; rm $G/configs/c.1/acm.usb0 $G/configs/c.1/acm.usb1
rmdir $G/configs/c.1 $G/functions/acm.usb0 $G/functions/acm.usb1 $G; rmmod cdc_acm; ls /config/usb_gadget
rm -f sensors
