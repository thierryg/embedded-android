#!/system/bin/sh
# sol.sh - on the device, as root: sectors written by dd, with and without fsync; origin of modules.
# Used by: solutions of ch. 45 (1) and 47 (3).
cd /data/local/tmp
d=$(basename $(readlink -f /dev/block/by-name/userdata 2>/dev/null) 2>/dev/null); echo "userdata: $d"; grep -E " /data " /proc/mounts | cut -d' ' -f1-3
b=$(basename $(grep -E " /data f2fs" /proc/mounts | cut -d' ' -f1 | head -1)); echo $b
w() { awk -v d=$b '$3==d{print $10}' /proc/diskstats; }
sync; sleep 1; a=$(w); dd if=/dev/zero of=h_x bs=4096 count=1000 2>/dev/null; z=$(w); echo "without: $(( (z-a)/2 )) KB"; sync; sleep 1; z2=$(w); echo "after sync: $(( (z2-a)/2 )) KB"
a=$(w); dd if=/dev/zero of=h_x bs=4096 count=1000 conv=fsync 2>/dev/null; z=$(w); echo "conv=fsync: $(( (z-a)/2 )) KB"
a=$(w); i=0; while [ $i -lt 100 ]; do dd if=/dev/zero of=h_x bs=4096 count=1 seek=$i conv=fsync,notrunc 2>/dev/null; i=$((i+1)); done; z=$(w); echo "100 x fsync: $(( (z-a)/2 )) KB"
rm h_x
lsmod | head -7; for m in virtio_blk rust_binder system_heap zram virtio_input; do p=$(find /vendor/lib/modules/ /system/lib/modules/ -name "$m.ko" 2>/dev/null | head -1); echo "$m $(readlink -f $p)"; done
sum=0; logcat -g | head -3
