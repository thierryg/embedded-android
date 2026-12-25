#!/system/bin/sh
# l6.sh - unmount the leftover volume from data_mirror, then remove its mapping and loop device
U=d38f39d6-aff9-4718-a6a9-33ffd79aa600
for d in data_ce data_de misc_ce misc_de; do
    nsenter -t 1 -m -- umount /data_mirror/$d/$U || echo "busy: $d"
done
sleep 1
n=$(grep -l "254:18 " /proc/[0-9]*/mountinfo 2>/dev/null | wc -l); echo "still mounted in $n"
if [ "$n" = 0 ]; then dmctl delete "private:7,602" && losetup -d /dev/block/loop75; fi
sleep 1
echo "mapping: $(dmctl list devices | grep -c private:7)"; losetup -a | grep -c deleted
ls /data_mirror/data_ce /data_mirror/data_de
getprop sys.boot_completed; sm list-volumes all | wc -l
ls /data/user/0 | wc -l; ls /data_mirror/data_ce/null | head -2
grep loop75 /proc/partitions
