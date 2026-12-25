#!/bin/bash
# whole-cycle.sh - on the second virtual device: a partial package from its installation to the
# merge, then an update whose kernel cannot start. About 3 minutes; not a part of "make check".
#
# Usage: ./make-packages.sh; ./whole-cycle.sh
#
# The device starts from its original disks, and gets them back at the end.
set -uo pipefail
cd "$(dirname "$0")" || exit 1
export CVD_NUM=2 CVD_MEM=${CVD_MEM:-3072} CVD_CPUS=${CVD_CPUS:-3} OTA_PORT=8090
. ../lib.sh
exec 9>"$AA_WORK/cvd2.lock"; flock 9        # one user of the second device at a time
cvd=../cuttlefish/cvd.sh
packages=$AA_WORK/ota
[ -f "$packages/incremental.zip" ] || { echo "first: ./make-packages.sh"; exit 1; }
trap '$cvd stop; $cvd start --noresume; $cvd stop' EXIT

# on COMMAND: run it as root on the second device
on() { $cvd sh "$1" 2>/dev/null | tr -d '\r'; }
# restart: reboot, and wait for the end of the start; prints the running slot
restart() {
    local i
    $cvd adb reboot; sleep 8
    for i in $(seq 180); do
        [ "$(on 'getprop sys.boot_completed')" = 1 ] && break
        sleep 1
    done
    on 'getprop ro.boot.slot_suffix'
}
# digests SLOT: digests of the start partitions of a slot
digests() { on "cd /dev/block/by-name; for p in boot init_boot vendor_boot vbmeta; do sha256sum < \$p$1; done"; }

$cvd start --noresume || exit 1

# [snippet:partial]
echo "== a partial package: system_dlkm and its vbmeta"
expect "slot before" "^_a$" "$(on 'getprop ro.boot.slot_suffix')"
digests _a > "$packages/digests"
expect "the package is installed" "ErrorCode::kSuccess" "$(./ota.sh stream "$packages/incremental.zip")"
expect "the next start uses the other slot" "slot for next boot +_b" "$(./ota.sh state)"
[ "$(digests _b)" = "$(cat "$packages/digests")" ] &&
    ok "the partitions that are not in the package were copied to slot b" || ko "copy of the other partitions"
expect "slot after the restart" "^_b$" "$(restart)"
expect "content of the new version" "^opal release 2$" "$(on 'cat /system_dlkm/etc/opal-release')"
for i in $(seq 30); do      # update_engine merges the snapshot after the start
    [ "$(on 'bootctl get-snapshot-merge-status')" = none ] && break; sleep 2
done
state=$(./ota.sh state)
expect "the snapshot is merged" "merge status +none" "$state"
expect "slot a cannot start any more" "slot _a +unbootable" "$state"
# [/snippet]

# [snippet:fallback]
echo "== an update that does not start"
expect "the package is installed" "ErrorCode::kSuccess" "$(./ota.sh stream "$packages/full.zip")"
expect "the next start uses slot a" "slot for next boot +_a" "$(./ota.sh state)"
expect "damage the start image of slot a" "^damaged$" "$(on '
    blockdev --setrw /dev/block/by-name/vendor_boot_a &&
    dd if=/dev/zero of=/dev/block/by-name/vendor_boot_a bs=4096 count=64 && sync && echo damaged')"
expect "after the restart, the bootloader came back to slot b" "^_b$" "$(restart)"
state=$(./ota.sh state)
expect "slot b still works" "slot _b +bootable, successful" "$state"
echo "$state"
on 'getprop ro.boot.bootreason; logcat -d -s update_engine | grep -iE "rollback|cancel|slot" | head -12'
# [/snippet]
finish
