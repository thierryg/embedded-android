---
title: fastboot
subtitle: write images, from the bootloader or from fastbootd
version: Android 17, December 2026
number: 2
size: 8.2
---

## Two programs, one protocol

| Command | Meaning |
|---|---|
| `adb reboot bootloader` | fastboot of the bootloader: physical partitions, lock, `boot`, `oem` |
| `adb reboot fastboot` | fastbootd, in the recovery image: logical partitions, `fetch`, `gsi` |
| `fastboot reboot fastboot` | from the bootloader to fastbootd |
| `fastboot reboot bootloader` | the opposite |
| `fastboot getvar is-userspace` | `yes`: fastbootd |
| `fastboot reboot` | start Android |
| `fastboot reboot recovery` | recovery, if the bootloader knows the word |

## Which device

| Command | Meaning |
|---|---|
| `fastboot devices [-l]` | USB devices; network devices are not listed |
| `fastboot -s SERIAL cmd` | or `ANDROID_SERIAL`, `FASTBOOT_DEVICE` |
| `fastboot -s tcp:HOST[:PORT] cmd` | also `udp:`; default port 5554 |
| `timeout 60 fastboot ...` | fastboot waits forever when no device is there |

## Read

| Command | Meaning |
|---|---|
| `fastboot getvar all` | all the variables, on stderr |
| `getvar product` | board; compare it before you write |
| `getvar unlocked` | may partitions be written |
| `getvar current-slot`, `slot-count` | A/B slots |
| `getvar has-slot:boot` | does the partition have slots |
| `getvar slot-successful:a` | also `slot-unbootable:a`, `slot-retry-count:a` |
| `getvar partition-size:system_a` | size in bytes, hexadecimal |
| `getvar is-logical:system_a` | is it inside `super` |
| `getvar max-download-size` | larger images are cut in sparse pieces |
| `getvar snapshot-update-status` | `none`, `snapshotted`, `merging` |
| `fastboot fetch vendor_boot_a out.img` | copy a partition; fastbootd: `vendor_boot` and `super` only |

> `getvar` returns the status 0 even when it prints FAILED. Test the text. Some bootloaders answer OKAY for a partition that does not exist: ask for its size first.

## Write

| Command | Meaning |
|---|---|
| `fastboot flash PART [FILE]` | without FILE: from `$ANDROID_PRODUCT_OUT` |
| `fastboot flashall` | all the images of the build |
| `fastboot update FILE.zip` | all the images of a package |
| `fastboot flash vendor_boot:NAME ramdisk.img` | replace one ramdisk fragment |
| `fastboot flash:raw boot KERNEL [RAMDISK]` | make a boot image, then write it |
| `fastboot boot boot.img` | start an image from memory, write nothing |
| `fastboot erase PART` | erase |
| `fastboot format:f2fs:SIZE PART` | create an empty file system |

## Options of the writing commands

| Option | Meaning |
|---|---|
| `-w` | erase `userdata` and `metadata` |
| `--slot SLOT` | `a`, `b`, `all`, `other` |
| `--set-active[=SLOT]` | slot of the next start |
| `--skip-reboot` | stay in fastboot at the end |
| `--skip-secondary` | flashall: leave the other slot |
| `-S 256M` | size of the pieces |
| `--disable-verity` | with `flash vbmeta`: no dm-verity |
| `--disable-verification` | with `flash vbmeta`: no verification at all |
| `--exclude-dynamic-partitions` | leave `super` |
| `--disable-super-optimization` | write logical partitions one by one |
| `--disable-fastboot-info` | ignore `fastboot-info.txt` |
| `--fs-options=casefold,projid,compress` | for the file systems it creates |
| `--force` | continue despite some checks |
| `-v`, `--unbuffered` | details; messages at once |

## Slots and logical partitions (fastbootd)

| Command | Meaning |
|---|---|
| `fastboot set_active b` | also in the bootloader |
| `create-logical-partition NAME SIZE` | in `super`; SIZE in bytes |
| `resize-logical-partition NAME SIZE` | flash also resizes |
| `delete-logical-partition NAME` | gives its place back to `super` |
| `wipe-super [super_empty.img]` | new empty table: flash everything after |
| `snapshot-update cancel` | drop an unfinished OTA; may need a flash |
| `snapshot-update merge` | finish an OTA in the state merging |
| `gsi status`, `gsi disable`, `gsi wipe` | system installed by DSU |

## Lock (bootloader)

| Command | Meaning |
|---|---|
| `flashing get_unlock_ability` | 1: "OEM unlocking" is enabled |
| `flashing unlock` | **erases all user data**; confirm on the device |
| `flashing lock` | **erases the data**; only with images signed for this device |
| `flashing unlock_critical` | partitions of the bootloader; also `lock_critical` |
| `oem ...` | depends on the vendor: `oem device-info`, `oem unlock CODE` |

> Never lock with your own images unless the device verifies them with your key. A locked device that does not start may be lost.

## Danger

| Partition or command | Meaning |
|---|---|
| `bootloader`, `radio`, `xbl`, `tee`... | wrong image: only the ROM of the chip can help |
| `persist`, `efs`, `nvram`... | calibration and identity: copy them first |
| `erase metadata` | data and unfinished updates are lost |
| `boot`, `system`, `vendor`, `vbmeta` | safe: flash again |

## Make images for boot

| Option | Meaning |
|---|---|
| `--cmdline`, `--base`, `--page-size` | with `boot` or `flash:raw` |
| `--header-version`, `--dtb FILE` | version 2 needs a device tree |
| `--os-version`, `--os-patch-level` | checked by some bootloaders |

## Recipes

```
# all of the tree, keep the data
adb reboot bootloader; timeout 600 fastboot flashall
# one logical partition
adb reboot fastboot
timeout 120 fastboot flash vendor && fastboot reboot
# development board: no verification
fastboot --disable-verity --disable-verification \
         flash vbmeta vbmeta.img
# stop on the wrong board
p=$(fastboot getvar product 2>&1 | sed -n 's/^product: //p')
[ "$p" = opal ] || exit 1
```

`fastboot-info.txt`, order of `flashall`:

```
version 1
flash boot
flash --apply-vbmeta vbmeta
reboot fastboot
update-super
flash super
if-wipe erase userdata
```
