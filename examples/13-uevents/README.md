# 13-uevents: listen to the kernel

`uevents.c` opens the same netlink socket as `ueventd` and `vold`, and prints the messages that the
kernel sends when a device appears, changes, or disappears. It needs root.

    adb shell su root /data/local/tmp/uevents 30      # then plug something in

The test asks the kernel to repeat events (`echo change > .../uevent`), then attaches a loop device.
Expected: `13-uevents: 3 passed, 0 failed`.
