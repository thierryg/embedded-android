# Bringing Android to a New Board {#ch-porting}

A board arrives on the desk, with a chip that no Android has ever run on, or with a supplier who says that
Android runs. What must exist before you start? In which order do you work, and how do you know that
a step is finished? What do you do when the screen stays black? This chapter is a method. It uses
the pieces of all the others: the product files of [chapter 12](#ch-products), the boot chain of [chapter
14](#ch-boot), the HALs of [chapter 26](#ch-hal), the kernel of [chapter 56](#ch-kernel).

## Choosing the hardware {#sec-port-choice}

Android is portable, but its drivers are not. The CPU is the easy part: one of the architectures that the
platform supports, 64 bits. The question that decides a project is: *who maintains the drivers, for
which kernel, for how long?*

| Question for the supplier | Good answer | Bad sign |
|---|---|---|
| Which Android version does the [BSP]{.idx key="BSP"} contain? | the current one or the one before, with a date for the next | "it runs on Android 11" |
| Which kernel? | an ACK branch, drivers as modules | a 5.4 with 3,000 patches |
| GPU driver? | Vulkan 1.3 and OpenGL ES, a gralloc and the kernel module for this kernel version | binaries for one kernel version only |
| Boot chain? | source code, documented signature | a signed binary, no document |
| Which HALs, in which form? | AIDL, sources, in vendor APEX | HIDL binaries of an older version |
| Who sends the security fixes? | monthly bulletin of the vendor, end date in the contract | silence |
| Power, camera, video decoder? | working in the BSP on the evaluation board | "will come" |

: Questions before the choice of a chip {#tbl-port-questions}

The second row needs an explanation. HIDL HALs cannot start on our device: `vintf` accepts them only for devices whose
level is old, and Android 17 has no `hwservicemanager` by default ([chapter 26](#ch-hal)). A supplier with binaries of 2021
offers you a product stuck in 2021, or a rewrite.

**The [GPU]{.idx key="GPU!choice of a board"}** deserves its own evaluation, because it is the component that you cannot
replace. The interface of Android with a GPU driver has five parts: a kernel module, `libEGL`/`libGLES`, a Vulkan
library, a graphics allocator with its mapper, and the composer HAL for the display controller. Two families exist. With the
driver of the GPU designer, you depend on the SoC vendor for each new kernel. With Mesa, everything is open: the drivers
of Adreno (Turnip), VideoCore, Mali of recent generations (Panfrost, PanVK) and Intel run on Android with
`minigbm` or `gbm` as allocator and `drm_hwcomposer` as composer. On a chip whose display
controller has a standard DRM/KMS driver, this second way gives a first picture in days.

**The minimum.** The compatibility definition of Android 17 [@var-cdd] gives the memory that must remain for the kernel and user
space, after the areas reserved for the video, the modem or the TEE:

| Device, 64 bits | Screen up to | Memory, at least |
|---|---|---:|
| Handheld | qHD (960 x 540) | 816 MB |
| Handheld | HD+ | 944 MB |
| Handheld | Full HD | 1,280 MB |
| Handheld | QHD | 1,824 MB |
| Watch | any | 416 MB |

: Minimum memory in the CDD of Android 17, section 7.6.1 {#tbl-port-memory}

These are the limits of a certification, with the `ram.low` configuration up to 1 GB. A product that shows a map and a video at the same time
needs 3 or 4 GB. For the storage, the CDD asks 4 GB free for `/data`; the partitions of a system with two slots take
about as much ([chapter 13](#ch-images)). An industrial device without certification may go below, at your own
risk: the applications of the shops assume these limits.

**Boards that run a recent AOSP.** The official page lists reference boards and warns that they "are not
supported and tested in AOSP" [@port-boards]. The state at the end of 2026, verified in the repositories:

| Board | Where | State in December 2026 |
|---|---|---|
| Cuttlefish | `device/google/cuttlefish` | virtual; always up to date; the reference of this book |
| Raspberry Pi 4 and 5 | community, `raspberry-vanilla` [@port-rpi] | Android 17 (`android-17.0.0_r2`), kernel and Mesa included |
| NXP i.MX 8M, 9 | the vendor [@port-nxp] | Android 17.0.0_1.0.0 with Linux 6.18.37 |
| Khadas VIM3 | `device/amlogic/yukawa` | in the manifest of Android 17, still with HIDL services |
| DB845c, RB5 | `device/linaro/dragonboard` | in the manifest of Android 17; a minimal product exists |
| HiKey | `device/linaro/hikey` | in the manifest, old |

: Boards for learning and for prototypes {#tbl-port-boards}

For a first port, take a board of this table and pretend that it is new: delete its device directory, write yours, and compare.

::: {.history title="From the 2014 course"}
The course used a BeagleBone Black: one Cortex-A8 core, 256 MB of memory, and Android 4 from a separate project. The chip had an
open documentation and its GPU a closed driver, the reason why few of these boards received a later version. The advice of the slides
was to compare the boards by frequency, memory and connectors. Compare the software first.
:::

## What a port is made of {#sec-port-parts}

Two public ports show the size of the work. The files of the VIM3 in AOSP and of the DB845c family, without the prebuilt
kernels, and the changes that the Raspberry Pi project makes for Android 17:

| | `device/amlogic/yukawa` | `device/linaro/dragonboard` |
|---|---:|---:|
| Files | 141 | 190 |
| Makefiles, `Android.bp` (lines) | 1,523 | 1,852 |
| `init` files (lines) | 191 | 327 |
| SELinux policy (lines) | 184 | 453 |
| C and C++ of the HALs (lines) | 12,148 | 8,533 |

: Two board directories in the sources of Android 17 {#tbl-port-size}

The Raspberry Pi manifest adds a device directory and a kernel for each board, the firmware, and replaces only eight projects of
AOSP out of more than a thousand: `build/make`, `build/soong`, `drm_hwcomposer`, `minigbm`, `libcamera`, `v4l2_codec2` and two small
tools. *A port that modifies `frameworks/base` is a port that will not be updated.* Keep the number of
modified projects in the report of each week.

## The order of work {#sec-port-order}

![The order of a bring-up, and the proof that ends each step](figures/ch48-order.pdf){#fig-port-order width=96%}

Each step has one criterion, observed from outside. Do not start the next one before: a system with
three half-working parts cannot be debugged.

**Step 0: the console.** Solder the UART if necessary. Until step 4 it is the only tool. Verify that the
boot loader, the kernel (`console=`, `earlycon`) and `init` (`printk.devkmsg=on`) all write to it. Prepare a way to
restart the board and to flash it without touching it: a relay, a USB switch. You will do it several hundred times.

**Step 1: Linux alone.** Start the kernel with a BusyBox ramdisk ([chapter 58](#ch-linux-basics)). Storage, USB device mode, clocks and
regulators work, `reboot` works, the time between power and prompt is known. Here you also decide the kernel. For
a product with Google services, the drivers are modules for the GKI; test this from the first day:

```
$ examples/45-gki-module/kmi.py Module.symvers out/*.ko | grep -v ' 0 MISSING'
```

**Step 2: the boot loader.** Described in the [next section](#sec-port-uboot).

**Step 3: init and adb.** Build a small product. The kernel mounts nothing any more: the first stage of `init` reads the `fstab` in
the vendor ramdisk, maps the logical partitions and checks them ([chapter 18](#ch-init)). The criterion is a root shell by USB:

```
$ adb shell getprop ro.boot.verifiedbootstate
orange
```

The file that decides this step is the `fstab`. This one is from the DB845c family of AOSP
(`device/linaro/dragonboard/fstab.common`, columns shortened):

```
system        /system    erofs  ro                  wait,logical,first_stage_mount,slotselect
vendor        /vendor    erofs  ro                  wait,logical,first_stage_mount,slotselect
.../metadata  /metadata  ext4   noatime,..,discard  wait,formattable,first_stage_mount,...
.../userdata  /data      f2fs   ...,inlinecrypt     latemount,wait,...,fileencryption=...
```

For the first start, simplify it: `/data` in ext4 without `fileencryption` and `keydirectory`, no `avb` flag. Each of these words
is a dependency: on the crypto engine of the storage, on KeyMint, on the keys of the boot loader. Put them back one at a
time in step 7.

**Step 4: the framework without hardware.** All HALs that the framework requires, as software placeholders. The
criterion is `sys.boot_completed=1` with a picture that nobody accelerates, or without a picture.

**Step 5: the display, then the GPU.** First the composer with software rendering, then the hardware GPU. When both are new, a black
screen has two causes.

At this point, test your vendor part with a system that you have not built: the
[generic system image]{.idx key="GSI"} (GSI) of Google, flashed in place of `system` ([chapter 13](#ch-images)). It is the configuration of the
VTS [@aosp-gsi]. If your own system starts and the GSI does not, your vendor part depends on a change that you
made in the framework, and the next version of Android will not start either.

**Step 6: one HAL at a time**, with its VTS test. Touch screen, sound, Wi-Fi, Bluetooth, sensors, camera, in the order of
the risk for the project, not of the ease.

**Step 7: SELinux enforcing, Verified Boot, updates.** Not at the end of the project: as soon as the step 4 is stable. The
public trees above still contain `androidboot.selinux=permissive`: it is the most common debt of a port, and the
CTS refuses it.

**Step 8: tests.** VTS, then CTS ([chapter 64](#ch-testing)), power, thermal behavior, start-up time.

### The files of the product {#sec-port-files}

The directory of a new board is described file by file in [chapter 12](#ch-products), with the fictional tablet `opal`. For a
bring-up, the variants matter more than the final product. Create three from the first week:

| Product | Contents | Used for |
|---|---|---|
| `opal_mini` | kernel, `init`, `adbd`, `logd`, `servicemanager`, no Java | steps 1 to 3, production tests, drivers |
| `opal_soft` | full system, software HALs | step 4; stays the reference when the hardware is suspected |
| `aosp_opal` | the product | the rest |

: Three products for one board {#tbl-port-products}

AOSP has models for the first one. `device/google/cuttlefish/shared/minidroid/device.mk` builds a system with 20
packages: `init_second_stage`, `linker`, `logd`, `servicemanager`, `apexd`, `debuggerd`, `toybox`.
`device/linaro/dragonboard/mini.mk` starts from `core_no_zygote.mk`, for the same usage on a board. It
builds quickly, it starts in seconds, and its log is short enough to be read completely.

## The boot chain with U-Boot {#sec-port-uboot}

If the vendor supplies a boot loader for Android, use it: it knows the slots, Verified Boot, fastboot.
[Chapter 17](#ch-boot) explains these duties and the Generic Bootloader. On an industrial board the starting point is often
[U-Boot]{.idx key="U-Boot"}, which has everything necessary since the versions of 2024: a *boot method* for Android
[@port-uboot], fastboot, `libavb`.

```{.seq caption="Start with the Android boot method of U-Boot" #fig-port-uboot}
participants: ROM and SPL, U-Boot, eMMC or UFS, Kernel
ROM and SPL -> U-Boot: DRAM ready, TF-A and OP-TEE started
U-Boot -> eMMC or UFS: read misc: normal, recovery, bootloader?
eMMC or UFS --> U-Boot: mode, slot suffix (_a or _b), tries
U-Boot -> eMMC or UFS: vbmeta: verify boot and vendor_boot
U-Boot: choose the device tree, build the bootconfig
U-Boot -> Kernel: jump: Image, ramdisks, device tree
Kernel: init, first stage
```

The configuration of the Khadas VIM3 in U-Boot is a good model (`configs/khadas-vim3_android_defconfig`):

```
CONFIG_BOOTMETH_ANDROID=y        # misc, slots, boot and vendor_boot images
CONFIG_LIBAVB=y                  # Verified Boot
CONFIG_AVB_VERIFY=y
CONFIG_USB_FUNCTION_FASTBOOT=y   # flash by USB
CONFIG_FASTBOOT_FLASH_MMC_DEV=2
```

Read its source before you design the partitions: `boot/bootmeth_android.c` verifies and loads `boot` and `vendor_boot`,
and in the version of December 2026 it does not mention `init_boot`. The generic ramdisk of a
device launched with Android 13 or later is there ([chapter 13](#ch-images)): either the product keeps it in `vendor_boot`,
or you extend the boot method. This is typical of the work of this step: every piece exists, and one is missing.

Before you blame Android, verify by hand, at the U-Boot prompt:

```
=> part list mmc 2                       # is the GPT the one of the product?
=> bcb load 2 misc; bcb dump command     # is a recovery requested in a loop?
=> avb init mmc 2; avb verify _a         # does the signature pass?
=> bootflow scan -lb                     # which method finds what
```

(These commands were not executed for this book: they need a board.) The four classical errors of this
step:

- *The ramdisks overlap.* The kernel, two ramdisks, the device tree and the bootconfig must not cover each other
  after decompression. The symptom is a kernel that starts and does not find `/init`.
- *The bootconfig is missing.* Since image header 4 the `androidboot.*` parameters are after the ramdisk, and the kernel reads them only
  with `bootconfig` on its command line. The symptom: `ro.boot.*` properties are empty.
- *The storage has no name.* `androidboot.boot_devices=soc/ffe07000.mmc` tells the first stage which controller contains the partitions. The
  symptom: `init` waits for `/dev/block/by-name/super` for some seconds, then restarts.
- *The slot is never marked successful.* The board starts a few times, then stops. `update_verifier` and the boot HAL confirm the slot
  at the end of a boot: it is normal in step 3, and you must reset the counter yourself.

## Which HALs are mandatory? {#sec-port-hals}

The documents do not answer in one place. The framework compatibility matrix, which could, does not: in level 202604 it contains 92 entries,
and `libvintf` no longer reads an attribute `optional`. *Every* HAL of the matrix is optional; the matrix
only says which versions are accepted ([chapter 26](#ch-hal)). The answer has three levels.

**What the tests require.** `test/vts-testcase/hal/treble/vintf/DeviceManifestTest.cpp` checks a short list, with the name
of the vendor requirement: [health, power, gatekeeper, composer, graphics allocator and mapper, thermal, audio
core and effects]{.idx key="HAL!mandatory"}, and the USB gadget if the board has a device port. Security adds KeyMint, and each hardware
feature declared in `/vendor/etc/permissions` requires its HAL.

**What the boot requires.** This is a different list, and nobody writes it. For this book it was measured: on a second
virtual device, HAL packages were moved out of `/vendor/apex`, one at a time except in the lines of the NPU and of the 33 packages, and the device restarted:

| HAL removed | Result | What stops |
|---|---|---|
| `health` | no boot | system server: `BatteryService` throws an exception |
| `power` | no boot | system server: null pointer in `HintManagerService` |
| `graphics.composer` | no boot | SurfaceFlinger aborts: `failed to get hwcomposer service` |
| `graphics.allocator`, mapper | no boot | SurfaceFlinger, `media.swcodec`: `gralloc-mapper is missing` |
| Vulkan driver (`vulkan.pastel`) | no boot | SurfaceFlinger: `no suitable EGLConfig found` |
| `audio` | no boot | `audioserver` crashes in `AudioFlinger::onFirstRef()`; the system server waits |
| `boot` | boots | `update_engine` and `vold` report that there is no slot control |
| `npu`, but not its feature file | no boot | system server: `NpuManagerService` throws `Failed to get IScheduling service` |
| `keymint` | no boot | `keystore2` aborts, `vold` waits for it to open `/data`, `init` waits for `vold` |
| `gatekeeper` | boots | `gatekeeperd` reports that no HAL is declared; we did not test a password |
| 33 other packages, in one restart | boots | the Bluetooth process aborts; 62 services fewer |

: HAL packages removed: what happens to Android 17 {#tbl-port-removed}

The packages of the last line were removed *together*: camera, DRM, CAS, Bluetooth, Wi-Fi, radio, USB, thermal, light, vibrator, memtrack, GNSS, NFC, UWB, Thread, infrared, identity, OEM lock, Weaver, secure element,
AuthSecret, reboot escrow, confirmation UI, context hub, tethering offload, NPU, dumpstate, netlink interceptor, input processor. At the first attempt the feature file of the NPU stayed, and the device did not boot; at the second it was removed too. The framework starts without any of them, so a first boot needs very few HALs. Some of them are required by the tests all the same: the thermal HAL is on the list above.

KeyMint is the worst case for the one who searches. The screen stays black, and `adb` never answers: `/data` is encrypted, `init` is blocked in `mount_all`, and `adbd` is not started yet. Only the serial console, which the virtual device writes to a file of the host, shows the message that repeats:
`Waited one second for android.system.keystore2.IKeystoreService/default`.

The line of the NPU (a processor for neural networks) shows the most frequent error of a port. `NpuManagerService`, new in Android 17, starts if the *feature* `android.hardware.npu` is declared, by a file in `/vendor/etc/permissions`. We
removed the HAL and forgot the file: the system server threw an exception, restarted, and did this twenty times in a minute and a half. A feature and its HAL are added together, and removed together.

The power HAL is a surprise: its documentation presents it as a set of hints. The code of Android 17 reads the
structure `SupportInfo` without a test, and the vendor requirement guarantees that it exists. Read this table as a
description of one version, and repeat the measurement with yours.

**What can be a placeholder.** `hardware/interfaces` contains, for nearly each interface, a service in
`aidl/default/`, written as an example and as a target for the tests. It answers correctly, and does nothing:

| Needed | Placeholder in AOSP | What it does |
|---|---|---|
| Composer | `external/drm_hwcomposer` | real, for any DRM/KMS driver; without a connected screen it creates a *null display* |
| Allocator, mapper | `minigbm` or a DMA-BUF allocator | real, buffers in ordinary memory |
| Vulkan, OpenGL ES | SwiftShader (`vulkan.pastel`) with ANGLE | software rendering, a few frames per second on a small CPU |
| Health | `health/aidl/default` | reads `/sys/class/power_supply`, also without a battery |
| Power, thermal | `power/aidl/default`, `thermal/aidl/default` | accepts the hints, constant temperatures |
| Audio | `audio/aidl/default` | sound to nowhere, or to ALSA through the primary module |
| KeyMint | `security/keymint/aidl/default` | keys in software, *not secure* |
| Gatekeeper | `gatekeeper/aidl/software` | password check in software, *not secure* |
| Sensors, light, vibrator, GNSS, USB | `*/aidl/default` | plausible constant values |

: Software implementations that start a board {#tbl-port-software}

The Raspberry Pi port of Android 17 uses exactly these packages for its first level: `drm_hwcomposer`, `minigbm`, `keymint.rust_nonsecure`,
`gatekeeper.nonsecure`, `power`, `thermal`, `usb`. Mark them in the product, because a KeyMint without a TEE must not leave the
laboratory: a grep on `nonsecure` in the list of installed files is a good test for the CI.

To compare the plan with the reality, `examples/48-bringup/hals.py` reads the output of the program `vintf` of the device and the list of
`servicemanager`:

```
$ ./hals.py
declared     72 instances of 65 packages
registered   69
  not there  android.hardware.dumpstate.IDumpstateDevice/default
  not there  android.hardware.wifi.hostapd.IHostapd/default
  not there  android.hardware.wifi.supplicant.ISupplicant/default
not declared 24 packages of the matrix: automotive.audiocontrol ... tv.tuner usb.gadget ...
```

A HAL that is declared and not registered is an error, except for the lazy ones, started on demand, as the three
here. The opposite, a service that runs without a declaration, never registers: `servicemanager` refuses it, with the message
`Could not find ... in the VINTF manifest`.

## A boot that stops {#sec-port-stop}

"It does not boot" covers four different problems. Decide first which one you have:

| You see | Phase | Tool |
|---|---|---|
| nothing on the serial port | ROM, first loader | oscilloscope, USB download mode |
| U-Boot messages, then nothing | hand-over to the kernel | `earlycon`, address map |
| kernel messages, then a restart | drivers, or first stage of `init` | serial log; `androidboot.init_fatal_reboot_target=bootloader` |
| the boot animation, or a black screen with adb | services | `logcat`, below |
| restart after about a minute | watchdog, or a critical service | `ro.boot.bootreason`, tombstones |

: From the symptom to the phase {#tbl-port-phase}

In the fourth case, the log contains 30,000 lines in 90 seconds, because a dead service restarts and dies again. Nearly all messages
are consequences. Four questions give the cause: which milestone was reached last? who dies? with which message? who
waits for whom? `examples/48-bringup/bootstop.py` extracts them. Its table of [milestones]{.idx key="boot!boot\_progress events"} is
worth to be known by heart:

```{.python include="48-bringup/bootstop.py" snippet="milestones"}
```

The logs of the experiment above are in the example. Without the health HAL:

```
$ adb logcat -d -b all | ./bootstop.py
last milestone  boot_progress_pms_ready, 11.2 s after the start of the kernel
then            the other services: battery, window, input, network...
zygote          killed 23 times
system server   23 x RuntimeException: Failed to start service ...server.BatteryService: ...
                  <- NoSuchElementException: IHealth service instance default isn't ...
native crashes  none
waits           8 x activity
```

Without the graphics allocator, the first milestone is not far, and the culprit is native:

```
last milestone  boot_progress_preload_end, 49.9 s after the start of the kernel
then            the zygote starts the system server
zygote          killed 25 times
system server   none
native crashes  25 x /system/bin/surfaceflinger: gralloc-mapper is missing
                22 x media.swcodec oid.media.swcodec/bin/...: gralloc-mapper is missing
```

The case without audio is the most difficult to read: nothing restarts the zygote. `audioserver` dies every few seconds, the
system server waits for it in silence, and only the native crash gives the answer. When `waits` shows a service, ask in this order:
is it declared in VINTF, is its process alive (`getprop init.svc.<name>`), is it stopped by SELinux (`dmesg | grep avc`), does it wait
itself for another one? The program does not replace this reasoning, but the first five minutes.

[Chapter 61](#ch-debugging) covers what comes after: tombstones, ANR, a system server that is blocked and not dead. When a
new HAL is suspected, install `opal_soft` again: if the placeholder works, the problem is in your code.

## A product without a screen {#sec-port-headless}

Many embedded products have no display: a gateway, a payment module, an audio box. [Headless]{.idx key="headless product"}
Android has three forms, and the choice changes the cost by a factor of three:

1. *The complete framework with a null display.* `drm_hwcomposer` creates one when no connector exists. Applications
   run, services run, the screen can be read by `scrcpy` for the maintenance. It costs the memory of the framework and of
   its applications.
2. *The framework, without the graphical applications.* The same, with a product that removes the
   keyboard, the wallpapers, the telephone, and replaces the launcher by one application or service. It is what most products need.
   SystemUI is harder to remove: the lock screen and the window manager expect it. SurfaceFlinger, and therefore a composer and an
   allocator, remain necessary, as the [table](#tbl-port-removed) shows.
3. *Without the framework.* `init`, `servicemanager`, native daemons with AIDL: the model of minidroid and Microdroid. The product keeps the
   build system, SELinux, Verified Boot, the updates, the HALs. It has no applications, no permissions, no Java API. Compare
   seriously with a Linux distribution at this point ([chapter 67](#ch-choosing)).

## How long does it take? {#sec-port-effort}

No table of durations is true, but a plan needs one. The next one is an *estimate* of this author, for two engineers who already
know Android, one of them the kernel. The basis: the number of files and lines of the ports measured above, and one assumption, that 100
to 200 lines of tested system code per day is a good rhythm. Multiply for a first project.

| Work | Chip with a current BSP | Chip supported by Linux and Mesa, no BSP | Chip with an old BSP |
|---|---|---|---|
| Console, kernel, boot loader | 1-2 weeks | 4-8 weeks | 4-8 weeks |
| `init`, adb, minimal product | days | 2-3 weeks | 2-3 weeks |
| Framework with placeholders | days | 2-3 weeks | 2-4 weeks |
| Display and GPU | days | 3-6 weeks | depends on the supplier: 0 or impossible |
| Audio, touch, Wi-Fi, Bluetooth | 3-6 weeks | 6-10 weeks | 8-12 weeks |
| Camera with tuning | 1-3 months | 3-6 months | 3-6 months |
| SELinux, Verified Boot, updates | 2-4 weeks | 4-6 weeks | 4-6 weeks |
| VTS and CTS clean | 1-3 months | 3-5 months | 4-6 months |

: Estimated effort for a tablet, two engineers {#tbl-port-effort}

Three observations are more solid than the numbers. The camera and the certification take more time than everything that is visible in the
demonstration of the first month. The third column is not cheaper than the second one: an old BSP saves no work, and its end is unknown. And the
port is a small part of the life: a product maintained for eight years receives about eighty security updates and several kernels.

::: {.history title="From the 2014 course"}
Porting meant to copy the directory of the nearest device, to patch the kernel, and to modify the framework until the board
started; the result was frozen at its version. Treble (Android 8), the GKI (Android 12) and AIDL HALs moved the
work into a vendor part with a tested interface. The first start is not faster. The second version is.
:::

::: exercises
1. Run `bootstop.py` on the files of `examples/48-bringup/data` without looking at their names, and find the missing HAL of each. Which one
   needs a second source of information?
2. With `adb shell su root vintf` and `hals.py`, find a HAL of Cuttlefish that is in the matrix with a higher version than the
   declared one. What would a certification require?
3. On the second virtual device (`CVD_NUM=2`), follow the README of the example to remove the `thermal` HAL. Predict the result, then
   verify. Restore the images afterwards.
4. Take the sources of `device/amlogic/yukawa`. List the changes that it needs to follow the rules of Android 17: HIDL services, SELinux,
   image header, kernel.
5. Your supplier proposes a chip with Android 13, kernel 5.15, and a GPU binary. Write the ten questions of your first
   meeting, and the answers that end the discussion.
6. Design the headless product of a gateway: which of the three forms, which HALs, how do you read its state without a screen?
7. Write a CI check that fails if a `nonsecure` package is in the installed files of a `user` build.
:::

## Going further {#sec-port-further}

The page about bring-up of source.android.com and the vendor test suite [@port-vts] define what "finished" means. The three public trees of
this chapter are worth a complete reading: `device/linaro/dragonboard`, `device/amlogic/yukawa`, and the Raspberry Pi manifest. The
documentation of U-Boot has a chapter about Android [@port-uboot].
