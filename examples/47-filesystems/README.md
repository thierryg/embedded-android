# 47-filesystems: size and speed of the same directory in several file systems

* `images.sh DIR OUT` makes an ext4, EROFS, SquashFS, UBIFS and JFFS2 image of the same directory.
* `kernel.sh` builds a small Linux 7.3 (`kernel.config`) in `$AA_WORK/fskernel`: the kernel of Android
  has neither SquashFS nor raw flash.
* `bench.sh IMAGES [MB_PER_S IOPS]` mounts the images in a virtual machine and runs `fsbench.c`:
  sequential read, random read, processor time, and what a small synchronous write costs.
* `measure.sh` does the measurement of the chapter with files of the device.

      ./kernel.sh          # once
      make check           # 20 s, with a directory of 20 MB
      make measure         # 320 MB of /system, about 10 minutes, 2 GB in /dev/shm

Needs `erofs-utils squashfs-tools mtd-utils f2fs-tools e2fsprogs qemu-system-x86 busybox-static cpio`.
The images are in memory: the results compare the file systems and the cost of decompression on the
processor of your machine, not a phone.
