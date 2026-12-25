# Images and Partitions {#ch-images}

The result of a build is a directory of image files, and each of them goes into a partition of the device. This chapter
opens them. It describes the formats down to the bytes, because sooner or later a board does not start, and the question
is then very concrete: is the right kernel in this file, is this partition at the right place, does this signature
match?

Every format is decoded twice. The example `09-images` contains `aimg.py`, a program of 400 lines that
only uses the standard library of Python, and `aimg.sh`, which does the same with `od`, `dd`, and `openssl`. The images are those of
the virtual device on which this book was tested, Android 17 QPR2, and the results are compared with the
tools of AOSP. [Chapter 2](#ch-arch) says who owns each partition, [chapter 59](#ch-flash) why the file systems are
what they are, and [chapter 53](#ch-updates) how an update replaces them.

## From out/ to the partitions {#sec-images-list}

![Images and packages of a build](figures/ch09-outputs.pdf){#fig-images-outputs width=80%}

| File in `out/target/product/NAME` | Content | Format |
|---|---|---|
| `boot.img` | the kernel (GKI), nothing else | boot image, version 4 |
| `init_boot.img` | the generic ramdisk: the first stage of `init` | boot image, version 4 |
| `vendor_boot.img` | ramdisks of the vendor, device tree, command line, bootconfig | vendor boot image, version 4 |
| `dtbo.img` | overlays of the device tree, on Arm boards | DTBO table |
| `system.img`, `vendor.img`, `product.img`... | file systems, read-only | EROFS or ext4, with a hash tree |
| `super.img` | all of the previous line, with a table | liblp |
| `vbmeta.img`, `vbmeta_system.img`... | hashes and signatures | AVB |
| `userdata.img` | an empty `/data` | F2FS or ext4 |
| `recovery.img` | the recovery, on devices with a partition for it; elsewhere it is in `vendor_boot` | boot image |

: The images of a build, and their formats {#tbl-images-files}

The [partition table]{.idx key="partition table (GPT)"} of the storage, a GPT, is not made by Android on most boards. It comes from the tools of the
chip vendor, and its names must match those of `fstab` ([chapter 12](#ch-products)). The device shows them as symbolic
links. Partitions that exist twice, for the slots A and B, have a suffix:

```console
# ls -l /dev/block/by-name                                      (columns removed)
boot_a -> /dev/block/vda1          super -> /dev/block/vda10
boot_b -> /dev/block/vda2          userdata -> /dev/block/vda11
init_boot_a -> /dev/block/vda4     vbmeta_a -> /dev/block/vda12
metadata -> /dev/block/vda6        vbmeta_system_a -> /dev/block/vda14
misc -> /dev/block/vda7            vendor_boot_a -> /dev/block/vda20
```

There is no `system_a` in this list. It is inside `super`, as we shall see.

::: {.history title="From the 2014 course"}
In 2014, three images were enough: `boot.img` (kernel and ramdisk with the whole `init` and its files), `system.img`, and
`userdata.img`, with `recovery.img` and `cache.img` beside them, in YAFFS2 or ext4. `system.img` contained the HALs and the firmware of the
vendor. The division in more than fifteen partitions follows the division of responsibilities: Treble (2017), dynamic partitions
(2019), GKI (2020), and `init_boot` (2022).
:::

### What the partitions contain

The root directory of the running system is that of `system.img`. The other partitions are mounted in it. The content follows
the same scheme everywhere: a partition can have the directories `bin`, `lib64`, `etc`, `app`, `priv-app`, `framework`,
`apex`, `overlay`, and `media`. The [table](#tbl-images-tree) gives the sizes on our device.

| Directory of `/system` | MiB | Content |
|---|---:|---|
| `apex` | 517 | the modules of Mainline, compressed or not: ART, media, Wi-Fi... ([chapter 53](#ch-updates)) |
| `fonts` | 280 | mostly Chinese, Japanese, and Korean |
| `lib64` | 114 | native libraries of the platform |
| `framework` | 103 | `framework.jar`, `services.jar`, `framework-res.apk`, and their compiled code |
| `app`, `priv-app` | 61 | applications of the platform; those of `priv-app` can have privileged permissions |
| `bin` | 43 | daemons and commands; `toybox` provides 200 of them |
| `etc` | 4 | `init/*.rc`, `selinux/`, `vintf/`, `permissions/`, `security/` (certificates) |

: Content of `/system` on the device {#tbl-images-tree}

`/product` contains 243 MiB of applications, and `/vendor` 249 MiB of APEX modules, which hold the HALs: on this device,
the traditional `/vendor/bin/hw` is almost empty.

The only large partition that is written is `/data`:

| Directory of `/data` | Content |
|---|---|
| `app` | the APK files of the installed applications, with their libraries and compiled code |
| `user/0`, `user_de/0` | private data of the applications for user 0: encrypted by the credential; or available before the first unlock. `data/data` is the old name of the first |
| `media/0` | the shared storage, seen by applications as `/storage/emulated/0` |
| `system`, `misc` | state of the framework (packages, settings, accounts) and of the native daemons |
| `apex` | modules that were updated |
| `vendor` | state of the vendor processes, which cannot write anywhere else |
| `local/tmp` | work directory of `adb shell`, the only place where it can execute a file |
| `tombstones`, `anr` | reports of native crashes, and of applications that did not respond |

: The writable partition {#tbl-images-data}

## Boot images {#sec-images-boot}

The bootloader does not know any file system. It reads simple containers. A
[boot image]{.idx key="boot image!header"} begins with a header of one page, then come the parts, each aligned on 4096 bytes:

```{.stack caption="boot.img, init_boot.img, and vendor_boot.img. Each part begins on a new page" #fig-images-boot}
boot.img [blue]: header v4 | kernel *3 | AVB hash and footer
init_boot.img [blue]: header v4 | generic ramdisk (LZ4) *3 | AVB hash and footer
vendor_boot.img [green]: header v4 | ramdisk fragments *2 | device tree | fragment table | bootconfig | AVB
```

The decoder fits on one screen [@boot-header]:

```{.python include="09-images/aimg.py" snippet="boot"}
```

The bash version reads the same fields with [`od`]{.idx key="od, reading binary files"}. The four functions below are all it needs, for any
binary format:

```{.bash include="09-images/aimg.sh" snippet="read"}
```

Applied to the images of the device:

```console
$ ./aimg.py info init_boot.img
boot image, header version 4
  Android 17.0.0, patch level 2026-12
  cmdline:
  ramdisk    offset      4096 size   3310551  lz4
vbmeta, SHA256_RSA4096, key 2597c218aae4, rollback index 1796428800, flags 0
  hash      init_boot 3317760 bytes sha256 10f0b586bcd59a4d
...
$ ./aimg.py info vendor_boot.img
vendor boot image, header version 4
  cmdline: printk.devkmsg=on audit=1 panic=-1 8250.nr_uarts=1 binder.impl=rust ... bootconfig
  platform   offset      4096 size  20532481  lz4
  dtb        offset  20537344 size        72  device tree
  bootconfig offset  20541440 size       117  data
```

The header changed with the architecture. When you port an old board, the version tells what to expect:

| Version | Since | What it introduced |
|---|---|---|
| 0 | first release | kernel, ramdisk, second stage; page size in the header |
| 1 | Android 9 | DTBO or ACPIO for the recovery of non-A/B devices |
| 2 | Android 10 | the device tree in the image |
| 3 | Android 11 | GKI: vendor parts move to `vendor_boot`; pages of 4096 bytes |
| 4 | Android 12 | several vendor ramdisks, `bootconfig`; Android 13 moves the generic ramdisk to `init_boot` |

: Versions of the boot image header {#tbl-images-versions}

A device that launches with a recent Android uses version 4. The bootloader concatenates the ramdisks in memory, first those of the
vendor, then the generic one, and appends the bootconfig ([chapter 17](#ch-boot)). `androidboot.*` parameters are in
`bootconfig` and appear in `/proc/bootconfig`, no longer in `/proc/cmdline`.

### Taking apart and putting together

In AOSP, `unpack_bootimg` and `mkbootimg` do this work. The useful option of the first is `--format=mkbootimg`: it prints the arguments that rebuild exactly the same image. The script `repack.sh`
uses it to add files to the generic ramdisk:

```{.bash include="09-images/repack.sh" snippet="repack"}
```

The ramdisk is a series of [cpio]{.idx key="cpio archive"} archives in the format `newc`, compressed with LZ4. The kernel only
accepts the old "legacy" frame of LZ4: hence the option `-l`. No step needs root.

Before you flash such an image, try it without a device. [QEMU]{.idx key="QEMU!trying a ramdisk"} starts the kernel with both ramdisks, and `init` opens a shell
before it needs any partition (`androidboot.first_stage_console=1`, [chapter 18](#ch-init)):

```{.bash include="09-images/try-ramdisk.sh" snippet="try"}
```

```console
$ file=system/etc/ramdisk/build.prop
$ mkdir -p files/$(dirname $file)
$ ./try-ramdisk.sh init_boot.img "cat /$file" > files/$file
$ echo "ro.bootimage.opal=hello" >> files/$file
$ ./repack.sh files new.img
$ ./try-ramdisk.sh new.img "tail -n 2 /$file"
# end of file
ro.bootimage.opal=hello
```

The answer comes in less than two seconds. A ramdisk that does not unpack, a module that crashes, a wrong path: this is the cheapest place to find them.

The same image then starts the whole system. `test-boot.sh` gives it to a second virtual device. The bootloader notices that the key is
not the one of the product, and continues because it is unlocked:

```console
$ cvd.sh log kernel | grep init_boot_a
avb_slot_verify.c:822: ERROR: init_boot_a: Public key used to sign data does not match key in
chain partition descriptor.
ANDROID: Loading ramdisk from "init_boot_a", partition 4.
$ adb shell getprop ro.bootimage.opal
hello
```

::: warning
Our first attempt started without any error, and without the property. One line in the kernel log explained it: `init: Couldn't load property file
... Skipping insecure file`. `init` ignores a property file or an `.rc` file that the group or others can write, and our `umask` had
produced the mode `0664`. This is why `repack.sh` corrects the modes. On a device, look for this message when a file of `init` seems to have no effect.
:::

## Super and logical partitions {#sec-images-super}

The size of `/system` changes at every release, while a partition table is fixed for the life of the
device. Dynamic partitions solve this: one physical partition, [`super`]{.idx key="super partition!format"}, contains
a small table that says where each [logical partition]{.idx key="partition!logical, format"} is. It is the idea of LVM, reduced to
what a boot needs: read-only maps, a fixed place, checksums, and one copy of the table for each slot.

```{.stack caption="super, from the first byte. The geometry and the metadata exist twice, against damage" #fig-images-super}
0 [gray]: reserved, 4 KiB | geometry | copy of the geometry
12 KiB [yellow]: metadata of slot 0 | metadata of slot 1 | metadata of slot 2 | backup copies
1 MiB [green]: product_a | system_a *3 | system_b | system_ext_a | vendor_a | free space *2
```

```{.python include="09-images/aimg.py" snippet="super"}
```

Each partition is a list of [extents]{.idx key="extent (liblp)"}: a length in sectors of 512 bytes, and a first sector. On our device:

```console
$ ./aimg.py info super.img
super image, metadata 10.2, 3 slots of 65536 bytes, checksums ok
  product_a          279.4 MiB  2048+572232
  product_b            0.0 MiB  -
  system_a          1140.1 MiB  575488+2335024
  system_b             4.3 MiB  2912256+9000
  system_ext_a       229.5 MiB  2922496+470192
...
  vendor_a           270.2 MiB  3416064+553376
...
  group google_system_dynamic_partitions_a   6528.0 MiB
  group google_vendor_dynamic_partitions_a   1404.0 MiB
  used 1935.2 of 8192.0 MiB
```

The partitions `_b` are empty: with Virtual A/B, the second slot only exists during an update. The exception, `system_b`,
holds files compiled in advance, which the first boot copies to `/data`. A [group]{.idx key="partition!group"} limits the
total size of its partitions, so that the platform and the vendor, who update separately, cannot take the space of each other.

On the device, `init` reads this table and gives it to the device-mapper of the kernel. The numbers are the same:

```console
# dmctl table system_a
0-2335024: linear, 253:10 575488
```

`lpdump` prints the metadata on the device, and our test compares both. To build a small `super` by hand,
`lpmake` takes the sizes, groups, and files:

```bash
lpmake --metadata-size 65536 --metadata-slots 2 --device super:16777216 --group opal:8388608 \
    --partition odm_a:readonly:520192:opal --image odm_a=odm.img --sparse --output super.simg
```

## Sparse images {#sec-images-sparse}

An image of 8 GiB that is mostly empty should not be copied byte by byte. The [sparse format]{.idx key="sparse image"} of Android describes it as a
sequence of chunks of whole blocks:

| Chunk | Type | Data in the file | Meaning |
|---|---|---|---|
| raw | `0xCAC1` | all the blocks | copy them |
| fill | `0xCAC2` | 4 bytes | repeat this value |
| don't care | `0xCAC3` | nothing | skip: any content is accepted |
| CRC32 | `0xCAC4` | 4 bytes | checksum of the data until here |

: The four kinds of chunks {#tbl-images-sparse}

```{.python include="09-images/aimg.py" snippet="sparse"}
```

```console
$ ./aimg.py info super.simg             # made by lpmake above: 721 KB for 16 MiB
sparse image, 7 chunks, 4096 blocks of 4096 bytes
  fill              1 blocks
  raw              66 blocks
  don't care      189 blocks
  raw             109 blocks
...
```

`simg2img` and `img2simg` convert in both directions. A sparse image is a file *for a tool*: `fastboot` sends it, and the device
writes the blocks. If you copy it with `dd`, the partition contains the chunks and nothing can mount it; this is a classic mistake, and
the magic number `3a ff 26 ed` at the beginning of the partition reveals it. `fastboot` also uses the format in the other
direction: an image larger than the memory that the device reserves (`fastboot getvar max-download-size`) is cut into several sparse images,
which are sent one after another.

## The file systems {#sec-images-fs}

The partitions of the system are in [EROFS]{.idx key="EROFS!images"}, a read-only file system that compresses with LZ4 ([chapter 59](#ch-flash) measures it). Without root, you can extract one from `super` and read it:

```console
$ ./aimg.py extract super.img vendor_a vendor.img
$ fsck.erofs --extract=vendor vendor.img            # erofs-utils, no root needed
$ sudo mount -o loop,ro vendor.img /mnt             # or mount it, as root
```

What makes these images different from an ordinary `mkfs` is what is written with each file: its owner, its mode, its capabilities, and its
SELinux label. None of it can be read from the staging directory, where everything belongs to the user who builds. It comes from three
sources:

- the table in `system/core/libcutils/fs_config.cpp`, for example `0750 root:shell` with the capabilities `SETUID` and `SETGID` for `run-as`;
- `config.fs` files of the device (`TARGET_FS_CONFIG_GEN`), for its own users and files;
- the `file_contexts` of the SELinux policy ([chapter 49](#ch-selinux)).

All dates are identical, 2009-01-01 on our device: two builds of the same sources must give the same bytes. An incremental update is small only
if this is true.

This explains a common surprise. After `chmod +x` in the source tree, the file on the device still has another mode: the build takes it from
the table, not from your disk.

## Verified boot data {#sec-images-avb}

[Android Verified Boot]{.idx key="Verified Boot!vbmeta format"} (AVB) must prove that each partition is the one that the manufacturer signed. The proof is a small
structure, `vbmeta`, with three blocks: a header of 256 bytes, an authentication block (a hash and its signature), and an
auxiliary block (the public key and a list of descriptors) [@avb-readme]. Numbers are big-endian, unlike in the other formats.

A `vbmeta` structure is either alone in a partition, or at the end of another image. In the second case, a footer of 64 bytes at the very end of the
partition says where it is. A descriptor is one of the following:

| Descriptor | Content | Used for |
|---|---|---|
| hash | SHA-256 of the whole image, with a salt | small partitions, read entirely before use: `boot`, `vendor_boot` |
| hashtree | root of a tree of hashes, position of the tree and of the error correction | large partitions, verified block by block by dm-verity |
| chain | name of a partition, its public key, a rollback index | partitions signed by somebody else, or updated separately |
| property | a name and a value | fingerprint and security patch level |
| cmdline | text | parameters for the kernel (old devices) |

: Descriptors of a vbmeta structure {#tbl-images-descriptors}

![The chain of trust of the device](figures/ch09-chain.pdf){#fig-images-chain width=92%}

The command `verify` of our program follows this chain as a bootloader does. The arithmetic of RSA is one line of Python:

```{.python include="09-images/aimg.py" snippet="verify"}
```

```console
$ ./aimg.py verify vbmeta.img
vbmeta: signature ok, SHA256_RSA4096, key 2597c218aae4, rollback index 1796428800
  boot: signature ok, SHA256_RSA4096, key 2597c218aae4, rollback index 1796428800
    boot: hash of 26746880 bytes ok
  init_boot: signature ok, SHA256_RSA4096, key 2597c218aae4, rollback index 1796428800
    init_boot: hash of 3317760 bytes ok
  vbmeta_system: signature ok, SHA256_RSA4096, key 2597c218aae4, rollback index 1796428800
    product: root of the hash tree ok (sha256)
    system: root of the hash tree ok (sha256)
    system_ext: root of the hash tree ok (blake2b-256)
...
```

Change one byte of `init_boot.img`, and the line becomes `init_boot: hash of 3317760 bytes WRONG`. The signature is still right, because it
protects the hash, not the image.

For the large partitions, the program only checks the root of the tree. The rest is the work of the kernel. `init` gives it the same root, and each block
is verified when it is read; the value `0896116d...` below is the one that `aimg.py info vbmeta_system.img` prints:

```console
# dmctl table system-verity
0-2291136: verity, 1 254:1 254:1 4096 4096 286392 286392 sha256 0896116d30384c81... cd7ff215...
    10 restart_on_corruption ignore_zero_blocks use_fec_from_device 254:1 fec_blocks 288649 ...
```

The numbers can be read: 286392 blocks of 4096 bytes of data, and the tree behind them, in the same partition. A tree of SHA-256 hashes needs 32
bytes for each block of 4096, so it adds 0.8% to the size; the error correction adds the same amount.

The key of this device, `2597c218aae4`, is the public test key of AOSP, so these signatures prove nothing about the origin. The bootloader
is unlocked and says it: the property `ro.boot.verifiedbootstate` is `orange`. The signature of a product, the state of the bootloader, and the
protection against old versions are in [chapter 51](#ch-keys).

## Packages of a release {#sec-images-packages}

Images are for developers. A release process works with another file, the [target files]{.idx key="target files package"} archive, made by
`m target-files-package` or `m dist`. It contains all the installed files, all the images, and in `META/` everything that is necessary to
produce the images again. Three tools take it as their input ([figure](#fig-images-outputs)):

```bash
sign_target_files_apks -o -d ~/keys/opal opal-target_files.zip signed-target_files.zip
img_from_target_files signed-target_files.zip opal-img.zip                # for "fastboot update"
ota_from_target_files signed-target_files.zip opal-ota.zip                # for the updater
```

**Keep the target files of each release that you publish**, on two sites. Without that of the version *n*, you can never make an incremental update from
it. Keep `opal-symbols.zip` too, or the crash reports of this version stay unreadable. [Chapter 54](#ch-ota) opens the archive and follows it
until the device.

::: exercises
1. Run `./aimg.py info` on the `boot.img` of a device or a GSI that you can download. Which version is the header, and which format does the kernel
   have? Find the Linux version in it (`strings`, or `extract-ikconfig` for a kernel with its configuration).
2. In `unsparse()`, what happens if the raw image is written over a partition that contained other data, and a chunk is "don't care"? Is it a
   problem?
3. Calculate the size of the hash tree of `system` by hand: 286392 blocks, 128 hashes in each block of the tree. How many levels are there? Compare
   with the difference between the size of the partition and that of the image.
4. Extend `aimg.py verify` with an option that checks *all* the leaves of the hash tree of a partition. How long does it take for `odm`, and for
   `system`?
5. Take `vendor_boot.img` apart. Which kernel modules must be loaded before the partition `super` can be read, and why are they not in
   `/vendor_dlkm`?
6. Add a second partition, `vendor_a`, to the `lpmake` command of this chapter, with a group too small for it. What is the message?
7. A board displays only its logo after `dd if=super.img of=/dev/mmcblk0p12`. The first bytes of the partition are `3a ff 26 ed`. Explain, and give the
   correct command.
:::
