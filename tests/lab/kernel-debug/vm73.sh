#!/bin/bash
# vm73.sh - start a program in the small Linux 7.3.11 with QEMU.
# Used by: ch. 46 and 47.
# vm73.sh RUN FILE... - boot the 7.3.11 kernel; X=extra qemu args, MEM=, KAPP=
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
set -e; H=$LAB/w/h
R=$(mktemp -d); mkdir $R/bin $R/proc $R/sys $R/dev $R/tmp $R/mnt; cp /usr/bin/busybox $R/bin/; cp "$1" $R/run; shift; [ $# = 0 ] || cp -r "$@" $R/
cat > $R/init <<'I'
#!/bin/busybox sh
/bin/busybox --install -s /bin; export PATH=/bin
mount -t proc p /proc; mount -t sysfs s /sys; mount -t devtmpfs d /dev
sh /run; poweroff -f
I
chmod +x $R/init; (cd $R; find . | cpio -o -H newc --quiet | gzip -1) > $H/initrd73.gz; rm -rf "$R"
timeout ${TMO:-120} qemu-system-x86_64 -enable-kvm -cpu host -m ${MEM:-1024} -smp 2 -nographic -no-reboot -nic none ${X:-} -kernel $H/linux73/arch/x86/boot/bzImage -initrd $H/initrd73.gz -append "console=ttyS0 quiet panic=-1 ${KAPP:-}" </dev/null | tr -d '\r' | sed 's/.*\x1b\[2J//; /SeaBIOS/d; /iPXE/d; /Booting from ROM/d; /^ *$/d'
