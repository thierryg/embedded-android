#!/bin/bash
# qemu-console.sh COMMANDS - after qemu-ramdisk.sh: run commands in the first-stage console
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
Q=$LAB/b/qemu
(sleep 5; printf '%s\n' "$1"; sleep 3) | timeout 20 qemu-system-x86_64 -enable-kvm -cpu host -m 1024 -smp 1 -nographic -no-reboot \
  -kernel $Q/kernel -initrd $Q/initrd \
  -append "console=ttyS0 8250.nr_uarts=1 printk.devkmsg=on panic=-1 androidboot.hardware=cutf_cvm androidboot.boot_devices=x androidboot.first_stage_console=1" 2>&1 | sed -n '/job control/,$p'
