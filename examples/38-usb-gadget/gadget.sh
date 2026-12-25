#!/system/bin/sh
# gadget.sh - make a USB device with configfs and connect it to the host side of the same system.
#
#   gadget.sh up         create the gadget "opal", a serial port, and connect it
#   gadget.sh talk TEXT  send TEXT from the gadget to the host, then back
#   gadget.sh show       print what each side sees
#   gadget.sh down       disconnect and remove the gadget
#
# Run it as root on a device whose controller is dummy_udc (Cuttlefish): the module dummy_hcd
# is a USB device controller and a USB host controller joined by an imaginary cable.
G=/config/usb_gadget/opal
UDC=${UDC:-dummy_udc.0}
DEVICE_TTY=/dev/ttyGS0 # the side of the gadget
HOST_TTY=/dev/ttyACM0  # the side of the host, made by the driver cdc-acm

# Print an error and stop.
die() { echo "gadget.sh: $*" >&2; exit 1; }

# [snippet:up]
up() {
    [ -e /sys/class/udc/$UDC ] || die "no controller $UDC"
    modprobe -d /system_dlkm/lib/modules cdc-acm 2>/dev/null # driver of the host side
    mkdir $G || die "the gadget exists already"
    echo 0x1d6b > $G/idVendor # Linux Foundation
    echo 0x0104 > $G/idProduct
    mkdir $G/strings/0x409 # 0x409: US English
    echo "Opal" > $G/strings/0x409/manufacturer
    echo "Opal serial gadget" > $G/strings/0x409/product
    mkdir $G/configs/c.1 $G/functions/acm.usb0
    ln -s $G/functions/acm.usb0 $G/configs/c.1/
    echo $UDC > $G/UDC # connects the cable
    wait_for $HOST_TTY
}
# [/snippet]

# Wait 5 seconds at most for a file.
wait_for() {
    local i=0
    while [ ! -e "$1" ]; do
        i=$((i + 1))
        [ $i -lt 50 ] || die "$1 does not appear"
        sleep 0.1
    done
}

# Send a line from one tty to the other, and print what arrives.
send() {
    timeout 1 head -n 1 "$2" & # the reader must be there first
    sleep 0.3
    echo "$3" > "$1"
    wait
}

# Both directions, without the echo and the line editing of a terminal.
talk() {
    [ -c $HOST_TTY ] || die "no gadget: gadget.sh up"
    stty -F $DEVICE_TTY raw -echo
    stty -F $HOST_TTY raw -echo
    send $DEVICE_TTY $HOST_TTY "gadget to host: $1"
    send $HOST_TTY $DEVICE_TTY "host to gadget: $1"
}

# The state of the controller, the two serial ports, and the device seen by the framework.
show() {
    echo "controller $UDC: $(cat /sys/class/udc/$UDC/state)"
    ls -lZ $DEVICE_TTY $HOST_TTY
    dumpsys usb | grep -E "name=/dev/bus|_name=Opal|vendor_id=7531"
}

# Everything in the reverse order: configfs refuses to remove what is still used.
down() {
    [ -d $G ] || die "no gadget"
    echo "" > $G/UDC
    rm $G/configs/c.1/acm.usb0
    rmdir $G/configs/c.1 $G/functions/acm.usb0 $G/strings/0x409 $G
    rmmod cdc_acm
}

case $1 in
up | show | down) "$1" ;;
talk) talk "${2:-hello}" ;;
*) die "usage: gadget.sh up | talk TEXT | show | down" ;;
esac
