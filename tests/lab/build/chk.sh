#!/bin/bash
# chk.sh - add a property to the init_boot ramdisk, repack it, and check the new contents
cd $1; export AA_WORK=$2; w=$3; rm -f $w/r1 $w/r2 $w/new.img; mkdir -p $w/files/system/etc/ramdisk
./aimg.py extract $AA_WORK/cvd/init_boot.img ramdisk $w/r1
f=system/etc/ramdisk/build.prop
which lz4 cpio
{ lz4 -dc $w/r1 | cpio -i --quiet --to-stdout $f; echo "ro.bootimage.opal=hello"; } > $w/files/$f
tail -3 $w/files/$f
./repack.sh $w/files $w/new.img
./aimg.py extract $w/new.img ramdisk $w/r2
lz4 -dc $w/r2 > $w/r2.cpio; ls -l $w
grep -c opal= $w/r2.cpio; cpio -itv --quiet < $w/r2.cpio | tail -5; lz4 -dc $w/r1 | cpio -itv --quiet | tail -12
