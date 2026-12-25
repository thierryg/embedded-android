#!/bin/bash
# p.sh - wait for boot, check adb devices output, and search dmesg with pipefail enabled
p() { $A shell getprop sys.boot_completed </dev/null; }
A="bash $C adb"
until [ "$(p 2>/dev/null)" = 1 ]; do sleep 1; done; p | od -c
$A devices | awk '$2 == "device" {print "ok"}'
$A shell 'set -o pipefail; dmesg | grep usbzz' || echo no
