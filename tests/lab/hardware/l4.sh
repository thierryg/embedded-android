#!/system/bin/sh
# l4.sh - remove the leftover encrypted mapping and loop device when no process mounts it
echo "mounted in: $(grep -l "254:18 " /proc/[0-9]*/mountinfo 2>/dev/null | wc -l) processes"
if ! grep -q "254:18 " /proc/[0-9]*/mountinfo 2>/dev/null; then
    dmctl delete "private:7,602"
    losetup -d /dev/block/loop75
fi
sleep 1
dmctl list devices | grep private
losetup -a | grep "deleted\|loop75:"
cat /sys/block/loop75/loop/backing_file 2>&1
rm /data/local/tmp/tryF.sh
