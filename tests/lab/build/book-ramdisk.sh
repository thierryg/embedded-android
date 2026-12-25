#!/bin/bash
# book-ramdisk.sh - the commands of chapter "Images", section on boot images, exactly as printed
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/09-images; export AA_WORK=$LAB/w
t=$(mktemp -d); f=$t/files; file=system/etc/ramdisk/build.prop
mkdir -p $f/$(dirname $file)
./try-ramdisk.sh $AA_WORK/cvd/init_boot.img "cat /$file" > $f/$file
echo "ro.bootimage.opal=hello" >> $f/$file
./repack.sh $f $t/new.img
./try-ramdisk.sh $t/new.img "tail -n 2 /$file"
wc $f/$file; rm -r "$t"
