#!/system/bin/sh
# end.sh - check that no test file, module, package or loop device remains on the device
ls /data/local/tmp | tr '\n' ' '; lsmod | grep -cE "vivid|cdc_acm"; pm list packages | grep -c ethconf; losetup -a | grep -c deleted; getprop sys.boot_completed; rm /data/local/tmp/tryF.sh
