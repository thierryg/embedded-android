#!/bin/bash
# test.sh - ask the kernel to repeat events, create a loop device, and look at the messages.
cd "$(dirname "$0")" && . ../lib.sh
need_device
push bin/uevents
out=$(sh_root "$T/uevents 4 & sleep 1
    echo change > /sys/class/mem/null/uevent
    echo change > /sys/class/net/lo/uevent
    dd if=/dev/zero of=$T/uevents.img bs=1M count=1 2>/dev/null
    loop=\$(losetup -s -f $T/uevents.img); sleep 1; losetup -d \$loop
    wait")
echo "$out" | tail -8
expect "a device of the subsystem mem" "^change +mem +null +/devices/virtual/mem/null" "$out"
expect "a network interface has no DEVNAME" "^change +net +- +/devices/virtual/net/lo" "$out"
expect "attaching a file changes a loop device" "^change +block +loop[0-9]+ +/devices/virtual/block/loop" "$out"
finish
