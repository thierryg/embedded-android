#!/bin/bash
# vm.sh - compile opal.ko and test it in QEMU with the GKI image.
# Used by: ch. 46; became the test of 46-char-driver.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
set -e
H=$LAB/w/h; D=$REPO/examples/46-char-driver
cp $D/opal.c $D/opal_ioctl.h $H/m2/
(cd $H/t1 && bash ../k.sh M=$H/m2 W=1 modules 2>&1 | grep -E "warning|error|opal.c" | grep -v "compiler differs" || true)
gcc -static -O2 -Wall -Wextra -o $H/m2/opalctl $D/opalctl.c
R=$H/root; rm -rf "$H/root"; mkdir -p $R/bin $R/proc $R/sys $R/dev; cp /usr/bin/busybox $R/bin/; cp $H/m2/opal.ko $H/m2/opalctl $R/
cat > $R/init <<'I'
#!/bin/busybox sh
/bin/busybox --install -s /bin; export PATH=/bin
mount -t proc p /proc; mount -t sysfs s /sys; mount -t tmpfs d /dev; mdev -s
uname -r; insmod /opal.ko && mdev -s && ls -l /dev/opal; /opalctl info; /opalctl read 3; /opalctl test
cat /sys/bus/platform/devices/opal.0/period_us /sys/bus/platform/devices/opal.0/overruns; echo 50 > /sys/bus/platform/devices/opal.0/period_us
sleep 3 < /dev/opal & usleep 100000; rmmod opal; kill %1; wait; 
for i in 1 2 3 4 5 6 7 8 9 10; do rmmod opal; insmod /opal.ko; mdev -s; /opalctl read 2 >/dev/null; done; rmmod opal; dmesg | tail -25 | cut -c1-150
poweroff -f
I
chmod +x $R/init; (cd $R && find . | cpio -o -H newc --quiet | gzip) > $H/initrd.gz
timeout 60 qemu-system-x86_64 -enable-kvm -cpu host -m 512 -smp 2 -nographic -no-reboot -kernel $H/gki/${K:-bzImage} -initrd $H/initrd.gz -append "console=ttyS0 8250.nr_uarts=1 quiet panic=-1 ${A:-}" </dev/null
