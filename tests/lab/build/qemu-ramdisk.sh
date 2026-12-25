#!/bin/bash
# qemu-ramdisk.sh INIT_BOOT - start the GKI kernel with vendor ramdisk + generic ramdisk of an image,
# without disks: shows if the kernel unpacks the archives, and which build.prop init copies
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; Q=$S/b/qemu; I=$S/w/cvd
cd $REPO/examples/09-images
./aimg.py extract $I/boot.img kernel $Q/kernel
./aimg.py info $I/vendor_boot.img | grep platform
./aimg.py extract $I/vendor_boot.img platform $Q/vendor.lz4 || ./aimg.py extract $I/vendor_boot.img ramdisk $Q/vendor.lz4
./aimg.py extract $1 ramdisk $Q/generic.lz4
cat $Q/vendor.lz4 $Q/generic.lz4 > $Q/initrd
ls -l $Q
timeout 60 qemu-system-x86_64 -enable-kvm -cpu host -m 1024 -smp 1 -nographic -no-reboot -kernel $Q/kernel -initrd $Q/initrd \
  -append "console=ttyS0 8250.nr_uarts=1 printk.devkmsg=on panic=-1 androidboot.hardware=cutf_cvm androidboot.boot_devices=x androidboot.first_stage_console=1" < /dev/null > $Q/log 2>&1
grep -aiE 'initramfs|unpack|ramdisk prop|broken|junk|init:|Freeing initrd' $Q/log | cut -c1-200 | head -30; wc -l $Q/log
