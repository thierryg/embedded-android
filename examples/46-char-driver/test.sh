#!/bin/bash
# test.sh - check the driver in the GKI of a virtual machine, then in the running device.
cd "$(dirname "$0")" && . ../lib.sh
kernel=../45-gki-module/kernel.sh
symvers=$AA_WORK/gki/kernel_x86_64_Module.symvers

expect "the driver uses only symbols of the KMI" "0 CHANGED, 0 MISSING" \
    "$(../45-gki-module/kmi.py "$symvers" bin/opal.ko)"
expect "its alias matches the device tree" "alias: +of:N\*T\*Cexample,opal" "$(modinfo bin/opal.ko)"
expect "the device tree has the same string" "example,opal" "$(fdtget bin/opal.dtb /opal@a000000 compatible)"

if [ -w /dev/kvm ] && command -v qemu-system-x86_64 >/dev/null; then
    cat > bin/run <<'R'
dmesg -c > /dev/null
insmod /opal.ko && mdev -s && ls -l /dev/opal
/opalctl-linux info; /opalctl-linux test
sleep 5 < /dev/opal & usleep 100000
rmmod opal; kill %1; wait
for i in 1 2 3 4 5 6 7 8 9 10; do rmmod opal; insmod /opal.ko; done; rmmod opal
dmesg | grep -cE "BUG|WARNING|Oops"
R
    out=$($kernel vm bin/opal.ko bin/opalctl-linux bin/run)
    echo "$out"
    expect "12 checks pass in the virtual machine" 12 "$(grep -c '^ok ' <<<"$out")"
    expect "no check fails" 0 "$(grep -c '^FAIL' <<<"$out")"
    expect "no unload while the device is open" "can't unload.*(busy|unavailable)" "$out"
    expect "the kernel reports no error" "^0$" "$out"
fi

need_device
[ "$(sh_user uname -r)" = "$($kernel release)" ] || { echo "another kernel: the module is not loaded"; finish; exit; }
push bin/opal.ko
push bin/opalctl
trap 'sh_root "rmmod opal; rm $T/opal.ko $T/opalctl" >/dev/null 2>&1' EXIT
out=$(sh_root "insmod $T/opal.ko && sleep 0.3; ls -lZ /dev/opal; ls /sys/devices/platform/opal.0 | tr '\n' ' '; echo;
    $T/opalctl read 3; $T/opalctl test; echo 2000 > /sys/devices/platform/opal.0/period_us; $T/opalctl info")
echo "$out"
expect "ueventd created the file, for root only" "crw------- .*:device:s0 .*/dev/opal" "$out"
expect "12 checks pass in Android" 12 "$(grep -c '^ok ' <<<"$out")"
expect "sysfs and ioctl show the same setup" "period: 2000 us" "$out"
expect "an ordinary process is refused" "Permission denied" "$(sh_user "$T/opalctl info 2>&1")"
finish
