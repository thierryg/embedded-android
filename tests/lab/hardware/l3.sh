#!/bin/bash
# l3.sh - find what still holds a leftover loop device: holders, device-mapper, volumes and open files
for p in loop75 loop75p1 loop75p2; do echo "$p holders: $(ls /sys/class/block/$p/holders | tr '\n' ' ')"; done
cat /sys/block/loop75/loop/backing_file
dmctl list devices | grep -iE "private|7,60"
stat -c '%y' /dev/block/loop75p1 /dev/block/loop75p2
dmesg | grep -iE "loop75|dm-18" | tail -5
date; uptime
sm list-volumes all | sed 's/[0-9A-F]\{4\}-[0-9A-F]\{4\}/XXXX-XXXX/'
for d in /proc/[0-9]*/fd; do ls -l $d 2>/dev/null | grep -q "loop75" && echo $d; done
