# 38-usb-gadget: a USB device made of files

`gadget.sh` runs on the device as root. It creates a USB gadget with configfs, a serial port
(CDC ACM), and connects it to the host controller of the same system through `dummy_hcd`, the
module of the kernel that joins the two sides. Without hardware, one can then see both ends of
a USB connection: the gadget, and what `UsbHostManager` and the driver `cdc-acm` do with it.

    make check                          # needs a device with dummy_udc.0 (Cuttlefish), and root
    adb push gadget.sh /data/local/tmp/
    # gadget.sh up
    # gadget.sh show
    controller dummy_udc.0: configured
    crw------- 1 root root u:object_r:usb_serial_device:s0 166, 0 ... /dev/ttyACM0
    crw------- 1 root root u:object_r:device:s0            510, 0 ... /dev/ttyGS0
          name=/dev/bus/usb/001/002
          product_name=Opal serial gadget
    # gadget.sh talk "temperature 21 C"
    gadget to host: temperature 21 C
    host to gadget: temperature 21 C
    # gadget.sh down

On a board with a real controller, set `UDC` to its name (`ls /sys/class/udc`) and connect the
cable to a PC: the port appears there as `/dev/ttyACM0`. The controller must be free: on a
product the framework uses it for `adb` and MTP.

The script removes everything that it creates, the module `cdc-acm` included.
