#!/bin/bash
# test.sh - create the gadget, send text in both directions, remove it.
. ../lib.sh
need_device
if [ "$(sh_root 'ls /sys/class/udc; ls /config/usb_gadget')" != dummy_udc.0 ]; then
    echo "38-usb-gadget: SKIP, no free dummy_udc.0"
    exit 0
fi
trap 'sh_root "$T/gadget.sh down" >/dev/null 2>&1; sh_user "rm -f $T/gadget.sh"' EXIT
push gadget.sh
expect "create" '^status 0' "$(sh_root "$T/gadget.sh up 2>&1; echo status \$?")"
show=$(sh_root "$T/gadget.sh show 2>&1")
expect "controller configured" 'dummy_udc.0: configured' "$show"
expect "label of the port on the host side" 'usb_serial_device:s0 .*/dev/ttyACM0' "$show"
expect "the framework sees the device" 'product_name=Opal serial gadget' "$show"
talk=$(sh_root "$T/gadget.sh talk 'temperature 21 C' 2>&1")
expect "gadget to host" 'gadget to host: temperature 21 C' "$talk"
expect "host to gadget" 'host to gadget: temperature 21 C' "$talk"
expect "a second gadget is refused" 'exists already' "$(sh_root "$T/gadget.sh up 2>&1")"
expect "remove" '^status 0' "$(sh_root "$T/gadget.sh down 2>&1; echo status \$?")"
expect "nothing remains" '^0$' "$(sh_root 'ls /config/usb_gadget /dev/ttyACM* 2>/dev/null | grep -c opal')"
finish
