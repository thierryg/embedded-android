# 11-misc: decode the partition misc

`misc` is the mailbox between Android and the bootloader. `misc.py` (and `misc.sh`, the same in bash)
decodes its three areas: the message to the bootloader, the state of the A/B slots as the reference boot
control HAL stores it, and the system space (Virtual A/B, memory tagging, kernel command line).

    adb exec-out su root dd if=/dev/block/by-name/misc bs=64k count=1 > misc.img
    ./misc.py misc.img

The programs only read a copy. Never write to `misc` by hand on a device that you cannot reflash.
`make check` decodes an image made by hand, then the one of the device.
Expected: `11-misc: 6 passed, 0 failed`.
