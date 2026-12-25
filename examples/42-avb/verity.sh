#!/bin/bash
# verity.sh - on the second virtual device: damage /product while Android runs, a little, then a lot.
#
# Usage: verity.sh        about 3 minutes (not a part of "make check": the device restarts)
#
# The original disks come back at the end.
set -uo pipefail
cd "$(dirname "$0")" || exit 1
export CVD_NUM=2 CVD_MEM=${CVD_MEM:-3072} CVD_CPUS=${CVD_CPUS:-3}
. ../lib.sh
exec 9>"$AA_WORK/cvd2.lock"; flock 9        # one user of the second device at a time
cvd=../cuttlefish/cvd.sh
trap '$cvd stop; $cvd start --noresume; $cvd stop' EXIT
# on COMMAND: run it as root on the second device, 30 seconds at most
on() { timeout 30 $cvd sh "$1" 2>&1 | tr -d '\r'; }
facts='for p in ro.boot.slot_suffix ro.boot.veritymode ro.boot.verifiedbootstate sys.boot.reason; do
    echo "$p $(getprop $p)"; done; bootctl is-slot-bootable 0; bootctl is-slot-bootable 1; uptime'

$cvd start --noresume || exit 1
on "$facts"; on 'dmctl table product-verity'
# [snippet:damage]
# damage COUNT: random bytes over COUNT blocks of product_a, behind the back of dm-verity
damage() {
    on 'first=$(lpdump | sed -n "s/^super: \([0-9]*\) .. .*: product_a (.*/\1/p" | head -1)
        dd if=/dev/urandom of=/dev/block/by-name/super bs=4096 seek=$((first / 8 + 16384)) \
            count='"$1"' conv=notrunc 2>&1 | tail -1
        sync; echo 3 > /proc/sys/vm/drop_caches'
}
# [/snippet]
read_blocks='dd if=/dev/block/mapper/product-verity bs=4096 skip=16384 count=64 2>/dev/null | sha256sum | cut -c1-16'
good=$(on "$read_blocks | tail -1"); echo "before: $good"

echo "== one block"
damage 1
answer=$(on "$read_blocks"); echo "after:  $answer"
expect "the error correction gives the right data" "^$good" "$answer"
answer=$(on 'dmesg | grep -E "verity-fec|device-mapper: verity" | tail -5'); echo "$answer"
expect "the kernel says it" "corrected [0-9]+ errors" "$answer"

echo "== 4000 blocks"
damage 4000
on "$read_blocks"               # the kernel restarts the device during this command
sleep 20
$cvd log kernel | tr -d '\r' | grep -aE "verity|reboot: |corrupt" | tail -12
for i in $(seq 12); do
    [ "$(timeout 5 $cvd adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break
    sleep 5
done
answer=$(on "$facts"); echo "$answer"
expect "the reason of the restart" "sys.boot.reason reboot,dm-verity_device_corrupted" "$answer"
echo "== the same blocks again"
on "$read_blocks"; sleep 25
on "$facts"
finish
