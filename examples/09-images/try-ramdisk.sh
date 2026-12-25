#!/bin/bash
# try-ramdisk.sh - start the kernel of the device with a generic ramdisk, without any partition
#
# Usage: try-ramdisk.sh INIT_BOOT COMMAND     COMMAND runs in the first-stage console of init
# It needs /dev/kvm and qemu-system-x86_64; it takes 2 seconds and 1 GB of memory.
set -euo pipefail
image=$(realpath "$1") command=$2
cd "$(dirname "$0")"
. ../env.sh
work=$(mktemp -d)
trap 'kill $vm 2> /dev/null; rm -rf "$work"' EXIT

# [snippet:try]
./aimg.py extract "$AA_WORK/cvd/boot.img" kernel "$work/kernel"
./aimg.py extract "$AA_WORK/cvd/vendor_boot.img" platform "$work/initrd"
./aimg.py extract "$image" ramdisk "$work/generic"
cat "$work/generic" >> "$work/initrd"                  # as the bootloader does
mkfifo "$work/keyboard"
timeout 60 qemu-system-x86_64 -enable-kvm -cpu host -m 1024 -nographic -no-reboot -nic none \
    -kernel "$work/kernel" -initrd "$work/initrd" \
    -append "console=ttyS0 8250.nr_uarts=1 quiet panic=-1 androidboot.first_stage_console=1" \
    < "$work/keyboard" > "$work/screen" 2>&1 &
vm=$!
# [/snippet]
exec 3> "$work/keyboard"
wait_for() { until grep -q "$1" "$work/screen"; do kill -0 $vm; sleep 0.2; done; }
wait_for "job control"                                 # the shell is ready
printf 'echo begin-output; %s; echo end-output\n' "$command" >&3
wait_for "^end-output"
tr -d '\r' < "$work/screen" | sed -n '/^begin-output$/,/^end-output$/p' | sed '1d;$d'
