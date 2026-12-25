# Flash Storage and File Systems {#ch-flash}

Which memory chip, and which file systems, for an Android device? The slides of 2014 started
with raw flash and compared six file systems for it. Android has since given a simple answer to
the second question: EROFS for everything that is read only, f2fs for the data of the user, ext4 for two or
three small partitions. This chapter explains why, with measurements made for this book, and what
remains of raw flash. It then looks at the subject that decides the life of a product: how many bytes
are really written when an application writes one. The Android layers above (volumes, encryption, scoped
storage) are in [chapter 47](#ch-storage), the partitions in [chapter 13](#ch-images).

## What flash memory is {#sec-flash-cells}

A NAND flash chip has three properties that no disk had. All the software of this chapter exists to
hide them.

- It is read and written by *pages* (2 to 16 KB), and erased by *blocks* of many pages. A page cannot be
  written twice without an erase of its block.
- An erase wears the block. The cells keep one to four bits (SLC, MLC, TLC, QLC); the more bits, the
  cheaper, and the fewer erases before the cell fails.
- Errors are normal: some blocks are bad when the chip is new, and bits change with time and with
  reads. Every page needs an [error-correcting code]{.idx key="flash!error correction (ECC)"} (ECC).

Something must therefore write new data elsewhere, remember where, copy the valid pages out of the
blocks that it wants to erase, spread the erases ([wear leveling]{.idx key="flash!wear leveling"}), and
correct the errors. The question is only where this work is done.

![Who manages the flash cells](figures/ch47-ftl.pdf){#fig-flash-ftl width=86%}

With *raw flash*, Linux does it. With *managed flash*, a controller in the chip does it: its
[flash translation layer]{.idx key="flash!translation layer (FTL)"} (FTL) shows an ordinary block device.
Android works only with managed flash: the GKI is built without `CONFIG_MTD`, and none of its tools
(`vold`, `update_engine`, dynamic partitions) knows anything else than a block device.

## Raw flash, in short {#sec-flash-raw}

Raw flash remains in small Linux systems, routers and microcontrollers, and beside the main storage of
Android boards, as an SPI NOR chip for the first bootloader. Linux has three layers for it:

- [MTD]{.idx key="flash!MTD"} gives the chip as `/dev/mtd0`: read, write one page, erase one block. The
  partitions come from the device tree, or from the kernel parameter `mtdparts=`.
- [UBI]{.idx key="flash!UBI"} joins the good blocks to a pool of logical blocks, spreads the erases, and
  makes volumes that can be resized.
- [UBIFS]{.idx key="file system!UBIFS"} is the file system on top, with compression and a journal.

```
$ mkfs.ubifs -r rootfs -m 2048 -e 129024 -c 4000 -x zstd -o rootfs.ubifs
$ ubinize -o ubi.img -m 2048 -s 512 -p 128KiB ubi.ini     # adds the headers of UBI
# ubiformat /dev/mtd0 -f ubi.img                          # in the device; keeps the counters
# ubiattach -m 0 && mount -t ubifs ubi0:rootfs /mnt
```

The parameters come from the chip: page, sub-page and block. The logical block is smaller than the
physical block (129024 bytes instead of 131072), because UBI stores two headers in each one. An error here
gives an image that is written without complaint and does not attach. It happened during the preparation
of this chapter: `bad VID header offset 2048, expected 512`.

[JFFS2]{.idx key="file system!JFFS2"}, the older solution, has no index on the chip: it scans it at each
mount. Its place today is NOR flash of a few megabytes, which is too small for UBI.

::: {.history title="From the 2014 course"}
Thirty slides: MTD user modules (NFTL, INFTL, FTL, mtdblock), the build of the mtd-utils, zlib and LZO by
hand, `flash_eraseall` followed by `cat image > /dev/mtd3`, YAFFS2, JFFS2, CRAMFS, ROMFS. The first Android
devices really used raw NAND with [YAFFS2]{.idx key="file system!YAFFS2"}. Android 2.3 and the Nexus S, in
December 2010, moved to eMMC and ext4 [@intro-ext4]. NFTL and DiskOnChip belong to history,
the YAFFS2 code never entered Linux, and the `/dev/mtdblock` device still offers no protection
against a power failure, as the slide said.
:::

## Managed flash: eMMC and UFS {#sec-flash-managed}

| | eMMC 5.1 | UFS 3.1 | UFS 4.x | UFS 5.0 |
|---|---|---|---|---|
| Standard published | 2015 | 2020 | 2022, 2025 | 2026 |
| Bus | 8 bits parallel, one direction at a time | 2 serial lanes, both directions at once | same | same |
| Maximum of the bus | 400 MB/s | 2900 MB/s | 5800 MB/s | 10800 MB/s |
| Commands in parallel | 32, one queue | 32, one queue | several queues | several queues |
| Seen by Linux as | `mmcblk0` | SCSI disks `sda`, `sdb`... | same | same |
| Separate areas | 2 boot, 1 RPMB, up to 4 general | logical units (LUN) | same | same |

: Managed flash for embedded devices [@flash-ufs; @flash-emmc] {#tbl-flash-managed}

The bus is a maximum; the chip behind it, its capacity and its temperature decide the real numbers.
What matters for Android is less the throughput than the behavior with many small requests at the
same time, and there the queues and the two directions of [UFS]{.idx key="flash!UFS"} make the difference.
[eMMC]{.idx key="flash!eMMC"} stays the right choice for a panel or a gateway: it is cheap, and every SoC
boots from it.

Some functions of these chips are used directly by Android:

- **Boot areas.** The first bootloader is in a separate area or LUN, outside of the partition table. Two
  copies exist, and a register or an attribute selects the active one. The updater must know this mechanism
  ([chapter 60](#ch-porting)).
- **RPMB** ([replay protected memory block]{.idx key="flash!RPMB"}): a small area whose writes are
  authenticated with a key and a counter. The TEE stores there what must not return to an older value: the
  versions of the operating system for rollback protection, the counters of wrong passwords.
- **Inline encryption.** The host controller encrypts the data during the transfer
  (`CONFIG_SCSI_UFS_CRYPTO`, `CONFIG_MMC_CRYPTO`), so file-based encryption costs almost nothing.
- **WriteBooster** and the SLC cache of eMMC: a part of the cells is used with one bit, as a fast
  buffer. A benchmark of ten seconds measures this cache. Write several gigabytes to measure the chip.
- **Discard.** Deleted blocks must be announced to the FTL, otherwise it copies dead data forever.
  Android does it in the background (`discard` for f2fs) and with `fstrim` during the idle maintenance of
  `vold`.
- **Health.** The registers tell the consumed life in steps of 10 %. The health HAL gives them to the
  system (`storageInfos` in `dumpsys android.hardware.health.IHealth/default`; the list is empty on the
  virtual device). Record them in the field: they tell which product will die, a year in advance.

## The file systems, measured {#sec-flash-fs}

`examples/47-filesystems` takes a real directory, `/system/bin`, `/system/lib64` and `/system/etc` of the
device (1459 files, 323 MB), and makes ten images of it:

```{.bash include="47-filesystems/images.sh" snippet="images"}
```

A small virtual machine with Linux 7.3 then reads them. The images are in memory, so the first two columns
of times show the cost of the file system itself. In the last column the disk is limited to 250 MB/s, in the
range of an eMMC.

| | Image | Size (MB) | % | Mount (ms) | Read (MB/s) | CPU (ms) | 4 KB at random (µs) | Read, slow disk (MB/s) |
|--|------|---:|--:|---:|---:|---:|---:|---:|
| 1 | ext4 | 354 | 109 | 1.2 | 773 | 100 | 116 | 270 |
| 2 | EROFS | 324 | 100 | 0.3 | 820 | 100 | 84 | 270 |
| 3 | EROFS, lz4 | 182 | 56 | 0.3 | 662 | 320 | 103 | 494 |
| 4 | EROFS, lz4hc | 166 | 51 | 0.2 | 567 | 350 | 79 | 542 |
| 5 | EROFS, lz4hc, 64 KB | 139 | 42 | 0.4 | 813 | 280 | 74 | 636 |
| 6 | SquashFS, lz4 | 136 | 41 | 5.7 | 347 | 310 | 776 | 520 |
| 7 | SquashFS, zstd | 107 | 33 | 5.8 | 196 | 810 | 705 | 312 |
| 8 | SquashFS, xz | 98 | 30 | 1.7 | 28 | 10,040 | 1,760 | 30 |
| 9 | UBIFS, zstd | 152 | 46 | 8.4 | 138 | 2,150 | 31 | - |
| 10 | JFFS2, zlib | 166 | 51 | 162 | 66 | 4,420 | 98 | - |

: The same 323 MB in ten images; one run on a desktop processor {#tbl-flash-measures}

```{.plot caption="Read throughput on a storage of 250 MB/s: a compressed image is faster than the chip" x="0 9 1 image, in the order of the table" y="0 700 100 MB/s" height=5 #fig-flash-plot}
bar slow disk: 1,270 2,270 3,494 4,542 5,636 6,520 7,312 8,30
```

Four lessons:

1. *Compression makes slow storage faster.* The chip delivers 250 MB/s of compressed data, the reader
   receives twice as much. On a fast UFS the advantage in throughput disappears, but the saved space remains.
2. *The algorithm decides the cost.* xz makes the smallest image and is twenty times slower to read. It is
   a format for downloads, not for a root file system.
3. *Random reads separate EROFS from SquashFS.* The page fault of a program needs 4 KB. SquashFS
   decompresses a block of 128 KB for it; [EROFS]{.idx key="file system!EROFS"} compresses to clusters of
   fixed *output* size, 4 KB by default, and reads one or two of them. This is the reason of its existence: a
   compressed file system without a penalty for the start of applications.
4. *UBIFS mounts quickly, JFFS2 does not*, and the difference grows with the size of the chip.

The machine was doing other work during these runs, and the times vary by 20 or 30 % from one to the next:
read the orders of magnitude, not the last digits. They do not predict a phone either, where a small core
decompresses several times more slowly. Repeat the measurement on your board with your images.

### What Android 17 uses {#sec-flash-android}

```
$ adb shell mount | grep -E "erofs|f2fs|ext4"
/dev/block/dm-9 on / type erofs (ro,seclabel,...,cache_strategy=readaround)
/dev/block/dm-13 on /vendor type erofs (ro,seclabel,...)
/dev/block/vda6 on /metadata type ext4 (rw,seclabel,nosuid,nodev,noatime)
/dev/block/dm-17 on /data type f2fs (rw,lazytime,...,background_gc=on,discard,...)
/dev/block/loop0 on /apex/com.android.wifi@372899999 type ext4 (ro,dirsync,...)
...
```

| Content | File system | Reason |
|---|---|---|
| `/system`, `/vendor`, `/product`, `*_dlkm` | EROFS, LZ4 | read only, protected by `dm-verity`; smaller, fast random reads |
| `/data` | f2fs | small synchronous writes; encryption, checkpoints, atomic writes |
| `/metadata` | ext4 | small; needed before `/data` is decrypted, and by the updates |
| APEX modules | ext4 or EROFS image in a file | mounted from the APEX file |
| SD card, USB drive | FAT32, exFAT | exchange with other systems |
| `/dev`, `/mnt`, `/apex` | tmpfs | created at each boot |
| Ramdisk | cpio, LZ4 | loaded by the bootloader; replaced by `/system` |

: File systems of Android 17 {#tbl-flash-android}

For EROFS, the makefiles of the product choose the type (`BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := erofs`), the
compressor (`BOARD_EROFS_COMPRESSOR`, by default `lz4hc`), and the largest cluster
(`BOARD_EROFS_PCLUSTER_SIZE := 65536`) [@flash-erofs]. The table shows what the last one gives: 27 MB on this
directory. Only LZ4 is possible with the GKI 6.18, since the other algorithms are disabled in its
configuration. The virtual device adds a file of hints that excludes one kind of file from the compression:

```
$ cat device/google/cuttlefish/shared/erofs_compress_hints.txt
0 .*\.apex$
```

An APEX is an image itself. Stored without compression, it can be mounted without a copy.

::: tip
Compare the size of your partitions with `lpdump` before you order a bigger chip. Two hundred
megabytes saved in `super` are saved twice in a device with a full A/B system.
:::

## One byte written by the application {#sec-flash-write}

Reads do not wear flash. Writes do, and the number of bytes that reach the cells is larger than
what the application wrote. The ratio is the [write amplification]{.idx key="flash!write amplification"}. It has
three factors:

```{.stack caption="Three levels multiply the writes" #fig-flash-amplification}
Application [blue]: 100 bytes added to a file, then `fsync()` *2 | SQLite: page, journal
-- a page of 4 KB is the smallest write --
File system [green]: data block | inode, node | journal or checkpoint | cleaning
-- 4 KB sectors --
Controller [orange]: copy of the valid pages before an erase | wear leveling
```

The example measures the second level: one thousand writes of 4 KB, each followed by `fsync()`, and the
counter of sectors in `/sys/class/block/*/stat` before and after:

```
ext4 | sync 1000 x 4 KB, 24.0 KB written per write
f2fs | sync 1000 x 4 KB, 8.1 KB written per write
```

ext4 writes the data, then a transaction in its journal: descriptor, metadata blocks, commit block.
Later it writes the metadata again at its final place. [f2fs]{.idx key="file system!f2fs"} is
log-structured: it writes the data block and one *node* block, which contains the address of the data, to
the end of its logs. After a power failure it finds the nodes marked by `fsync()` and restores the files.

This is why the data of the user are on f2fs. Applications of Android are clients of
SQLite and of small XML files, and call `fsync()` all the time. Two extensions go further. SQLite
is compiled in Android with `SQLITE_ENABLE_BATCH_ATOMIC_WRITE`: it asks f2fs for *atomic writes*. The pages
of a transaction become all visible, or none, and the rollback journal is not necessary. And f2fs separates hot, warm and cold data in six logs, so that
blocks with the same lifetime die together and the cleaning has little to copy. The device shows
that this is used:

```
$ adb shell su root cat /sys/fs/f2fs/dm-17/committed_atomic_block
2811
```

### Calculate the life of the storage {#sec-flash-endurance}

The data sheet gives the endurance as a number of terabytes written (TBW), for a given pattern. The
calculation takes one line:

```
life = TBW of the chip / (bytes per day x amplification of the file system)
```

An example with a product that logs: 200 bytes, ten times per second, each with `fsync()`. This is 173 MB per
day for the application. The disk receives 4 KB of data and 4 KB of node each time, 7 GB per
day, and more than 2.5 TB per year; a small eMMC with 20 TBW is dead in eight years without
any other activity, and in much less if its FTL is not good with small writes. The same log, collected
in memory and written every minute, takes about 0.2 GB per day. No choice of chip or file system replaces this
change in the application.

Measure it on the real product, over several days:

- `/sys/fs/f2fs/<device>/lifetime_write_kbytes`: written by the file system since it was formatted;
- `/proc/diskstats`: written to the disk, by partition;
- `/proc/uid_io/stats`: by application; `dumpsys storaged` keeps a history by hour;
- the health registers of the chip: what the controller did with it.

::: warning
Do not put swap on flash "because the board has little memory". The slide of 2014 already discouraged it.
Android compresses memory in RAM with zram ([chapter 32](#ch-memory)); a writeback of cold pages to
`/data` exists, with a daily limit, for devices that can afford it.
:::

## Zoned storage {#sec-flash-zoned}

The FTL and f2fs do the same work: both write logs, both clean. Two cleaners, one on top of the other,
multiply their amplification. [Zoned storage]{.idx key="flash!zoned storage"} removes one of them. The device is
divided in zones that must be written from the beginning to the end, and reset as a whole; the host
decides what goes together, and the FTL becomes almost empty. UFS received it with version 4.1.

The support is in AOSP. The `fstab` declares the zoned device
(`device=zoned:/dev/block/...`, parsed in `system/fs/fs_mgr/libfstab/fstab.cpp`), `vold` formats f2fs with
its zoned mode (`-m`, `system/vold/fs/F2fs.cpp`), and f2fs maps its sections to the zones. The conventional
part of the storage keeps the metadata of the file system, and can be lent to it through *device
aliasing* files. The virtual device has an ordinary disk (`/sys/block/vda/queue/zoned` says `none`), so nothing
of this was tested here. For a new product, ask the supplier of the chip for the firmware and for the
minimum kernel; both must be made for each other.

## Replace a system that runs {#sec-flash-live}

A read-only image cannot be replaced while it is mounted. The course listed the solutions of its time: copy
file by file with `rsync`, install packages with `dpkg` or RPM, reload the whole flash with `netflash`. None is
safe against a power failure in the middle, and after a year no two devices contain the same files.

Android chose the opposite: the image is never modified, the new one is written beside it and selected at the
next boot, and the old one stays until the new one has proved that it works. The changes are stored in
compressed snapshots in `/data` ([chapter 53](#ch-updates)). An APEX module is replaced in the same way, one
file for another ([chapter 33](#ch-packages)).

::: {.history title="From the 2014 course"}
The course compared five images of one BusyBox root file system of 3 to 4 MB. The order has
not changed in fifteen years: an uncompressed image is the largest, SquashFS the smallest. The size of the
subject has: `/system` alone, 1.1 GB, is now three hundred times larger.
:::

## Choosing {#sec-flash-choice}

| Situation | Choice |
|---|---|
| Android product with a display | UFS, or eMMC for a low price; EROFS, f2fs |
| Android device that writes all day (camera, recorder) | UFS with a known TBW; separate partition or SD card for the recordings; no `fsync()` per record |
| Small Linux system beside Android (microVM) | EROFS or SquashFS image, no writable partition |
| Linux without Android, raw NAND | UBI with UBIFS, or a SquashFS on a UBI block volume |
| SPI NOR of the bootloader | no file system: fixed offsets, two copies |
| Data that must survive a factory reset | small ext4 partition, or the RPMB; never `/data` |

: Decisions {#tbl-flash-choice}

::: exercises
1. Run `examples/47-filesystems` with a directory of your product. Which cluster size of EROFS gives the
   best compromise for your processor? Add 16 KB to the list.
2. Limit the disk to 1500 MB/s and 100000 requests per second. Which conclusion of the text is no longer
   true?
3. Measure the write amplification of `dd if=/dev/zero of=/data/local/tmp/x bs=4096 count=1000`, with and
   without `conv=fsync`, on the virtual device, with `/proc/diskstats`. Explain the difference with the example.
4. Your application writes 50 MB per day in one SQLite database, by 40 transactions per minute. Estimate the
   written volume per year, then verify with `dumpsys storaged`.
5. Why is `/metadata` not on f2fs, and why must it be mounted before `/data`?
6. A customer wants to keep a calibration file across factory resets. Give two solutions, and what each one
   needs in the partition table, the `fstab` and the SELinux policy.
7. Find in the data sheet of an eMMC the registers for the consumed life (`EXT_CSD`), and the files that the
   Linux driver makes of them. Which HAL reads them?
:::
