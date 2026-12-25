#!/bin/bash
# test-modes.sh - on a second device: the authentication of adb, fastbootd, and overlayfs
#
# Not part of "make check": it starts a device, and restarts it three times (3 minutes, 3 GB).
cd "$(dirname "$0")" && . ../lib.sh
if [ -z "${OPAL_LOCKED:-}" ]; then                  # one test at a time uses the second device
    OPAL_LOCKED=1 exec flock "$AA_WORK/cvd2.lock" "$PWD/test-modes.sh"
fi
export CVD_NUM=2 CVD_MEM=${CVD_MEM:-3072} CVD_CPUS=${CVD_CPUS:-3}
cvd=../cuttlefish/cvd.sh address=127.0.0.1:6521
images=$AA_WORK/cvd
work=$images/proto
mkdir -p "$work"
trap 'rm -f "$work"/{key,key.pub,init_boot.img}; rmdir "$work"; $cvd stop > /dev/null 2>&1' EXIT

# connect: forget the old connection, which a restart of adbd leaves "offline"
connect() { sleep "${1:-3}"; $cvd adb disconnect $address > /dev/null 2>&1; }
# wait_boot: wait for the end of the boot, 3 minutes at most
wait_boot() {
    local i
    connect 5
    for i in $(seq 90); do
        [ "$(timeout 15 $cvd adb shell getprop sys.boot_completed 2> /dev/null | tr -d '\r')" = 1 ] && return
        connect 1
    done
    echo "no end of the boot after $i tries" >&2
}
# become_root: restart adbd as root
become_root() { $cvd adb root > /dev/null; connect 3; }

echo "1. authentication"
$cvd start || exit 1
expect "adbd asks for nothing on this build" "CNXN" \
    "$(./run.sh adbproto.py direct $address exec:true 2>&1 | sed -n 2p)"
$cvd adb keygen "$work/key"
# Only this key: when adbd accepts the server of the container too, the framework hears of the
# connection and writes the file again, with the keys that it knows.
$cvd adb push proto/key.pub /data/local/tmp/keys > /dev/null 2>&1

$cvd sh 'cat /data/local/tmp/keys > /data/misc/adb/adb_keys; chown system:shell /data/misc/adb/adb_keys
    chmod 640 /data/misc/adb/adb_keys; restorecon /data/misc/adb/adb_keys; rm /data/local/tmp/keys
    setprop ro.adb.secure 1; setprop ctl.restart adbd'
connect 5
expect "without a key, refused" "adbd refuses: AUTH" \
    "$(./run.sh adbproto.py direct $address exec:id 2>&1)"
for program in adbproto.py adbproto.sh; do
    trace=$(./run.sh $program direct $address "exec:echo hello" key 2>&1)
    echo "$trace" | cut -c1-70 | sed 's/^/    /'
    expect "$program signs the token" "hello" "$(echo "$trace" | tail -4)"
done

echo "2. fastbootd: flash an init_boot with one more file, without fastboot"
mkdir -p "$work/files"
echo "flashed by fbproto" > "$work/files/opal.txt"
../09-images/repack.sh "$work/files" "$work/init_boot.img"
rm "$work/files/opal.txt" && rmdir "$work/files"
timeout 20 ./run.sh adbproto.py direct $address reboot:fastboot key > /dev/null 2>&1
for _ in $(seq 60); do
    sleep 2
    userspace=$(timeout 10 ./run.sh fbproto.py $address getvar is-userspace 2> /dev/null) && break
done
expect "fastbootd answers on the same port" "is-userspace: yes" "$userspace"
variables="version product current-slot has-slot:boot has-slot:vbmeta is-logical:system_a"
variables="$variables partition-size:init_boot_a max-download-size"
# shellcheck disable=SC2086
python=$(./run.sh fbproto.py $address getvar $variables 2>&1)
echo "$python" | sed 's/^/    /'
# shellcheck disable=SC2086
expect "the bash version reads the same" "^same$" \
    "$([ "$python" = "$(./run.sh fbproto.sh $address getvar $variables 2>&1)" ] && echo same)"
expect "an unknown command is refused" "FAILED" "$(./run.sh fbproto.sh $address command nothing 2>&1)"
expect "flash" "init_boot_a: 8388608 bytes written" \
    "$(time ./run.sh fbproto.py $address flash init_boot_a init_boot.img 2>&1)"
expect "the same in bash" "init_boot_a: 8388608 bytes written" \
    "$(time ./run.sh fbproto.sh $address flash init_boot_a init_boot.img 2>&1)"
# --force: android-info.txt of this device asks for a variable that its fastboot does not have
echo "    fastboot flashall, without super:"
docker exec -u "$(id -u)" -w "$images" -e ANDROID_PRODUCT_OUT="$images" -e HOME="$images" "${AA_CVD}2" \
    timeout 200 bin/fastboot -s tcp:$address flashall --force --exclude-dynamic-partitions --skip-reboot 2>&1 |
    grep -v "Serial" | sed 's/^/    /'
# The policy gives fastbootd no access to vbmeta: only the bootloader writes it.
docker exec -w "$images" "${AA_CVD}2" sh -c \
    "grep -ao 'avc.*fastbootd.*blk_file.*' cuttlefish_runtime.2/kernel.log | tail -1"
./run.sh fbproto.sh $address flash init_boot_a init_boot.img
./run.sh fbproto.sh $address command reboot
wait_boot
digest=$(tail -c 8388608 "$work/init_boot.img" | sha256sum | cut -c1-64)
expect "the partition contains our image" "^$digest" "$($cvd sh 'sha256sum /dev/block/by-name/init_boot_a')"
expect "Android starts" "^1$" "$($cvd adb shell getprop sys.boot_completed | tr -d '\r')"

echo "3. overlayfs"
become_root
$cvd adb remount | sed 's/^/    /'
$cvd adb reboot
wait_boot
become_root
$cvd adb remount | tail -2 | sed 's/^/    /'
$cvd adb shell 'echo opal > /system/etc/opal.txt; grep overlay /proc/mounts | cut -c1-250
    df -h /mnt/scratch; dmctl table scratch
    find /mnt/scratch -name "opal*"; ls /mnt/scratch /mnt/scratch/overlay' | tee "$work/overlay.txt" | cut -c1-260
expect "a new file in /system" "system/upper/etc/opal.txt" "$(cat "$work/overlay.txt")"
rm "$work/overlay.txt"
finish
