#!/system/bin/sh
# ota-facts.sh - runs on the device, as root: print what an update needs, one "name=value" per line.
# ota-audit.py and ota-audit.sh compare these facts with ota-audit.rules.
yes_no() { "$@" >/dev/null 2>&1 && echo yes || echo no; }
partitions=$(getprop ro.vendor.build.ab_ota_partitions)
[ -n "$partitions" ] || partitions=$(getprop ro.product.ab_ota_partitions)

echo "ab_update=$(getprop ro.build.ab_update)"
echo "partitions=$partitions"
# Partitions of the list that do not exist in both slots, on the disk or in super.
layout="$(ls /dev/block/by-name) $(lpdump --slot 0 | sed -n 's/^  Name: //p') $(lpdump --slot 1 | sed -n 's/^  Name: //p')"
absent=
for name in $(echo "$partitions" | tr ',' ' '); do
    for slot in _a _b; do
        echo " " $layout " " | grep -q " $name$slot " || absent="$absent $name$slot"
    done
done
echo "absent=${absent:-none}"
echo "dynamic=$(getprop ro.boot.dynamic_partitions)"
echo "virtual_ab=$(getprop ro.virtual_ab.enabled)"
echo "compression=$(getprop ro.virtual_ab.compression.enabled)"
echo "userspace=$(getprop ro.virtual_ab.userspace.snapshots.enabled)"

echo "slot=$(getprop ro.boot.slot_suffix)"
echo "slots=$(bootctl get-number-slots 2>/dev/null)"
echo "successful=$(yes_no bootctl is-slot-marked-successful "$(bootctl get-current-slot)")"
echo "misc=$(yes_no test -e /dev/block/by-name/misc)"
echo "metadata=$(yes_no grep -q ' /metadata ' /proc/mounts)"

echo "engine=$(getprop init.svc.update_engine)"
echo "verifier=$(yes_no test -x /system/bin/update_verifier)"
echo "snapuserd=$(yes_no test -x /system/bin/snapuserd)"
echo "postinstall=$(yes_no test -x /system/bin/otapreopt_script)"

# The file systems table of this boot: the entries of the updated partitions, by missing flag.
table=$(ls /vendor/etc/fstab."$(getprop ro.boot.fstab_suffix)" /vendor/etc/fstab."$(getprop ro.boot.hardware)" 2>/dev/null | head -1)
[ -n "$table" ] || table=$(ls /vendor/etc/fstab.* | head -1)
for flag in slotselect first_stage_mount avb; do
    echo "fstab_$flag=$(awk -v flag=$flag '$5 ~ /(^|,)logical(,|$)/ && $5 !~ "(^|,)" flag "(=|,|$)" { m = m " " $2 }
        END { print (m == "" ? "none" : m) }' "$table")"
done
echo "checkpoint=$(awk '$2 == "/data" && $5 ~ /checkpoint=/ { s = $5; sub(/.*checkpoint=/, "", s); sub(/,.*/, "", s); print s; exit }' "$table")"

options=$(zcat /proc/config.gz 2>/dev/null)
option() { echo "$options" | grep -q "^CONFIG_$1=[ym]" && echo yes || echo no; }
echo "kernel_dm=$(option BLK_DEV_DM)"
echo "kernel_verity=$(option DM_VERITY)"
echo "kernel_user=$( [ "$(option DM_USER)$(option BLK_DEV_UBLK)" = nono ] && echo no || echo yes)"

echo "package_dir=$(stat -c '%U:%G %a' /data/ota_package 2>/dev/null)"
echo "certificates=$(unzip -l /system/etc/security/otacerts.zip 2>/dev/null | grep -c '\.x509\.pem$')"
# The public test key of AOSP (build/make/target/product/security/testkey.x509.pem).
test=a4384ba815b9499a5ce349b4e33c1755278873fe2eac150a068823f526e6dbde
echo "test_key=$(unzip -p /system/etc/security/otacerts.zip 2>/dev/null | sha256sum | grep -q $test && echo yes || echo no)"
echo "client=$(dumpsys package permission android.permission.RECOVERY | sed -n 's/^  Package \[\(.*\)\].*/\1/p' | grep -vE '^(android|com\.android\..*)$' | tr '\n' ' ')"

echo "bootloader=$(getprop ro.boot.vbmeta.device_state)"
echo "verity=$(getprop ro.boot.veritymode)"
echo "overlay=$(grep -cE '^overlay /(system|vendor|product|system_ext|odm) ' /proc/mounts)"
echo "merge=$(bootctl get-snapshot-merge-status 2>/dev/null)"
