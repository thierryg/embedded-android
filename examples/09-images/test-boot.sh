#!/bin/bash
# test-boot.sh - start a second device with a modified generic ramdisk (2 minutes, 3 GB of memory)
#
# Not part of "make check". init loads the properties of system/etc/ramdisk/build.prop from the
# ramdisk: one more line in this file is visible with getprop after the boot.
cd "$(dirname "$0")" && . ../lib.sh
if [ -z "${OPAL_LOCKED:-}" ]; then                  # one test at a time uses the second device
    OPAL_LOCKED=1 exec flock "$AA_WORK/cvd2.lock" "$PWD/test-boot.sh"
fi
export CVD_NUM=2 CVD_MEM=${CVD_MEM:-3072} CVD_CPUS=${CVD_CPUS:-3}
images=$AA_WORK/cvd
work=$(mktemp -d)
set=$images/boot-test                               # links to the images, except one
mkdir -p "$set"
trap '../cuttlefish/cvd.sh stop > /dev/null 2>&1; rm -rf "$work" "$images/boot-test"' EXIT
for file in "$images"/*.img "$images"/*.txt; do
    ln -sf "$file" "$set/$(basename "$file")"
done
rm "$set/init_boot.img"

./aimg.py extract "$images/init_boot.img" ramdisk "$work/ramdisk"
file=system/etc/ramdisk/build.prop
mkdir -p "$work/files/$(dirname $file)"
{
    lz4 -dc "$work/ramdisk" 2> /dev/null | cpio -i --quiet --to-stdout $file 2> /dev/null
    echo "ro.bootimage.opal=hello"
} > "$work/files/$file"
./repack.sh "$work/files" "$set/init_boot.img"
./aimg.py info "$set/init_boot.img"
../cuttlefish/cvd.sh start --system_image_dir="$set"
expect "the new ramdisk was used" "^hello$" "$(sh_user "getprop ro.bootimage.opal")"
expect "the state of the bootloader" "^orange$" "$(sh_user "getprop ro.boot.verifiedbootstate")"
finish
