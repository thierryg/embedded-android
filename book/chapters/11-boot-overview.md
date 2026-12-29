# The Complete Boot Sequence {#ch-boot}

Between the moment when a finger presses the power button and the moment when an application may
start, a device runs four programs one after the other: the boot ROM, the bootloader, the Linux
kernel, and `init`, which starts all the rest. This chapter gives the whole sequence on a few pages,
with dates measured on a real boot, then details everything that happens before the first process:
the choice of the slot, Verified Boot, the messages exchanged through the `misc` partition, and the
kernel. The next chapters follow `init` ([chapter 18](#ch-init) and [chapter 19](#ch-initrc)), then
the framework until the home screen ([chapter 20](#ch-bootcomplete)), and explain how to shorten and
repair a boot ([chapter 21](#ch-boottime)).

## The whole sequence {#sec-boot-whole}

[The figure](#fig-boot-whole) shows who starts whom. Two properties of this chain explain most of its
design. Each step *verifies* the next one before it gives it control, because a chain of trust is
only as good as its first unchecked link. And each step knows less about the hardware and more about
the system than the previous one: the boot ROM only knows one chip, while the framework knows
nothing about the board except through its HALs.

```{.seq caption="From power on to the home screen" #fig-boot-whole}
participants: Bootloader, Kernel, init, Zygote, system_server
Bootloader: boot ROM, memory, slot, Verified Boot
Bootloader -> Kernel: kernel, ramdisks, bootconfig
Kernel: drivers, initramfs
Kernel -> init: executes /init (pid 1)
init: first stage: modules, partitions, dm-verity
init: SELinux policy, then second stage
init: .rc files: mounts, keys, APEXes, HALs, daemons
init -> Zygote: starts app_process64
Zygote: ART, preloaded classes
Zygote -> system_server: fork
system_server: about 200 services
system_server -> Zygote: SystemUI, home, other processes
system_server -> init: service.bootanim.exit=1, sys.boot_completed=1
system_server: BOOT_COMPLETED
```

| Date (s) | Milestone | Who | Chapter |
|---------:|:--------------------------------------------|:---------------|:-----------------|
| before 0 | boot ROM, first loader, bootloader | firmware | this one |
| 0.000 | first message of the kernel | kernel | this one |
| 0.626 | `/init` is executed: first stage | init | [18](#ch-init) |
| 1.021 | SELinux policy | init | [18](#ch-init) |
| 1.050 | second stage: properties, `.rc` files | init | [18](#ch-init) |
| 1.112 | `early-init`: ueventd, bootstrap APEXes | init | [19](#ch-initrc) |
| 1.659 | `init`: logd, lmkd, servicemanager | init | [19](#ch-initrc) |
| 1.733 | `fs`, `post-fs`, `late-fs`: mounts, keystore, `/data` | init, vold | [19](#ch-initrc) |
| 1.987 | `post-fs-data`: encryption keys, APEXes, odsign | init, apexd | [19](#ch-initrc) |
| 3.199 | `zygote-start` | init | [19](#ch-initrc) |
| 3.218 | `boot`: HALs, core daemons, SurfaceFlinger | init | [19](#ch-initrc) |
| 3.850 | the runtime starts in the Zygote | Zygote | [20](#ch-bootcomplete) |
| 5.943 | classes and resources are preloaded (0.7 s) | Zygote | [20](#ch-bootcomplete) |
| 6.818 | `SystemServer.run()` | system_server | [20](#ch-bootcomplete) |
| 7.615 | the package manager is ready | system_server | [20](#ch-bootcomplete) |
| 8.990 | the activity manager is ready: SystemUI, home | system_server | [20](#ch-bootcomplete) |
| 11.848 | the boot animation ends | SurfaceFlinger | [20](#ch-bootcomplete) |
| 11.954 | `sys.boot_completed=1` | system_server | [20](#ch-bootcomplete) |
| 12.510 | the user is unlocked, `BOOT_COMPLETED` is sent | system_server | [20](#ch-bootcomplete) |

: A normal boot, measured (Android 17 userdebug, Cuttlefish with 3 virtual CPUs) {#tbl-boot-dates}

The dates of [the table](#tbl-boot-dates) come from one boot of a virtual device; a recent phone has
other values but the same order. They count from the start of the kernel: the time spent in the
firmware is invisible to Linux unless the bootloader reports it ([section](#sec-boot-reason)). The
*first* boot after a factory reset is longer: 35.4 s on the same device, whose host was
also busy at that moment, because Android creates `/data`, its keys, and the state of every
application.

Several states of the device exist in the middle of this sequence, and the names are easily confused:

| Name | True when | Who waits for it |
|:------------------------|:-----------------------------------------------|:---------------------------|
| `ro.persistent_properties.ready` | `/data` is mounted, `persist.*` loaded | daemons that read them |
| `sys.boot_completed=1` | home is drawn, boot animation finished | scripts, `adb` tests, daemons |
| `LOCKED_BOOT_COMPLETED` | same moment, user not yet unlocked | applications aware of Direct Boot |
| `USER_UNLOCKED` | the credential of the user opened its storage | most applications |
| `BOOT_COMPLETED` | after the first unlock | applications started at boot |

: Five meanings of "booted" {#tbl-boot-meanings}

A phone with a screen lock may stay for hours between the third line and the last one: it has booted,
rings, and shows alarms, but nobody has typed the PIN, and the files protected by it stay encrypted
([chapter 47](#ch-storage)).

### Compared with a PC and with embedded Linux {#sec-boot-compared}

The first half of the sequence is that of any embedded system. Android differs after the kernel, and in the verification:

| Step | PC with Linux | Embedded Linux | Android |
|:------------------|:-------------------------|:-------------------------|:-----------------------------------|
| First code | UEFI firmware in flash (BIOS in the past) | Boot ROM of the SoC | Boot ROM of the SoC |
| Memory | Initialized by the firmware | First loader, often the SPL of U-Boot | First loader of the SoC vendor |
| Bootloader | GRUB, systemd-boot, or none (EFI stub) | U-Boot, barebox | Loader of the vendor, or [GBL](#sec-boot-gbl) |
| Description of the hardware | ACPI tables | Device tree | Device tree, and bootconfig for `init` |
| Kernel | That of the distribution | Built for the board | [GKI](#ch-kernel), and modules of the vendor |
| First file system | initramfs with tools to find the root | The root itself, or a small initramfs | Two ramdisks, generic and vendor; no shell |
| First process | systemd, or another `init` | BusyBox `init`, systemd | `init` of Android |
| What it starts | Units | Scripts or units | `.rc` files: daemons and HALs, then the Zygote |
| Last step | Login prompt or desktop | Your application | `system_server`, home screen, `BOOT_COMPLETED` |
| Verification | Secure Boot, until the kernel | If the product adds it | From the boot ROM to each block read from the system partitions |

: Three systems, from power on to the user {#tbl-boot-compared}

Two rows matter for a schedule. The Zygote and `system_server` have no equivalent on the left: they are the largest part of the boot time in [the table of dates](#tbl-boot-dates). And the last row explains why a file of
an Android device cannot be corrected in place, as on the two other systems.

## Measure your own device {#sec-boot-measure}

Android dates its own boot. `init` leaves the time of each stage, and of the first start of each
service, in the properties `ro.boottime.*`; the framework writes the events `boot_progress_*` in the
buffer `events` of the log. The example `11-boot-timeline` merges both:

```console
$ adb root
$ adb shell getprop > getprop.txt
$ adb logcat -d -b events -v monotonic > events.txt
$ ./boot_timeline.py getprop.txt events.txt
   0.386  +  386 ms  init first stage
   0.593  +  207 ms  init SELinux stage
   0.628  +   35 ms  init second stage
   0.659  +   31 ms  on early-init
   0.660  +    1 ms  service ueventd
   0.885  +  225 ms  on init
...
   4.411  + 2571 ms  on zygote-start
   4.414  +    3 ms  service zygote
...
  12.399  +  299 ms  sys.boot_completed=1
  13.812  + 1413 ms  uc_finish_user_unlocked_completed
```

`adb root` matters: the property type of `ro.boottime.*` is not readable by the user `shell`, and
`getprop` hides silently what SELinux refuses. The core of the program is small, because each source
already contains dates in the same clock:

```{.python include="11-boot-timeline/boot_timeline.py" snippet="properties"}
```

## Before Linux: boot ROM and bootloaders {#sec-boot-rom}

At reset, the first processor executes a program written in the silicon, the [boot
ROM]{.idx}. It cannot be corrected after the chip is made, so it does very little: read the fuses,
initialize one storage device or USB, copy a small program into the internal RAM of the chip (the
external DRAM does not work yet), verify its signature with a key whose hash is in the fuses, and
jump to it. This program and the next ones are supplied by the maker of the chip, under various
names:

| Step | Typical content | On Cuttlefish |
|:-------------------------|:------------------------------------------|:--------------------------|
| Boot ROM | in the chip, immutable | the virtual machine monitor |
| First loader (SPL, XBL, BL2) | clocks, power rails, DRAM training | U-Boot SPL |
| Secure firmware (BL31, BL32) | EL3 monitor, TEE (Trusty, OP-TEE...) | processes of the host |
| Hypervisor (pKVM, Gunyah...) | isolation of virtual machines, `pvmfw` | nested KVM of the host |
| Android bootloader (LK, U-Boot, ABL) | slots, AVB, fastboot, screens | U-Boot |

: The programs that run before the kernel {#tbl-boot-firmware}

On an ARM device, the kernel is started at the exception level EL2 when protected virtual machines are
used ([chapter 52](#ch-avf)), or EL1 behind the hypervisor of the vendor. What is common to all devices
is the contract of the *last* loader, the Android bootloader: that is the part Google documents, and
the part that the compatibility tests observe [@android-bootloader].

The console of Cuttlefish shows a complete example. The virtual machine has no boot ROM: its monitor
loads U-Boot directly, as if it had been in a flash memory [@uboot-android]:

```console
$ examples/cuttlefish/cvd.sh log kernel | head -200
U-Boot SPL 2025.01-g9d63f7b17f69-ab16106771 (Aug 17 2026 - 23:48:28 +0000)
Trying to boot from SPI
Jumping to 64-bit U-Boot: Note many features are missing
U-Boot 2025.01-g9d63f7b17f69-ab16106771 (Aug 17 2026 - 23:48:28 +0000)
DRAM:  4 GiB
...
## Android Verified Boot 2.0 version 1.2.0
Verification passed successfully
ANDROID: reboot reason: "(none)"
ANDROID: Attempting slot a, tries remaining 3
Loading ramdisk from "init_boot_a"
Loading kernel from "boot_a"
Loading vendor ramdisk from "vendor_boot_a"
Starting kernel ...
```

::: {.history title="From the 2014 course"}
In 2014, the bootloader loaded one image, `boot.img`, with the kernel and a ramdisk specific to the
device, and most bootloaders verified it with a mechanism of their own. Today the kernel, the generic
ramdisk, and the vendor ramdisk are three partitions with three owners; Verified Boot is mandatory and
standardized; the parameters go into a bootconfig; and Google supplies a generic bootloader.
:::

## What the Android bootloader must do {#sec-bootloader-duties}

The last loader has eight jobs, in this order: read the request left by the previous system in
`misc`; read the keys pressed; choose the slot; verify it; load the kernel and the ramdisks; describe the
situation to the kernel; protect what the next step must not modify; and jump. If no system can be
started, or on request, it becomes a fastboot server instead ([chapter 15](#ch-adb)).
[The figure](#fig-boot-slot) gives the logic on an A/B device.

![How the bootloader chooses what to start](figures/ch11-slot.pdf){#fig-boot-slot width=78%}

The counter of tries is what makes updates safe. After an update, the new slot is active but not yet
*successful*, with a few tries. Each attempt consumes one, *before* the kernel starts, so that a
kernel that hangs is counted too. When Android considers that the boot has succeeded, it marks the
slot through the boot control HAL, and the counter no longer matters. If the tries run out, the
bootloader returns to the old slot, which nobody has touched ([chapter 53](#ch-updates)).

### What it loads {#sec-boot-loads}

| Partition | Content | Built from |
|:-------------|:----------------------------------------------------------|:------------------------|
| `boot` | the kernel, and nothing else since Android 13 | GKI, signed by Google |
| `init_boot` | generic ramdisk: `init` first stage, its libraries | AOSP |
| `vendor_boot` | vendor ramdisk: modules, first stage fstab, recovery resources; DTB; vendor command line and bootconfig | vendor |
| `dtbo` | device tree overlays, chosen by the bootloader | board maker |
| `pvmfw` | firmware of protected virtual machines | AOSP |
| `vbmeta*` | signed descriptors of all partitions | whoever signs |
| `recovery` | only on devices without A/B, or with a dedicated partition | device |

: What the bootloader reads (devices launched with Android 13 or later) {#tbl-boot-partitions}

The formats of these images are taken apart in [chapter 13](#ch-images). In memory, the two ramdisks end
up in one piece: [the figure](#fig-boot-initramfs) shows the order, which has consequences. The kernel
unpacks the concatenated archives one after the other, in the same file system, so that a file of the
generic ramdisk *replaces* a file of the same name of the vendor ramdisk: a vendor cannot replace
`/init`.

```{.stack caption="The initramfs that the bootloader assembles, from low to high addresses" #fig-boot-initramfs}
Vendor ramdisk (`vendor_boot`) [yellow]: kernel modules | fstab of the first stage | recovery resources
Generic ramdisk (`init_boot`) [blue]: `/init` | `snapuserd` | mount points
Bootconfig section [green]: `androidboot.*` | size and checksum | `#BOOTCONFIG`
```

### What it tells the kernel {#sec-boot-bootconfig}

Until Android 11, the bootloader passed its parameters to `init` through the kernel command line,
as `androidboot.name=value`. The kernel command line is short (2,048 characters on arm64) and mixes
the options of two programs. Since Android 12, on devices launched with kernel 5.10 or later, these
parameters go into the
[bootconfig]{.idx}, a tree of keys and values appended to the initramfs [@kernel-bootconfig]. The kernel
finds it because the bootloader adds a trailer: the size of the text, its checksum (the sum of its
bytes), and the 12 characters `#BOOTCONFIG\n`. The word `bootconfig` on the command line enables it.

```console
$ adb root && adb shell cat /proc/bootconfig
androidboot.hardware = "cutf_cvm"
androidboot.slot_suffix = "_a"
androidboot.force_normal_boot = "1"
androidboot.fstab_suffix = "cf.f2fs.hctr2"
androidboot.boot_devices = "pci0000:00/0000:00:13.0", "pci0000:00/0000:00:14.0"
androidboot.vbmeta.device_state = "unlocked"
androidboot.vbmeta.digest = "a894fe3e50c4..."
androidboot.veritymode = "enforcing"
androidboot.verifiedbootstate = "orange"
...
```

`init` turns every `androidboot.x` into the read-only property `ro.boot.x`. The most important ones:

| Parameter | Meaning |
|:------------------------------|:--------------------------------------------------------|
| `hardware` | name used for `fstab.*` and `init.*.rc` |
| `slot_suffix` | `_a` or `_b`: which half of the partitions is used |
| `boot_devices` or `boot_part_uuid` | which controller holds the partitions, for `/dev/block/by-name` |
| `force_normal_boot` | 1: the ramdisk is not used as a recovery system |
| `verifiedbootstate`, `flash.locked` | color of Verified Boot, state of the lock |
| `veritymode`, `vbmeta.*` | what to do with a corrupted block, and digest of the vbmeta |
| `bootreason` | why the device has restarted |
| `mode` | `charger`: started by the charger, not by the user |
| `serialno` | serial number, shown by `adb devices` |

: The main parameters of the bootloader {#tbl-boot-params}

::: warning
The bootconfig is written *after* the verification, by a program that the user cannot modify; but the
part that comes from `vendor_boot` is covered by its signature, and the part that comes from a device
tree is not. A bootloader that copies the text of an unverified source into the bootconfig gives
an attacker `ro.boot.*`, hence the lock state, the SELinux mode of userdebug builds, and more.
:::

### One bootloader for all: GBL {#sec-boot-gbl}

Each chip vendor wrote its own version of all this, often from a copy of LK that was ten years old,
with its own bugs in the code that verifies signatures. Since Android 16, Google proposes the
[Generic Bootloader]{.idx key="bootloader!GBL"}: one UEFI application, built from AOSP
(`bootable/libbootloader`), signed, updated in the partition `generic_bootloader`, and "strongly
recommended" on ARM64 [@android-gbl]. The firmware of the vendor keeps the hardware and offers UEFI
protocols for the storage, the screen, Verified Boot, the slots, and fastboot; GBL holds the logic
of [the figure](#fig-boot-slot). The idea is the one of GKI, applied one step earlier: the vendor
supplies drivers behind a stable interface, and the common code is common.

## Verified Boot before the kernel {#sec-boot-avb}

[Android Verified Boot]{.idx key="Verified Boot!in the bootloader"} (AVB) answers one question: is the
code that is about to run the one that somebody trusted has signed? The bootloader holds a public key.
It reads `vbmeta`, checks its signature with this key, and obtains descriptors: the hash of small
partitions (`boot`, `init_boot`, `vendor_boot`), which it computes and compares immediately, and the
root of the hash tree of large ones (`system`, `vendor`), which it only passes on, because reading
several gigabytes would take too long: `dm-verity` will check each block when it is read
([chapter 18](#ch-init)). It also compares the rollback index of the image with the one that is stored in
a memory that software cannot rewind. The data structures and the management of the keys are in [chapter
42](#ch-keys).

The result is a color, which the user sees and which the keystore certifies to remote servers:

| State | Device | Signature | What the user sees |
|:-------|:-----------|:------------------------------------|:-------------------------------------|
| green | locked | key of the manufacturer | nothing |
| yellow | locked | another key, installed by the owner | warning with the fingerprint of the key, 10 s |
| orange | unlocked | not enforced | warning, 10 s |
| red | any | nothing valid to start | "No valid operating system"; power off after 30 s |
| red (eio) | any | valid, but a block was corrupted | warning; the user must accept within 30 s |

: The states of Verified Boot {#tbl-boot-avb-states}

An unlocked device starts anything, and says so. This is why unlocking erases the user data and clears
the RAM: otherwise, a thief could unlock a phone, install a modified system, and read the files.

### When a block is corrupted {#sec-boot-verity-errors}

The kernel, not the bootloader, discovers a corrupted block of `system`. AVB lets the bootloader decide in
advance what happens then, through `androidboot.veritymode` [@avb-readme]:

| Mode | Effect of a bad block | Use |
|:----------------|:-------------------------------------------------|:-------------------------------|
| `enforcing` | restart; with `invalidate_on_error=yes` the slot is condemned first | default |
| `eio` | the read fails, the program receives a bus error | after a restart for the same reason |
| managed (`enforcing`, then `eio`) | one restart, then errors until a new system is installed | recommended |
| `panicking` | kernel panic, to collect a dump | development |
| `ignore_corruption` | logged only | debugging, unlocked devices |

: The error modes of dm-verity {#tbl-boot-verity-modes}

The managed mode is a compromise. Restarting is right when the error was transient, for example in RAM.
Restarting forever because one block of a wallpaper is damaged would destroy a usable device: at the
second failure, only the program that needs the block fails.

## `misc`, the mailbox {#sec-boot-misc}

Android and the bootloader never run at the same time, but they must talk to each other: "start the
recovery and wipe the data", "this slot works", "a merge of snapshots is in progress". They use a
small raw partition, [`misc`]{.idx key="misc (partition)"}, without a file system, because the
bootloader should not need one. [The figure](#fig-boot-misc) gives its layout.

```{.stack caption="Layout of the partition misc" #fig-boot-misc}
0 KiB, bootloader message [blue]: command | status | recovery arguments
2 KiB, vendor space [yellow]: slots (reference HAL) | free for the vendor
16 KiB, wipe package [gray]: package of `recovery --wipe_ab`, which erases both slots
32 KiB, system space [green]: Virtual A/B | memory tagging | kernel options | page size
```

The first area is the [bootloader control block]{.idx}, or BCB. `reboot recovery`, the updater, or
a factory reset from the settings write `boot-recovery` in `command` and the arguments in `recovery`.
The bootloader starts the recovery, which reads its arguments, works, and erases the message
at the *end*: if the battery dies in the middle of a wipe, the next start resumes the operation instead
of starting a half-erased system.

The reference implementation of the boot control HAL keeps the state of the slots in the vendor
area: 32 bytes, with a CRC because an interrupted write must be detected. The example `11-misc`
decodes everything:

```console
$ adb exec-out su root dd if=/dev/block/by-name/misc bs=64k count=1 > misc.img
$ ./misc.py misc.img
command   : (empty)
status    : (empty)
recovery  : (empty)
slots     : version 1, 2 slots, active _a, CRC good
  slot a  : priority 15, tries left 1, successful 1, verity corrupted 0
  slot b  : priority 14, tries left 3, successful 0, verity corrupted 0
virtual_ab: version 2, merge status none, source slot 0
memtag    : not written
kcmdline  : version 1, value 0x00
misctrl   : version 1, value 0x00
gsi       : not written
```

```{.python include="11-misc/misc.py" snippet="slots"}
```

The last lines are requests from Android to the bootloader. `memtag` turns the Memory Tagging Extension
of ARM on or off at the next start, and `kcmdline` selects the C or the Rust version of the Binder
driver: the user changes them in the developer options, but only the bootloader can apply them, because
the kernel needs them before it has read any file.

## Why did it restart? {#sec-boot-reason}

A device that restarts alone is one of the hardest failures to investigate, and the first question is
always the same. Android makes the answer canonical: a [boot reason]{.idx} is written
`reason,subreason,detail`, in lowercase, for example `reboot,userrequested`, `kernel_panic,sysrq`, or
`shutdown,battery` [@dbg-bootreason]. Several programs contribute:

1. When Android stops properly, it writes the reason in the property `persist.sys.boot.reason` and
   in `/metadata/bootstat/persist.sys.boot.reason`.
2. The bootloader reads the registers of the chip (watchdog, thermal reset, power button, loss of
   power) and passes `androidboot.bootreason`, which becomes `ro.boot.bootreason`.
3. After `/data` is mounted, `bootstat --set_system_boot_reason` combines both with the last console of the
   previous kernel (pstore) and publishes the result in `sys.boot.reason`.

`last_kmsg`, or `/sys/fs/pstore/console-ramoops`, is the other half of the answer: a region of RAM that
survives a warm reset, where the kernel keeps its last messages. It must be reserved in the memory map
and *not* cleared by the bootloader; check it once by causing a panic on purpose, before you need it
([chapter 61](#ch-debugging)).

The same program keeps durations. A bootloader may pass `androidboot.boottime=NAME:MS,...`, for
instance `1BLL:89,1BLE:590,2BLL:0,KL:2` for load and execution times; `bootstat` then reports a total
that begins at the power button, not at the kernel. Cuttlefish does not:

```console
$ adb shell su root bootstat -p | grep -E "bootloader|^boot_complete|reason"
boottime.bootloader.total  0
boot_reason                0
system_boot_reason         66
boot_complete              11954
```

## The kernel, until `/init` {#sec-boot-kernel}

The kernel itself is an ordinary Linux kernel ([chapter 56](#ch-kernel)); a full description of its
initialization belongs to other books [@bootlin-kernel]. What follows is the part that matters to
Android, with the dates of the console of Cuttlefish.

```{.gantt caption="The first second of the kernel and init (seconds; shared device, first boot)" end="1" step="0.1" #fig-boot-kernel-gantt}
Kernel, one CPU: 0-0.137
Other CPUs, initcalls: 0.137-0.390
initramfs unpacked: 0.297-0.359
First stage: 0.390-0.599
SELinux: 0.599-0.634
Second stage: 0.634-0.664
early-init: 0.664-0.890
init and later: 0.890-1
```

**Early setup (0 to 0.14 s).** One processor runs, interrupts are off. The kernel finds the memory, parses
its command line, then the bootconfig (`Load bootconfig: 2852 bytes 140 nodes`). It initializes the
security modules: SELinux is there from the beginning, but without a policy, it allows everything.

**Initcalls (0.14 to 0.39 s).** The other processors start, then the drivers compiled into the kernel
are initialized. In a [Generic Kernel Image]{.idx key="kernel!GKI at boot"}, there are few of them: device
mapper, file systems, Binder, no driver of the chip. Meanwhile, a kernel thread unpacks the initramfs
(23 MB here). It is worth compressing it with LZ4 rather than gzip: the time saved by unpacking is larger
than the time lost by reading.

**The first process (0.39 s).** `Run /init as init process`: the kernel executes the file of the ramdisk
given by `init=`, by default `/init`. At this point *no driver of the storage exists*: with GKI, the first
job of `/init` is to load the modules that will let it see the disk. If the console shows
`Kernel panic - not syncing: No working init found`, or if `init` complains that it does not find
`/dev/block/by-name/super`, the culprit is almost always a module missing from `vendor_boot`, or from its
file `modules.load`.

::: tip
On a board under development, keep the console of the kernel on a serial port during all of this phase, and add
`printk.devkmsg=on`, without which the messages of `init` are throttled. In production, remove the serial
console: at 115,200 baud, 1,500 lines of 80 characters take 10 seconds to send, and the kernel waits.
:::

## What can fail, and how it looks {#sec-boot-failures}

| Symptom | Probable step | First check |
|:------------------------------------|:-------------------------|:---------------------------------------|
| No sign of life, no USB | boot ROM or first loader | power rails, download mode of the chip |
| Logo of the manufacturer, then fastboot | no bootable slot | `fastboot getvar all`, `slot-unbootable:*` |
| "Your device is corrupt" | Verified Boot | was `vbmeta` flashed with its partitions? |
| Restarts after a few seconds, no animation | kernel or first stage | serial console, `console-ramoops` |
| Restarts, then the recovery appears | `init_fatal_reboot_target`, rescue party | `sys.boot.reason`, tombstones |
| Boot animation forever | Zygote, system_server, or a HAL | `adb logcat`, `init.svc.*` ([20](#ch-bootcomplete)) |
| Starts on the old version | tries exhausted after an update | `bootctl`, log of `update_engine` |

: Boot failures, from the outside {#tbl-boot-failures}

[Chapter 21](#ch-boottime) follows each of these lines to the end.

::: exercises
1. Run `examples/11-boot-timeline` on your device, twice: after a factory reset, and after a normal
   restart. Which milestones move the most, and why?
2. Execute `adb reboot recovery` on a device where you can read `misc` as root from the recovery or
   the host, and decode the message before the recovery erases it.
3. With `adb shell su root bootctl`, find the current slot, and whether each slot is successful and
   bootable. Compare with the output of `11-misc`. What would happen at the next start if you marked the
   current slot as unbootable?
4. Read `/proc/bootconfig` and `/proc/cmdline`. Which parameters come from the vendor, which ones from the
   bootloader, and which ones from the kernel image itself?
5. Why does the bootloader decrement the counter of tries before it starts the kernel, and not after a
   failure?
6. The hash of `boot` is checked entirely by the bootloader, that of `system` is not. Estimate the
   time that checking 3 GB would add at 500 MB/s, and explain what replaces it.
7. A device restarts every night. `sys.boot.reason` contains `watchdog`. Which three sources of information
   do you collect, and in which order do they disappear?
:::
