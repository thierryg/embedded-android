#!/bin/bash
# test.sh - follow an event from a virtual device to the queue of InputDispatcher, then change
# the meaning of a key with a key layout file, without building anything.
cd "$(dirname "$0")" && . ../lib.sh
need_device
layouts=/data/system/devices/keylayout
file=$layouts/Vendor_0afe_Product_0001.kl
push bin/vinput

# newest KIND: the most recent event of a dump, without those of the command "input" (deviceId -1)
newest() {
    grep -E "^ *$1\(deviceId=[0-9]" | sed -E 's/^ *(.*eventTime=([0-9]+)ns)/\2 \1/' | sort -n | tail -1 | cut -d' ' -f2-
}

# last_event KIND NAME ARGS...: send events through a new device, print the last one dispatched
last_event() {
    local kind=$1; shift
    sh_root "$T/vinput $*; dumpsys input" | newest "$kind" | cut -c1-240
}

# 1. KEY_PROG1 (148) is not in Generic.kl
event=$(last_event KeyEvent key 148)
echo "$event"
expect "without a layout, the scan code has no meaning" "keyCode=UNKNOWN.*scanCode=148" "$event"

# 2. the same key with a layout for this vendor and product, on the data partition
sh_root "mkdir -p $layouts && echo 'key 148 CALCULATOR' > $file && chmod 755 /data/system/devices $layouts && chmod 644 $file"
event=$(last_event KeyEvent key 148)
echo "$event"
expect "with the layout, the key is KEYCODE_CALCULATOR" "keyCode=CALCULATOR\(210\), scanCode=148" "$event"
sh_root "rm $file && rmdir $layouts /data/system/devices"

# 3. a touch at the middle of the upper edge: the coordinates are scaled to the display
event=$(last_event MotionEvent tap 16384 100)
echo "$event"
width=$(sh_user wm size | sed -n '1s/.*: \([0-9]*\)x.*/\1/p')
expect "the touch comes from a touch screen" "source=TOUCHSCREEN" "$event"
sh_root "$T/vinput tap 16384 100 & sleep 2; getevent -lp" > bin/devices.txt
expect "the kernel shows the device" "Opal panel" "$(cat bin/devices.txt)"
expect "x is scaled to $((width / 2))" "\($((width / 2))\.[0-9]," \
    "$(sh_root dumpsys input | newest MotionEvent)"
sh_root "rm $T/vinput"
finish
