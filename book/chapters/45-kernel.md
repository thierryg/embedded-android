# The Android Kernel {#ch-kernel}

Which kernel does an Android device run, who builds it, and what may a product change in it? In
2014 the answer was: a private copy of Linux with thousands of patches, compiled by each device
maker. Today it is: one binary per architecture and Linux version, built by Google, completed by
modules that the vendor compiles against a frozen interface. This chapter explains the branches,
the interface, the modules and the build, and then what became of the "Androidisms" of 2014. The
driver itself is the subject of [chapter 58](#ch-linux-basics).

## From Linux to the device {#sec-kernel-branches}

The [Android common kernels]{.idx key="kernel!Android common (ACK)"} (ACK) are the branches of
`kernel/common` on android.googlesource.com. They are Linux, plus the patches that Android needs
and that are not yet, or will never be, in Linux [@arch-ack]. The development branch,
`android-mainline`, receives each release and each release candidate of Linus Torvalds. When a Linux
release is declared LTS ([long-term support]{.idx key="kernel!LTS"}), a branch leaves
`android-mainline` and takes the name of the Android release and of the kernel: `android17-6.18`.
From then on it receives every stable release `6.18.y`.

![From Linux to the kernel of a device](figures/ch45-branches.pdf){#fig-kernel-branches width=92%}

A branch goes through three phases:

- *development*: features are accepted;
- *stabilization*: the interface for modules is recorded; a change may still break it, at fixed
  dates, and then increments a number, the KMI generation;
- *KMI frozen*: until the end of its life, nothing may break the interface, except a security problem
  without another solution.

The release string of the running kernel says all this:

```
$ adb shell uname -r
6.18.32-android17-5-g7db742ad9d16-ab16041044
```

| Field | Meaning |
|---|---|
| `6.18.32` | Linux 6.18, 32nd stable release |
| `android17` | the Android release for which the branch was made |
| `5` | KMI generation: modules built for another number must be rebuilt |
| `g7db742ad9d16` | commit of `kernel/common` |
| `ab16041044` | build on `ci.android.com`: binaries, headers and symbols can be downloaded |

: The release string of a GKI kernel {#tbl-kernel-release}

The patch types of the ACK have fixed prefixes, defined in the `README.md` of `kernel/common`.
`UPSTREAM:` and `BACKPORT:` come from Linux, `FROMGIT:` from the tree of a maintainer, `FROMLIST:` from
a mailing list, `ANDROID:` from nobody else. Google asks for the first ones and accepts the last with
reluctance. The prefixes are also a tool for you: `git log --oneline | grep ANDROID:` shows what
separates the branch from Linux.

### Versions and support {#sec-kernel-versions}

An Android release accepts several kernels, because a device keeps the kernel branch of its launch
when its system is updated. The reverse is not supported: `android17-6.18` cannot run Android 16.

| ACK branch | Launch | End of support | Android releases tested |
|---|---|---|---|
| `android12-5.10`, `android13-5.10` | 2020-12-13 | 2027-07-01 | 12 or 13, to 17 (before QPR1) |
| `android13-5.15` | 2021-10-31 | 2028-07-01 | 13 to 17 |
| `android14-5.15` | 2021-10-31 | 2028-07-01 | 14 to 17 |
| `android14-6.1` | 2022-12-11 | 2029-07-01 | 14 to 17 |
| `android15-6.6` | 2023-10-29 | 2028-07-01 | 15 to 17 |
| `android16-6.12` | 2024-11-17 | 2029-07-01 | 16, 17 |
| `android17-6.18` | 2025-11-30 | 2030-07-01 | 17 |

: Kernel branches supported in December 2026 [@arch-ack] {#tbl-kernel-versions}

Beginning with 6.6, a branch is supported for four years instead of six. A product that must live
longer than that has to change its kernel during its life, or to maintain it alone.

A second, shorter clock applies to each stable release. The file `kernel/configs/kernel-lifetimes.xml`
lists the releases that Google has published for each branch, each with an end date, at most 17 months
later. The VTS test `gki/eol_enforcement_test.cpp` (project `test/vts-testcase/kernel`) reads this file
on the device and fails when the running release is too old. A certified device therefore updates its
kernel at least once a year.

## One image and its modules {#sec-kernel-gki}

Before the GKI every device had its own kernel, and up to half of its code came neither from Linux nor
from the common kernel [@kernel-gki]. A security fix had to be merged in each of them. The
[Generic Kernel Image]{.idx key="kernel!GKI"} (GKI) separates the two parts: the core is compiled
once, by Google; everything that depends on the SoC or on the board becomes a loadable module. A
device that launches with Android 12 or later and a kernel 5.10 or later must use the GKI.

```{.stack caption="Who builds which part of the kernel, and where it is stored" #fig-kernel-parts}
GKI, by Google [green]: `boot`: vmlinux, built-in drivers *2 | `system_dlkm`: GKI modules (zram, bluetooth, can, r8152...) *2
-- KMI: listed symbols, frozen types --
SoC vendor [orange]: `vendor_boot`: modules of the first stage (clocks, UFS, display) *2 | `vendor_dlkm`: the others (GPU, camera, Wi-Fi) *2
Device maker [blue]: `odm_dlkm`: modules of the board *2 | `dtbo`: overlays of the device tree *2
```

The parts on the device, in December 2026:

- `boot`: the kernel alone. The generic ramdisk is in `init_boot` ([chapter 13](#ch-images)).
- `system_dlkm`: modules built together with the GKI and signed with a key that exists only during
  that build. They have no stable interface with the image, so both are always updated together.
- `vendor_boot`: the [vendor ramdisk]{.idx key="ramdisk!vendor"}; its directory `/lib/modules` contains the modules that the first
  stage of `init` needs to reach the storage.
- `vendor_dlkm` and `odm_dlkm`: the modules that are loaded later, in dynamic partitions of their own,
  so that the vendor can update drivers without touching `vendor`.

On the virtual device, `/vendor/lib/modules` and `/system/lib/modules` are links to these partitions.
The image contains 24 MB of code, and very few drivers. Even the block device of a virtual machine,
`virtio_blk`, is a module: without a correct vendor ramdisk the kernel does not find its disk.

::: {.history title="From the 2014 course"}
The course took a kernel from Google or from kernel.org, ran `make menuconfig`, compiled a
`zImage`, copied four files to a numbered directory, and restored the tree with `make mrproper`. That
remains the way to work on a board that is not certified. On a certified device, the image is not
compiled by you at all. The architectures of the course (MIPS, PowerPC, SH, 32-bit ARM kernels) have
no GKI: only `aarch64` and `x86_64` exist.
:::

### Loading at boot {#sec-kernel-loading}

Text files describe the [modules]{.idx key="kernel module!load list"} of a directory. `depmod` generates the first three from the modules
themselves; the build writes the others from variables and files of the product.

| File | Content |
|---|---|
| `modules.dep` | for each module, those it needs, across partitions |
| `modules.alias` | hardware identifiers handled by each module |
| `modules.softdep` | optional dependencies, declared with `MODULE_SOFTDEP()` |
| `modules.options` | parameters: `options mac80211_hwsim radios=0` |
| `modules.load` | what to load, in which order |
| `modules.blocklist` | what must not be loaded automatically |

: The files of a module directory {#tbl-kernel-modfiles}

`LoadKernelModules()` in `system/core/init/first_stage_init.cpp` reads `/lib/modules/modules.load` of
the ramdisk, or `modules.load.recovery` and `modules.load.charger` in these modes, and loads the
list with `libmodprobe` (`system/core/libmodprobe`). The kernel log of the device shows it:

```
[    0.397066][    T1] init: Loading module /lib/modules/virtio_dma_buf.ko with args ''
[    0.397717][    T1] init: Loaded kernel module /lib/modules/virtio_dma_buf.ko
...
[    0.519087][    T1] init: Loaded 19 modules from /lib/modules
[    0.519122][    T1] init: Loaded 19 kernel modules took 127 ms
```

A real SoC also needs its clocks, regulators, pin controller, IOMMU and UFS host in this list, and the
step becomes a visible part of the boot. The boot
parameter `androidboot.load_modules_parallel` loads them in several threads: `true` uses all the
processors, `performance` and `conservative` choose other policies. Parallel loading reveals
missing dependencies between modules, because the order of `modules.load` no longer hides them.

The second group is loaded by the vendor, with no imposed method. The virtual device starts a
service during `early-init` (`device/google/cuttlefish/shared/config/init.vendor.rc`), so that the
modules load in the background:

```
on early-init
    ...
    # start module load in the background
    start vendor.dlkm_loader
```

```{.seq caption="The modules of the virtual device during the boot" #fig-kernel-load}
participants: Bootloader, Kernel, init (stage 1), init (stage 2), dlkm_loader
Bootloader -> Kernel: boot + ramdisks, concatenated
Kernel -> init (stage 1): /init
init (stage 1) -> Kernel: 19 modules of vendor_boot
init (stage 1): the disk exists: mounts super, system, vendor_dlkm, system_dlkm
init (stage 1) -> init (stage 2): exec
init (stage 2) -> Kernel: modprobe zram (system_dlkm)
init (stage 2) -> dlkm_loader: start
dlkm_loader -> Kernel: 34 modules of vendor_dlkm, those of system_dlkm that they need
```

The product makefile chooses the partition of each module with a variable:
`BOARD_VENDOR_RAMDISK_KERNEL_MODULES`, `BOARD_VENDOR_KERNEL_MODULES`, `BOARD_ODM_KERNEL_MODULES`,
`BOARD_SYSTEM_KERNEL_MODULES`; the suffix `_LOAD` gives the order when it matters [@kernel-modules-doc].
Put a module in the ramdisk only if the first stage needs it: the ramdisk is read by the bootloader,
before any parallel work is possible.

## The interface of the modules {#sec-kernel-kmi}

A module compiled today must still load in the image that Google publishes in three years. Linux
promises nothing like that: its internal interfaces change with each release. Android creates the
promise inside one branch. The [Kernel Module Interface]{.idx key="kernel!KMI"} (KMI) is the set of
functions and variables that modules use, with every type that is reachable from them.

![How the interface is kept](figures/ch45-kmi.pdf){#fig-kernel-kmi width=88%}

**[Symbol lists]{.idx key="kernel!symbol list"}.** Each partner extracts the undefined symbols of its modules and submits them as a file:
`gki/aarch64/symbols/qcom`, `mtk`, `exynos`, `pixel`, `unisoc`, `imx`, `db845c`, `virtual_device`...
Together the arm64 lists of the commit of our device contain 9422 symbols. The union does two things.
It defines what is monitored. And it defines what is *exported*: with `CONFIG_TRIM_UNUSED_KSYMS`, a
symbol that is in no list does not exist for a module, even if Linux exports it.

**The definition.** `gki/aarch64/abi.stg` describes the listed symbols and their types, layout
included. Each change proposed to the branch is compared with it, and a difference blocks the change.
Adding a symbol is accepted during the frozen phase; changing one is not.

**The checksums.** `CONFIG_MODVERSIONS` gives each exported symbol a 32-bit checksum of its type. In
6.18 the tool `gendwarfksyms` computes it from the debug information of the compiler, which also works
for Rust. `modpost` copies the checksums that a module needs into its section `__versions`. At load time
the kernel compares (`check_version()`, `kernel/module/version.c`). When both sides have
checksums, the version number in `vermagic` is ignored (`same_magic()`): this is why a module built
for 6.18.32 loads in 6.18.40.

**The padding.** A frozen structure cannot receive a new field, and LTS fixes sometimes need one. The
macros of `include/linux/android_kabi.h` prepare for it: `ANDROID_KABI_RESERVE(1)` reserves 64 bits, which
a later fix turns into a field with `ANDROID_KABI_USE()`. `ANDROID_VENDOR_DATA(1)`, in
`include/linux/android_vendor.h`, reserves 64 bits for the vendor.

**[Signatures]{.idx key="kernel module!signature"}.** The modules of `system_dlkm` are signed, those of the vendor are not. The kernel
accepts both, but `CONFIG_MODULE_SIG_PROTECT` keeps an unsigned module from exporting a symbol
that a GKI module exports: a vendor cannot replace the Bluetooth core and keep its name. The protection
against a malicious module is elsewhere: `dm-verity` for the partitions, and SELinux, which lets few
domains load modules ([chapter 49](#ch-selinux)).

### A module for a device that you do not control {#sec-kernel-ownmodule}

Because the interface is public, a module for an unmodified device can be compiled with published files
only. The example `examples/45-gki-module` does it for the running virtual device. The build number at
the end of `uname -r` leads to the headers, the configuration and `Module.symvers`; the scripts of the
kernel come from the commit in the same string. Nothing of the kernel itself is compiled.

```{.bash include="45-gki-module/kernel.sh" snippet="prepare"}
```

The preparation downloads about 80 MB and takes less than a minute. A module then takes two seconds:

```
$ ./kernel.sh module .
$ adb shell su root insmod /data/local/tmp/opal_hello.ko
$ adb shell cat /proc/opal_hello
hello from 6.18.32-android17-5-g7db742ad9d16-ab16041044, called by cat (17675)
```

The same directory shows the limit. `outside/outside.c` calls `of_find_compatible_node()`, which Linux
exports. The function is in the arm64 list, but in no list for x86_64:

```
ERROR: modpost: "of_find_compatible_node" [outside.ko] undefined!
```

There are three ways out: use another function (here `bus_find_device()` is available), add the symbol to
the list of your platform and wait for the next GKI release, or, for a device without
certification, build your own kernel. Copying the kernel function into the module is the fourth way
that one finds in products, and a source of bugs.

`kmi.py` reads the section `__versions` and compares it with a `Module.symvers`. Use it before
you flash modules and a kernel that come from two builds:

```{.python include="45-gki-module/kmi.py" snippet="elf"}
```

```
$ ./kmi.py kernel_x86_64_Module.symvers system_heap.ko vkms.ko
system_heap.ko: 47 ok, 0 CHANGED, 0 MISSING  [6.18.32-android17-5-... SMP preempt ...]
vkms.ko: 140 ok, 0 CHANGED, 0 MISSING  [6.18.32-android17-5-... SMP preempt ...]
```

`CHANGED` means that a type is different: the module would fail with `disagrees about version of symbol`.
`MISSING` means that the symbol belongs to another vendor module, or that it is not in the KMI.

::: warning
The example uses the Clang of the NDK, not the version that built the kernel. Android guarantees the
interface only for the toolchain of the branch: some layouts and the control-flow integrity checks
(`CONFIG_CFI`) depend on the compiler. For a product, use the DDK of the next section.
:::

### Vendor hooks {#sec-kernel-hooks}

A scheduler policy or a memory reclaim heuristic cannot be moved to a module, since it is a line in the
middle of a core function. For these cases the ACK contains [vendor hooks]{.idx key="kernel!vendor hooks"}:
tracepoints without trace, to which a module attaches a function. The declarations are in
`include/trace/hooks/`, the exports in `drivers/android/vendor_hooks.c` (more than 600 of them in 6.18):

```c
DECLARE_HOOK(android_vh_shrink_folio_list,
	TP_PROTO(struct folio *folio, bool dirty, bool writeback,
		bool *activate, bool *keep),
	TP_ARGS(folio, dirty, writeback, activate, keep));
```

The module calls `register_trace_android_vh_shrink_folio_list(function, data)`. An argument that is a pointer
(`bool *activate`) lets the module change the decision. Two families exist:

| | `android_vh_*` | `android_rvh_*` (restricted) |
|---|---|---|
| Macro | `DECLARE_HOOK` | `DECLARE_RESTRICTED_HOOK` |
| Context | not preemptible, like any tracepoint | may sleep, when the caller may |
| Functions attached | several | two at most; the second gets no private data |
| Removal | possible | impossible: the module can never be unloaded |
| Cost when unused | a patched jump, no test | the same |

: The two kinds of vendor hooks {#tbl-kernel-hooks}

A hook is part of the KMI like a function: its symbols (`__tracepoint_android_vh_...`) must be in a list.
The arm64 lists contain 751 of them, the x86_64 lists three. A hook couples the module to an internal
detail of the kernel, and has to be proposed again for each new branch. Before you ask for one, look at
what became configurable: `sched_ext` schedulers in BPF, multi-generational LRU, `uclamp`, `cgroup` v2.

## The configuration {#sec-kernel-config}

One file configures the GKI of an architecture: `arch/arm64/configs/gki_defconfig`, a list of 834 lines
that differ from the defaults of Linux. A vendor cannot change it. Some options cannot even be chosen in
a menu, since they are selected only by drivers that the vendor builds as modules. The ACK selects them
with artificial options, `CONFIG_GKI_HIDDEN_DRM_CONFIGS` and its relatives (`init/Kconfig.gki`).

The configuration of a running kernel is in `/proc/config.gz`. Some choices that surprise
people who come from other Linux systems:

| Option | Value | Consequence |
|---|---|---|
| `DEVTMPFS` | off | `ueventd` creates every file in `/dev` ([chapter 19](#ch-initrc)) |
| `SYSVIPC` | off | no `shmget()`, no System V semaphores |
| `DEVMEM` | off | no `/dev/mem`: no register access from a process |
| `MODULE_FORCE_UNLOAD`, `..._LOAD` | off | a module in use cannot be removed |
| `MTD`, `SQUASHFS` | off | raw flash and SquashFS need vendor modules, or another kernel |
| `CFI`, `INIT_ON_ALLOC_DEFAULT_ON` | on | an indirect call with a wrong type is fatal; memory is cleared |
| `IKCONFIG_PROC` | on | the configuration can be read from the device |
| `HZ` | 250 | resolution of `jiffies`: 4 ms; use `hrtimer` for less |
| `LTO`, `AUTOFDO_CLANG` | off, on | optimized with recorded profiles, not with link-time optimization |

: Choices of the GKI 6.18 for x86_64 {#tbl-kernel-choices}

### Requirements {#sec-kernel-requirements}

Until kernel 6.12, each version has a list of [required options]{.idx key="kernel!configuration"} in the project `kernel/configs`:
`b/android-6.12/android-base.config` has 261 lines, and `android-base-conditional.xml` adds rules that apply to one
architecture. (The letter is the Android release: `t` for 13, `u` 14, `v` 15, then `b` for 16 and `c` for 17.)
The build copies them into the framework compatibility matrix, `/system/etc/vintf/compatibility_matrix.*.xml`,
and `libvintf` compares the matrix with `/proc/config.gz` during the tests and before an update
([chapter 26](#ch-hal)).

For 6.18 this list is empty. The matrix contains one line:

```
<kernel version="6.18.0" level="202604"/>
```

The image comes from Google, with a known configuration; the tests that remain examine the
image and not its options. The lists of the older branches stay in force for the devices that use them.
They are also the best documentation for a kernel that you configure yourself, for a board that will
never be certified. `examples/45-kernel-config` applies them to any configuration:

```{.python include="45-kernel-config/kconfig_check.py" snippet="rules"}
```

Applied to the running 6.18 with the list of 6.12, it finds three differences, all of them changes of
Linux: `NF_CT_PROTO_DCCP` was removed with the DCCP protocol, `SCHED_DEBUG` is no longer an option, and
`CFI_CLANG` is now called `CFI`.

```
CONFIG_NF_CT_PROTO_DCCP: required y, found (unknown option)
CONFIG_SCHED_DEBUG: required y, found (unknown option)
CONFIG_CFI_CLANG: required y, found (unknown option)
273 requirements, 3 not satisfied
```

## Building: Kleaf and the DDK {#sec-kernel-build}

The common kernels are built with Bazel, through a layer named [Kleaf]{.idx key="kernel!Kleaf"}
(`kernel/build`, directory `kleaf`). Kleaf starts the usual `make`, but in a sandbox, with a compiler, tools
and headers that are all in the source manifest. Two machines produce the same image, and a build
does not depend on what is installed.

```
$ repo init -u https://android.googlesource.com/kernel/manifest -b common-android17-6.18
$ repo sync -c -j8
$ tools/bazel run //common:kernel_aarch64_dist -- --destdir=out/dist
$ tools/bazel run --page_size=16k //common:kernel_aarch64_dist -- --destdir=out/dist16k
```

| Command | Purpose |
|---|---|
| `tools/bazel run //common:kernel_x86_64_config -- menuconfig` | edit the configuration |
| `tools/bazel build --config=fast ...` | shorter build for development: caches, no LTO |
| `tools/bazel run //common:kernel_aarch64_abi_update_symbol_list` | extract the symbols |
| `tools/bazel run //common:kernel_aarch64_abi_update` | rewrite `abi.stg` |
| `tools/bazel run //common-modules/virtual-device:virtual_device_x86_64_dist` | modules of Cuttlefish |

: Commands of Kleaf {#tbl-kernel-kleaf}

These commands come from the documentation [@kernel-kleaf] and from the build log of the kernel of the
device; the complete build was not run for this book. To test an image without
flashing, give it to the virtual device: `launch_cvd --kernel_path=bzImage --initramfs_path=initramfs.img`.

The [Driver Development Kit]{.idx key="kernel!DDK"} (DDK) is the part of Kleaf for modules. A module is
declared in a `BUILD.bazel` file; the DDK writes its `Makefile`, checks the headers that it uses,
and compiles it against a kernel, built from sources or downloaded.

```{.python include="46-char-driver/aosp/BUILD.bazel" snippet="ddk"}
```

A workspace can use the prebuilt files of a published kernel, the same that our script downloads: the
script `init.py` of `kernel/build/bootstrap` takes the build number as an option (`--build_id`). This is
the recommended setup for a team that writes drivers and does not touch the kernel.

## What changed in recent kernels {#sec-kernel-recent}

**[Pages of 16 KB]{.idx key="page size, 16 KB"}.** On arm64 the kernel can use pages of 4, 16 or 64 KB. A 16 KB page means shorter
page tables, fewer TLB misses, and larger I/O, at the price of more unused memory at the end of each
mapping. The GKI exists in both sizes, and the user space has been able to run with both since Android 15
[@kernel-16k]. The product sets `PRODUCT_MAX_PAGE_SIZE_SUPPORTED := 16384`; each ELF file is
then aligned to 16 KB. For a driver, the work is to replace every 4096 by `PAGE_SIZE`, and to verify the
sizes of DMA buffers and of `mmap()` areas shared with user space. x86_64 has only 4 KB pages; the virtual
device can simulate 16 KB in user space. [Chapter 22](#ch-bionic) covers the native libraries.

**Proxy Execution.** A task that waits for a mutex normally sleeps, and its owner, perhaps in a
background group with few CPU rights, delays it: a priority inversion. With
[proxy execution]{.idx key="scheduler!proxy execution"} (`CONFIG_SCHED_PROXY_EXEC`), the scheduler keeps
the waiting task in its queue; when it selects it, it runs the owner of the mutex in its place, with the
time budget of the waiter. It extends priority inheritance to all scheduling classes, for the
mutexes of the kernel. In the 6.18 GKI it is compiled in and active:

```
$ adb shell su root cat /sys/kernel/sched_proxy_exec/enable
1
```

The boot parameter `sched_proxy_exec=0` disables it, which is useful when you look for the cause of a
regression.

**[Rust]{.idx key="Rust!in the kernel"}.** The GKI is compiled with `CONFIG_RUST=y`. Two drivers of our device are in Rust: the Binder
driver (`drivers/android/binder/*.rs`, built as the module `rust_binder.ko`) and ashmem
(`drivers/staging/android/ashmem.rs`). The C version of Binder is still present; the boot parameter
`binder.impl` chooses, and `binder_pick.c` unloads the version that is not wanted:

```
$ adb shell su root cat /sys/module/binder/parameters/impl
rust
```

[Chapter 24](#ch-binder) compares both. For your own drivers, Rust abstractions exist in 6.18 for
platform, PCI and USB drivers, and for the *misc* character devices (`samples/rust/`). They are not part of the
frozen KMI in the way C functions are: check that the symbols that your module needs are listed.

**[Schedulers in BPF]{.idx key="scheduler!sched\_ext"}.** `CONFIG_SCHED_CLASS_EXT` is on: a BPF program can replace the scheduling policy
at run time. It is a tool to test policies without a vendor hook.

## What Android changes in Linux {#sec-kernel-androidisms}

The slides of 2014 spend several pages on the [Androidisms]{.idx key="Androidisms"}: wakelocks, the low
memory killer, Binder, ashmem, the logger. A mainline kernel could not start Android. Most of them are now
in Linux, or were replaced by a general mechanism, or moved to user space. What remains is
mostly virtualization, hooks for the modules, and parts of the storage and USB drivers.
[The next chapter](#ch-android-kernel) measures the difference with Linux 6.18.32 and explains each mechanism.

::: {.history title="From the 2014 course"}
"Kernel 3.3 has most Androidisms, except the wakelocks driver." The course advised to start from the kernel
of Google rather than from kernel.org. For a certified device this is no longer a choice, and for the
others the question is now which vendor drivers exist for a given Linux version ([chapter 60](#ch-porting)).
:::

## Choosing a kernel for a product {#sec-kernel-choosing}

| | GKI + vendor modules | ACK, own build | Linux from kernel.org |
|---|---|---|---|
| Certification (GMS, VTS) | required | approved builds only | not possible |
| Changes in the core | hooks and new symbols only | free | free |
| Security updates | new `boot` image, modules unchanged | merge, build, test | the same |
| Debugging options (KASAN, lockdep) | a debug build, never shipped | free | free |
| Support | Google: 4 years | yours | kernel.org, 2 years or more for LTS |
| Good for | products with Google services | industrial devices with an ACK from the SoC vendor | boards supported by mainline |

: Three ways to get a kernel {#tbl-kernel-choice}

A partner of Google can obtain an exception for its own build of the ACK; `approved-ogki-builds.xml` in
`kernel/configs` lists the approved ones. The second column has a trap: once the core is modified, the modules must be rebuilt at each merge, and the
product returns to the situation of 2014. Even without certification, keep the discipline of the
GKI: a core without modifications, everything else in modules, the KMI checks enabled. The cost is small
at the start and very high later.

::: exercises
1. On the virtual device, find for five modules of `lsmod` the partition and the file that they come
   from, and what caused them to be loaded.
2. Run `examples/45-gki-module`, then write a module that prints the name of the current process every
   second with a `timer_list`. Which symbols does it import? Verify with `kmi.py -v`.
3. Take `/proc/config.gz` of a phone or of an emulator that you own, and check it with the requirements
   of its kernel version. Explain each difference.
4. A vendor module fails with `disagrees about version of symbol module_layout`. What does this say about
   the build, compared with the same message for a single driver function?
5. A frozen structure of the KMI needs a new `u32` field for a security fix. Describe two ways to add it.
6. Your driver needs `of_find_compatible_node()` on x86_64. Compare the delay and the risk of the solutions
   given in the text.
7. Boot the second virtual device with `sched_proxy_exec=0` and verify the result in `/sys/kernel`. How would
   you measure a difference?
:::

## Going further {#sec-kernel-further}

The pages of source.android.com on the kernel [@arch-ack; @kernel-gki; @kernel-stable-kmi], the
documentation of Kleaf in its own repository [@kernel-kleaf], and the file `README.md` of `kernel/common`
are kept up to date. `Documentation/scheduler/sched-ext.rst` in Linux documents the schedulers in BPF.
