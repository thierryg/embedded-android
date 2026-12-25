#!/bin/bash
# qdbg.sh - QEMU without a console: find where the kernel compiled with GCC 11 stops.
# Used by: ch. 45b, "A trap".
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
H=$LAB/w/h; K=$H/../ackkernel
timeout 12 qemu-system-x86_64 -cpu max -m 512 -display none -serial none -nic none -kernel $K/arch/x86/boot/bzImage -append "panic=0" -no-reboot -d int,cpu_reset -D $H/qint.log 2>/dev/null
grep -E "check_exception|RIP=" $H/qint.log | tail -14 | cut -c1-90
sort $K/System.map > $H/sm.txt
for r in $(grep -E "RIP=ffffffff8" $H/qint.log | tail -40 | grep -oE "RIP=[0-9a-f]+" | cut -c5- | uniq | tail -8); do awk -v r="$r" '$1<=r{l=$0} END{print r, l}' $H/sm.txt; done
rm -f $H/qint.log
