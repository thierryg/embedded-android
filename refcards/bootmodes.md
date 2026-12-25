---
title: Boot modes and rescue
subtitle: ways to start, keys, what to do when a device does not start
version: Android 17, December 2026
number: 16
size: 8.2
---

## The modes

| Mode | Meaning |
|---|---|
| normal | `/system`, everything |
| bootloader, "fastboot mode" | no Android: physical partitions, lock, slots |
| recovery | small system in `vendor_boot` or `recovery`: updates, erase |
| fastbootd | the same system: logical partitions |
| sideload, rescue | recovery that waits for a package on USB |
| charger | device off, charger connected: only a battery is drawn |
| safe mode | without the applications that the user installed |
| DSU | another system, in a file of `/data` |
| ROM of the chip | USB protocol of the vendor: nothing else is needed |

## How to go there

| Command | Meaning |
|---|---|
| `adb reboot bootloader` | also `reboot bootloader` on the device (root) |
| `adb reboot fastboot` | fastbootd; from the bootloader: `fastboot reboot fastboot` |
| `adb reboot recovery` | from the bootloader: `fastboot reboot recovery`, or its menu |
| `adb reboot sideload` | then `adb sideload ota.zip` |
| `adb reboot sideload-auto-reboot` | restarts at the end |
| `adb reboot quiescent` | normal start, screen off |
| `adb shell reboot -p` | stop; also `svc power shutdown` |
| `setprop persist.sys.safemode 1`, reboot | safe mode, once (root) |
| `gsi_tool enable -s`, reboot | the DSU system, once (root) |
| `adb reboot edl` | only on some Qualcomm devices |

## Keys

| Keys | Meaning |
|---|---|
| Power 10 to 30 s | hardware restart: does not need Android |
| Volume Down while starting | bootloader, on Pixel and many others |
| Volume Up while starting | recovery, on many others |
| Volume keys and USB cable, device off | download mode of the chip, on many devices |
| Volume Down during the boot animation | safe mode |
| Power + Volume Down | screenshot, in Android |
| Power + Volume Up | power menu, in Android |

> Each manufacturer decides the keys of its bootloader. Yours too: write them on the board, and test them with a bootloader that does not find Android.

## In the bootloader

| Action | Meaning |
|---|---|
| Volume keys, then Power | move in the menu; confirm |
| `fastboot getvar all` | product, lock, slots, partitions |
| `fastboot continue` | go on with the boot |
| `fastboot --set-active=other` | start the other slot |

## In the recovery

| Action | Meaning |
|---|---|
| Android lying on its back, "No command" | hold Power, press Volume Up: the menu appears |
| `Apply update from ADB` | sideload |
| `Enter fastboot`, `Enter rescue` | fastbootd; rescue |
| `Wipe data/factory reset` | erases `/data` and `/metadata` |
| `View recovery logs` | why an update failed |
| `Mount /system`, then `adb shell` | `userdebug`: a shell, read the logs |
| Power, seven times | restart |

| Command on the PC | Meaning |
|---|---|
| `adb rescue getprop ro.build.fingerprint` | what is installed |
| `adb rescue install ota.zip` | full OTA, signed for the device |
| `adb rescue wipe userdata` | erase; useful when the screen is broken |

## Verified Boot: what the screen says

| Color | Meaning |
|---|---|
| no message (green) | locked, key of the manufacturer |
| yellow, "is loading a different operating system" | locked, your key: `avb_custom_key` |
| orange, "integrity cannot be guaranteed" | unlocked |
| red, "is corrupt", "No valid operating system" | nothing can be verified: flash again |

`getprop ro.boot.verifiedbootstate`, `ro.boot.vbmeta.device_state`, `ro.boot.veritymode`.

## The device repairs itself

| Mechanism | Meaning |
|---|---|
| slot tries | a slot not marked successful after some starts: back to the other one |
| `update_verifier` | reads all the new blocks before the slot is marked |
| critical service of init | 4 crashes in 4 minutes: restart in the bootloader |
| Rescue Party | after 5 crashes of `system_server` or of a persistent application: restart, then factory reset proposed |
| rollback of modules | APEX or APK that breaks the network or the boot |
| dm-verity | corrupted block: restart, then read error |
| `setprop persist.sys.disable_rescue true` | keep the evidence while you investigate (root) |

## Why did it restart?

| Command | Meaning |
|---|---|
| `getprop sys.boot.reason` | also `ro.boot.bootreason`, `persist.sys.boot.reason.history` |
| `reboot,...`, `kernel_panic`, `watchdog` | wanted; kernel; hardware or framework |
| `/sys/fs/pstore/console-ramoops-0` | last messages of the kernel (root) |
| `dumpsys dropbox --print SYSTEM_LAST_KMSG` | the same, kept by Android |
| `logcat -L`, `adb bugreport` | before the restart |
| `misc.py` of `examples/11-misc` | what `misc` asks to the bootloader |

## A device that does not start

| What you see | Meaning |
|---|---|
| nothing, no USB | power, cable, long press on Power; serial console; ROM mode |
| unknown USB device, black screen | ROM of the chip: tool of the vendor |
| logo, then the bootloader | no bootable slot: `getvar all`, other slot, flash |
| "corrupt" | flash the images **with** their `vbmeta` |
| restarts before the animation | kernel or first stage: serial console, `pstore` |
| animation that does not end | `adb logcat -b all`, `getprop init.svc.zygote`, HAL |
| restarts, then the recovery | logs of the recovery, `/data` damaged: wipe |
| starts on the old version | update refused: `update_engine` log |

Try in this order: other slot, flash the last image that changed, `flashall`, `flashall -w`, ROM tool.

## ROM modes of the chips

| Chip | Meaning |
|---|---|
| Qualcomm | EDL, USB `05c6:9008`: `qdl`, `edl` with a signed programmer |
| MediaTek | BROM, `0e8d:0003`: SP Flash Tool, `mtkclient` |
| Rockchip | maskrom: `rkdeveloptool db LOADER; wl 0 IMAGE` |
| NXP i.MX | serial download: `uuu -b emmc_all BOOT IMAGE` |
| Allwinner | FEL, `1f3a:efe8`: `sunxi-fel` |
| Amlogic | USB boot, `1b8e:c003`: `pyamlboot` |
| Samsung | Download mode: `heimdall`, Odin |
| others | USB DFU: `dfu-util` |

## Before you unlock or flash

| Step | Meaning |
|---|---|
| save | your data: unlocking erases it |
| note | build number, serial number, current slot |
| keep | the full factory image, or the full OTA, of the same device |
| check | battery above 50%, good cable, no USB hub |
| never | lock with a system that the device cannot verify |
