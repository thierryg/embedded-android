#!/bin/bash
# q3.sh - search AOSP for HAL implementations that use LED, IIO, GPIO and input kernel interfaces
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
ls hardware/interfaces | tr '\n' ' '; echo
ls hardware/interfaces/light/aidl/default hardware/interfaces/vibrator/aidl/default hardware/interfaces/sensors/aidl/default 2>/dev/null | tr '\n' ' '; echo
grep -rln "/sys/class/leds" hardware device system frameworks 2>/dev/null | head -8
grep -rln "bus/iio\|libiio\|/dev/iio" hardware device system 2>/dev/null | head -8
grep -rln "gpiochip\|GPIO_V2" hardware device system bionic 2>/dev/null | head -8
grep -rn "/sys/class/leds\|input/event\|/dev/uinput" system/core/rootdir/ueventd.rc | head
grep -n "firmware_directories\|external_firmware_handler\|parallel_restorecon" system/core/rootdir/ueventd.rc
grep -rn "SoC\|kernel driver\|/dev/" ../../doc/*hal*treble* 2>/dev/null | head -3
ls external 2>/dev/null | tr '\n' ' '
