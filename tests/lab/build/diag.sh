#!/bin/bash
# diag.sh - find which init_boot the second device uses (then run the tests again)
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; P=$REPO
export AA_WORK=$S/w OPAL_LOCKED=1 CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
C=$P/examples/cuttlefish/cvd.sh; I=$S/w/cvd; D=$I/boot-diag
trap '$C stop > /dev/null 2>&1; rm -rf "$I/boot-diag"' EXIT
mkdir -p $D
for f in $I/*.img $I/*.txt; do ln -sf $f $D/$(basename $f); done
rm $D/init_boot.img; cp $S/b/chk/new.img $D/init_boot.img
$C start --system_image_dir=$D
sha256sum $D/init_boot.img $I/init_boot.img
docker exec android-cvd2 sh -c "grep -oE '\"[a-z_]*init_boot[a-z_]*\"[^,]*' $I/cuttlefish_runtime.2/cuttlefish_config.json; grep -rl boot-diag $I/cuttlefish_runtime.2/ 2>/dev/null; grep -n init_boot $I/cuttlefish_runtime.2/os_composite_disk_config.txt; grep -aniE 'ramdisk prop|initramfs|unpack|build.prop|slot|AVB|ramdisk' $I/cuttlefish_runtime.2/kernel.log | head -30"
$C sh 'sha256sum /dev/block/by-name/init_boot_a; getprop | grep opal; getprop ro.bootimage.opal; getprop ro.boot.vbmeta.device_state'
$C sh 'dmesg | grep -iE "ramdisk prop|initramfs|build.prop" | head'
