# What Android Adds to Linux {#ch-android-kernel}

In 2008 Android came with its own Linux: a set of drivers that nobody else used, and a power management
that the kernel community refused. In 2026 the Android kernel is an LTS release plus a list of patches.
What is on this list? Why is it not in Linux? What does each mechanism do, which program of Android uses
it, and where is it visible on a device? This chapter answers with the sources of `android17-6.18`,
commit `7db742ad9d16`, the one that runs in our virtual device. How to build this kernel and how to write
modules for it is the subject of [chapter 56](#ch-kernel).

## The difference, measured {#sec-ak-measure}

Most descriptions of the [Android common kernel]{.idx key="Android common kernel!difference with Linux"}
give no numbers. They are easy to obtain, without the history of Linux
(several GB). The server android.googlesource.com serves any directory of any commit as an archive,
and it also stores the stable releases of kernel.org. The device says which commit it runs (`uname -r`); its
stable release, 6.18.32, is one of the parents of a merge below it. `examples/45b-android-kernel`
downloads a directory from both commits and compares it:

```{.python include="45b-android-kernel/ack_diff.py" snippet="compare"}
```

```
$ ./ack_diff.py drivers/android kernel/power
directory                  changed   new  gone    added  removed
drivers/android                 26    10     2     4010      494
kernel/power                    11     1     0      604       86
```

For the whole tree, the result is this: 89,449 files are identical, 1,634 are changed, 594 are new, 12
are gone. 1,058,797 lines are added, but 860,013 of them are in `gki/`: the description of the module
interface and the symbol lists. About 199,000 lines of code and build files remain, and 18,947 lines of
Linux are removed. Android touches one file of Linux out of 40.

| Directory | Changed + new files | Lines added | What it contains |
|---|---|---|---|
| `arch/arm64` | 135 + 62 | 28,287 | pKVM: memory protection, modules in the hypervisor |
| `arch/x86` | 79 + 70 | 24,212 | pKVM for Intel |
| `drivers/iommu` | 24 + 25 | 12,545 | IOMMU drivers inside pKVM |
| `drivers/virt` | 7 + 31 | 9,916 | Gunyah and GenieZone hypervisors |
| `fs/incfs`, `fs/fuse`, `fs/f2fs` | 39 + 19 | 15,229 | installation while loading, FUSE with BPF |
| `mm`, `include/trace` | 71 + 76 | 10,726 | hooks, 16 KB pages, GCMA |
| `drivers/usb` | 31 + 7 | 4,806 | accessory function, events of the gadget |
| `drivers/md` | 9 + 4 | 4,024 | `dm-default-key`, `dm-user`, `dm-bow` |
| `drivers/android` | 26 + 10 | 4,010 | Binder priorities, hooks, `debug_kinfo` |
| `kernel/sched` | 25 + 2 | 3,368 | proxy execution, hooks |
| `drivers/staging` | 4 + 11 | 2,216 | ashmem in Rust |
| `kernel/power`, `drivers/cpufreq` | 20 + 4 | 1,184 | reasons of wakeups, CPU time per frequency |

: Where Android changes Linux 6.18.32 (main directories) {#tbl-ak-directories}

So the largest part is virtualization ([chapter 52](#ch-avf)), which is new, on its way to Linux, and
absent from most descriptions of the "Android kernel". The famous drivers of 2008 are a few thousand lines.

Each commit declares where it comes from with a [prefix]{.idx key="Android common kernel!commit prefixes"}
in its subject. The history can be read without the files: `git fetch --filter=tree:0
--shallow-since=2025-11-30` brings only the commit objects, 23 MB. Between the release of 6.18
and our build there are 10,643 commits without the merges:

| Prefix | Commits | Meaning |
|---|---|---|
| (none) | 6,241 | stable fixes of kernel.org, merged regularly |
| `ANDROID:` | 3,117 | only for Android; 1,287 of them for KVM and pKVM, 454 for the GKI and its lists |
| `UPSTREAM:` | 709 | cherry-pick of a commit of Linus's tree, unmodified |
| `FROMGIT:` | 161 | from the tree of a maintainer, not yet in Linus's tree |
| `FROMLIST:` | 135 | from a mailing list, still discussed |
| `BACKPORT:` | 107 | cherry-pick that needed changes |
| `Revert`, `Reapply` | 173 | often a fix that changes the frozen interface |

: Commits of `android17-6.18` since Linux 6.18 {#tbl-ak-prefixes}

The count starts at the creation of the branch: the older patches, carried from release to release in
`android-mainline`, are in the files but not in this table. Read the prefixes when you
search for a regression: an `ANDROID:` commit has no other user in the world than Android.

## Hooks for the modules {#sec-ak-hooks}

**Why.** The core of the GKI is the same binary for all devices, and vendors still have scheduler and
memory policies to add. Linux refuses such [vendor hooks]{.idx key="vendor hook!how it works"} on
principle: a hook without a user in the tree cannot be reviewed. Google accepts them, which makes them the
most typical patch of the Android kernel: 64 headers in `include/trace/hooks/`, 240 declarations in
`mm.h` alone, 137 in `sched.h`.

**How.** A hook is a tracepoint without a trace event. The core contains a call such as
`trace_android_vh_meminfo_proc_show(m)`, at the end of `/proc/meminfo`; when no function is attached, it is a
jump over a static branch. A module attaches a function with a pointer of its choice, which comes
back as first argument:

```{.c include="45b-android-kernel/hook/meminfo_hook.c" snippet="hook"}
```

This example cannot be loaded in the virtual device, and the reason shows how the mechanism is kept under
control. The kernel exports only the symbols of the lists, and the lists for x86_64 contain three hooks:

```
$ make
ERROR: modpost: "__tracepoint_android_vh_meminfo_proc_show" [meminfo_hook.ko] undefined!
```

On arm64 the same hook is in the lists of three phone vendors (`gki/aarch64/symbols/`). For the test,
`ack-kernel.sh` compiles a small x86_64 kernel from the same commit, without the trimming of symbols, and
`hookvm.sh` starts it in QEMU:

```
$ ./hookvm.sh bin/meminfo_hook.ko
Linux 6.18.32
before: 0 line
OpalBuffers:          42 kB
after: 0 line
```

**A trap.** The first version of this small kernel was compiled with GCC 11, and it died before its first
message. The cause is instructive. The core of the page allocator (`mm/page_alloc.c`) contains this in the
Android tree:

```c
	struct page *page;
	...
	trace_android_rvh_try_alloc_pages_gfp(&page, order, gfp, gfp_zone(gfp));
	if (page)
		goto out;
```

Without a module nobody writes `page`. The code works because the GKI is compiled with Clang and
`CONFIG_INIT_STACK_ALL_ZERO=y`, which sets every local variable to zero; GCC 11 has no such option. The sources of the
Android kernel are tested with one compiler and one configuration: if you change either, you test
alone.

**The data of the vendor.** A hook often needs to remember something in a structure of the core.
`ANDROID_VENDOR_DATA(1)` and `ANDROID_OEM_DATA(1)` reserve 64-bit fields for that
(`CONFIG_ANDROID_VENDOR_OEM_DATA`), and `ANDROID_KABI_RESERVE(1)` reserves space for the fixes of Google
(`CONFIG_ANDROID_KABI_RESERVE`). The headers contain 708 of the latter, in 143 files.
Two are used so far: one field of `struct readahead_control`, one of `struct task_struct`. The price
is memory: 8 bytes for each inode, page cache, task and socket, on every device.

[Chapter 56](#ch-kernel) covers the restricted hooks, the symbol lists and the monitoring of the
interface.

## Sharing memory: Binder, memfd, DMA-BUF {#sec-ak-sharing}

**Binder.** The mechanism is explained in [chapter 24](#ch-binder). For the kernel, remember four parts: the
C driver (`binder.c`), the driver in Rust that our device uses (`drivers/android/binder/`, 9,100 lines), the
allocator of the receive buffers, whose pages the memory reclaim can take back, and `binderfs`, which lets
each container have its devices. The two ioctls `BINDER_FREEZE` and `BINDER_GET_FROZEN_INFO` serve the freezer
described below. All this is in Linux. What the Android tree adds is the
[inheritance of the scheduling policy]{.idx key="Binder!priority inheritance"}: a few flags in the interface
(`FLAT_BINDER_FLAG_SCHED_POLICY_MASK`) and the file `prio.rs` in the driver. A real-time caller, such as an audio thread, makes the
receiving thread real-time during the call. Upstream, only the nice value is transmitted.

**[ashmem]{.idx key="ashmem!history"}, then memfd.** Android needs regions of memory without a name in
the file system, passed by file descriptor: windows of a database cursor, bitmaps, buffers of
the sensors. In 2008 Linux had only System V segments, which survive their users, and `shm_open()`. Hence a driver, with
two more ideas: a region can become read-only for the others, and *unpinned* pages can be dropped when memory is
short. Linux 3.17 added `memfd_create()` and *seals* for the first idea; Android gave up the second.

```{.c include="45b-android-kernel/shared.c" snippet="memfd"}
```

```
$ adb shell /data/local/tmp/shared memfd
receiver reads: written by the owner
receiver cannot map for writing: Operation not permitted
  7d377a819000-7d377a919000 rw-s 00000000 00:01 6843       /memfd:opal-table (deleted)
```

`F_SEAL_FUTURE_WRITE` (Linux 5.1) was written by an Android developer for this case: the owner keeps its
writable mapping, nobody else gets one. The driver left Linux in 5.18. Android keeps it for
applications that target older API levels, and rewrote it in Rust (`drivers/staging/android/ashmem.rs`,
2,100 lines with its helpers); it now stores the data in a memfd. `use_memfd()` in
`system/core/libcutils/ashmem-dev.cpp` makes the choice: memfd when the vendor part of the device has the API
level 202604 or more and the application targets API 37. On the device, the system server has 38
memfd and no ashmem region:

```
$ adb shell su root sh -c 'ls -l /proc/$(pidof system_server)/fd' | grep -c memfd
38
```

**[ION]{.idx key="ION"}, then the [DMA-BUF heaps]{.idx key="DMA-BUF!heaps"}.** A video frame is written by the
decoder, read by the GPU, and scanned by the display controller. Each device sees memory through its
own IOMMU or needs contiguous pages. Before 2011 each SoC vendor had its allocator (`pmem`, `nvmap`,
`cmem`) [@ak-lwn-ion]. ION gave one file, `/dev/ion`, with numbered heaps. Two defects remained: the numbers had a
different meaning on each device, and one SELinux rule opened all the heaps. Since Linux 5.6
each heap is a device file with a name, and its result is a standard DMA-BUF, the object with
which drivers of Linux share buffers:

```{.c include="45b-android-kernel/shared.c" snippet="dmabuf"}
```

![One buffer, several devices](figures/ch45b-dmabuf.pdf){#fig-ak-dmabuf width=88%}

`system` returns ordinary pages, in blocks of 1 MB, 64 KB or one page, zeroed by the allocator. In the
Android tree it also exists as `system-uncached`: the CPU writes directly to memory, and no cache
maintenance is needed at each frame. The `cma` heap returns contiguous memory. The
[protected heaps]{.idx key="DMA-BUF!protected heap"} (`system-secure` and its variants) are in modules of the
SoC vendor: their memory is not accessible to the CPU, and serves the decoding of films with DRM. In
our device `system_heap.ko` is itself a module: the GKI contains only the framework. The library is
`system/memory/libdmabufheap`, the main client is the allocator of graphics buffers
([chapter 40](#ch-graphics)).

**Who holds the buffers?** A DMA-BUF belongs to no process, and the usual tools do not see it. Android
has invented three answers in sequence. Files in `/sys/kernel/dmabuf/buffers/` (Linux 5.15) were slow to
create, one directory for each buffer. An iterator in BPF replaces them (Linux 6.16):
`/sys/fs/bpf/dmabuf/prog_dmabufIter_iter_dmabuf`, read by `dmabuf_dump -b`. The third is only
in the Android tree: `struct task_dma_buf_info` counts the buffers of each process that has a
file descriptor or a mapping, and `/proc/PID/dmabuf_rss`, `dmabuf_pss` and `dmabuf_rss_hwm` give the
total in bytes, at the cost of one read:

```
$ adb shell su root sh -c 'cat /proc/$(pidof surfaceflinger)/dmabuf_rss'
23138304
$ adb shell su root dmabuf_dump | tail -1
dmabuf total: 51136 kB kernel_rss: 0 kB userspace_rss: 95536 kB userspace_pss: 51136 kB
```

## When memory is short {#sec-ak-pressure}

**[Low memory killer]{.idx key="low memory killer!in the kernel"}.** Android keeps the applications that the
user has left, and must kill them, in the right order, before the kernel runs out of
memory. The driver of 2008 was a *shrinker*: called during memory reclaim, it compared the free pages with six
thresholds, `minfree`, and killed the process with the highest `oom_score_adj`. A shrinker
that kills is slow when it matters, blocks the reclaim, and does not know the difference
between free memory and memory easy to free. Linux removed the driver in 4.12. The daemon `lmkd` replaced it
([chapter 32](#ch-memory)), and the kernel received general mechanisms, all of them written for this need and
all in Linux:

```{.seq caption="Killing a cached application in Android 17" #fig-ak-lmkd}
participants: Kernel, lmkd, ActivityManager, Cached app
ActivityManager -> lmkd: socket: pid, uid, oom_score_adj
lmkd: pidfd_open(pid): the number cannot be reused
Kernel -> lmkd: PSI: tasks stalled 70 ms in 1 s
lmkd: free pages, swap, refaults: must we kill?
lmkd -> Cached app: pidfd_send_signal(SIGKILL) or cgroup.kill
lmkd -> Kernel: process_mrelease(pidfd): free its memory now
Kernel --> lmkd: BPF ring buffer: reclaim events
```

- [PSI]{.idx key="PSI"} (*pressure stall information*, Linux 4.20, triggers in 5.2) measures the time during
  which tasks wait for memory. A program writes a threshold in `/proc/pressure/memory` and waits with
  `epoll()`. In the Android tree the rights of these files are left to SELinux.
- A *pidfd* (Linux 5.3) designates a process without the race on its number.
- `process_mrelease()` (Linux 5.15) frees the memory of a dying process from the context of the caller.
  Without it, a victim that waits for a lock keeps its memory.
- BPF programs (`/sys/fs/bpf/memevents/`) tell `lmkd` about direct reclaim and `kswapd`, without polling
  `/proc/vmstat`.

The descriptors of the daemon are the best description of its work:

```
$ adb shell su root sh -c 'ls -l /proc/$(pidof lmkd)/fd' | awk '{print $NF}' | sort | uniq -c | sort -rn
     53 anon_inode:[pidfd]
      6 anon_inode:bpf-prog
      6 anon_inode:[perf_event]
      3 /proc/pressure/memory
      ...
```

**[zram]{.idx key="zram!in the kernel"}.** Phones swap to compressed memory, since flash wears out.
The driver is in Linux since 3.14. Android 17 uses `lz4`, keeps idle pages recompressed or written to a
file (`mmd`, the new memory daemon, [chapter 32](#ch-memory)), and adds an ioctl interface to the driver
(`CONFIG_ZRAM_ANDROID_IOCTL`, `zram_ioctl.c`). On our device 72 MB of pages occupy 20 MB (`mm_stat`).

**[Multi-generational LRU]{.idx key="multi-generational LRU"}** (Linux 6.1, written at Google) groups the pages by age,
with the *accessed* bits of the page tables, instead of two lists. `/sys/kernel/mm/lru_gen/enabled` is
`0x0007`: everything on. `min_ttl_ms`, which protects the working set of the last N milliseconds, is 0:
`lmkd` decides. Per-VMA locks (Linux 6.4) let threads of a process take page faults while another
one calls `mmap()`; they replaced the *speculative page faults*, a patch that Android carried in its 5.10
and 5.15 branches only.

**[GCMA]{.idx key="GCMA"}** (*guaranteed contiguous memory allocator*). A device without IOMMU sometimes needs
many contiguous pages at once. CMA reserves them and lends them to movable pages in the meantime, but moving
these pages away can take long, or fail. GCMA, only in the Android tree, lends it to the page cache as *cleancache*:
pages that can be dropped at any time. `/sys/kernel/mm/gcma/` counts them. Our virtual
device has no CMA region, so the counters stay at 0.

**Pages of 16 KB.** The support in arm64 is in Linux. The Android tree adds the transition: when the dynamic linker
extends the segments of a library aligned to 16 KB on a 4 KB kernel, `mm/pgsize_migration.c` hides the
padding in `/proc/PID/maps`, because applications that parse this file would break, and avoids
to load it. `mm/page_size_compat.c` does the opposite for x86_64: a 4 KB kernel that behaves in its system calls as
if pages had 16 KB, to test applications in the emulator.

**Errors.** [KFENCE]{.idx key="KFENCE"} (Linux 5.12) puts one kernel allocation from time to time, here every
500 ms, between two forbidden pages; a bug that no test reproduces is caught on one of a million devices.
KASAN with the memory tags of ARM (`CONFIG_KASAN_HW_TAGS`) is compiled in the arm64 GKI and active
only when the boot loader enables MTE. `page_pinner`, which found who blocks the migration of a page, was in the
branches up to `android15-6.6`; 6.18 does not contain it.

## Power and accounting {#sec-ak-power}

**[Wakelocks]{.idx key="wakelock!in the kernel"}.** No other mechanism caused more discussion. A phone is asleep by
default: the CPU, the timers, the memory controller are stopped, and only some interrupts wake it. The problem is a
race. An SMS arrives; the driver handles the interrupt, the daemon has not read the message yet, and the
kernel, told to suspend one millisecond earlier, goes to sleep. The answer of Android in 2008: anyone, driver or program,
takes a named lock while work is pending, and the system suspends when no lock is held
(*opportunistic suspend*). Kernel developers objected that programs should not hold the power button of
the system, that a leaked lock empties the battery, and proposed better idle states instead [@ak-lwn-wakelocks].
Several versions were refused between 2009 and 2011, under the name *suspend blockers*.

What was accepted solves the race with a counter. A driver reports each event with a *wakeup source*
(`pm_stay_awake()`, `pm_relax()`); `/sys/power/wakeup_count` returns the number of events, after waiting for
the current ones to finish. A program reads the number, decides, writes the number back: if an event arrived
in the meantime the write fails, and otherwise the kernel aborts the suspend at the next event. Linux 3.5 added
`/sys/power/wake_lock` for the programs of Android [@ak-lwn-autosleep]. The decision itself is in user
space, in the service [`SystemSuspend`]{.idx key="SystemSuspend"}:

```{.seq caption="One turn of the loop of SystemSuspend" #fig-ak-suspend}
participants: PowerManager, SystemSuspend, Kernel, Driver
SystemSuspend -> Kernel: read /sys/power/wakeup_count
Kernel --> SystemSuspend: 1041, when no source is active
PowerManager -> SystemSuspend: acquireWakeLock() / release()
SystemSuspend: wait until its own counter is 0
SystemSuspend -> Kernel: write 1041 to wakeup_count
Kernel --> SystemSuspend: accepted: no event since the read
SystemSuspend -> Kernel: write "mem" to /sys/power/state
Driver -> Kernel: interrupt: pm_stay_awake()
Kernel --> SystemSuspend: the write returns: abort or resume
```

A *wake lock* of an application is a Binder object in the power manager
([chapter 35](#ch-power)), which holds one lock in `SystemSuspend` for all of them. `SystemSuspend` counts
its locks itself; it writes to `/sys/power/wake_lock` only a short lock named after itself, to abort a suspend that has
started. All locks are visible in one table, and the sources of the kernel in `/sys/class/wakeup/`:

```
$ adb shell su root dumpsys suspend_control_internal
 | NAME                          | PID | TYPE   | STATUS   | ACTIVE COUNT | TOTAL TIME | ...
 | PowerManagerService.WakeLocks | 885 | Native | Active   |          756 |   406174ms | ...
 | ApmOutput                     | 704 | Native | Inactive |          353 |     2554ms | ...
$ adb shell su root sh -c 'ls /sys/class/wakeup | wc -l'
77
```

`CONFIG_PM_AUTOSLEEP`, the version of this loop inside the kernel, is off. The Android tree adds one
file, `kernel/power/wakeup_reason.c`, which stores which interrupt ended the last suspend, or which source
aborted it. `/sys/kernel/wakeup_reasons/last_resume_reason` gives this to the battery statistics. Our virtual device never
suspends, so the file is empty.

**[CPU time and I/O per application]{.idx key="uid\_sys\_stats"}.** Linux accounts for processes; Android bills applications, which are UIDs. A dead process
must still count. `drivers/misc/uid_sys_stats.c` adds the times of all tasks of a UID, dead or alive:
`/proc/uid_cputime/show_uid_stat` (user and system time in microseconds) and `/proc/uid_io/stats` (bytes
in the foreground and in the background). `cpufreq_times.c` adds `/proc/PID/time_in_state`. The time of a
UID for each *frequency*, needed to compute energy, is measured by a BPF program at each context switch
(`timeInState`, maps in `/sys/fs/bpf/cputimeinstate/`), in place of the file `/proc/uid_time_in_state` of older kernels.

## Scheduling {#sec-ak-sched}

The requirement of Android is not throughput. One thread draws a frame in 8 ms while forty others do
useful, but invisible work, on cores of different sizes, with a limited energy.

| Need | 2014 | Today | In |
|---|---|---|---|
| React to a touch | governor `interactive` | [`schedutil`]{.idx key="schedutil"}: frequency from the load that the scheduler measures | Linux 4.7 |
| Choose the core | HMP patches of vendors | [energy model]{.idx key="energy model"}: the core that costs least | Linux 5.0 |
| "This thread matters" | boost of all CPUs | [`uclamp`]{.idx key="uclamp"}: minimum and maximum for a task or a group | Linux 5.3 |
| Groups | cgroup v1: `bg_non_interactive` | `cpuset`, `cpu` (v1), `memory`, `pids`, freezer (v2) | Linux |
| Stop cached applications | nothing | [cgroup freezer]{.idx key="freezer"} | Linux 5.2 |
| Priority inversion | nothing | proxy execution | partly Linux 6.17 |
| Policy of the vendor | patches | hooks; `sched_ext` | Linux 6.12 |

: What the scheduler received for Android {#tbl-ak-sched}

The framework sets the groups (`task_profiles.json`, [chapter 30](#ch-system-server)), and the power HAL sets
the clamps. With the hint sessions of the performance API (ADPF) a game declares the duration of a frame,
and the HAL adjusts `uclamp.min` of its threads ([chapter 35](#ch-power)). `latency_nice`, a patch discussed for
years on the mailing lists, never entered Linux and is not in the Android tree either.

The virtual device shows all of it except the energy model, which has no meaning in a virtual machine:

```
$ adb shell su root cat /proc/3446/cgroup          # com.android.documentsui, in the cache
3:cpuset:/background
2:cpu:/background
1:blkio:/background
0::/apps/uid_10028/pid_3446
$ adb shell su root cat /sys/fs/cgroup/apps/uid_10028/pid_3446/cgroup.events
populated 1
frozen 1
```

Each application process has its own directory in the v2 tree. Writing 1 to `cgroup.freeze` stops
all its threads in a safe place. The work is in the other mechanisms that must know about it: Binder refuses the
synchronous calls to a frozen process, and `lmkd` can still kill it. The hook
`android_vh_freeze_whether_wake` is all that the Android tree adds to the freezer.

Proxy execution is a case of a patch *on its way*. Its first part, limited to one run queue, is in Linux 6.17. The Android tree
contains the complete series, with the migration of the waiting task to the CPU of the owner of the lock
([chapter 56](#ch-kernel)). When you read a scheduler trace of Android 17, a thread can be charged for
the work of another one.

## Files and storage {#sec-ak-storage}

Storage is where Android has contributed most to Linux, and where the tree still differs ([figure](#fig-ak-storage)).

```{.stack caption="Layers of storage; the mechanisms in red, and dm-user, exist only in the Android tree" #fig-ak-storage}
Applications [green]: system libraries, APK files | private data in /data | /storage/emulated/0
File system [blue]: EROFS | F2FS: atomic write, fs-verity, fscrypt | FUSE: passthrough
Android [red]: incfs over F2FS | dm-default-key | FUSE with BPF
Device mapper [blue]: dm-linear, dm-verity, dm-snapshot | dm-user (Android) or ublk, during an update
Block layer [blue]: blk-crypto: inline encryption, wrapped keys
Hardware [gray]: UFS or eMMC controller with a crypto engine
```

**[FUSE]{.idx key="FUSE!passthrough"}.** `/storage/emulated` is served by a program, MediaProvider, which decides what each application may
see. In the first design each block crossed this program. *Passthrough* (Linux 6.9; earlier in the
Android tree) lets the kernel read directly the file that the program has opened. *fuse-bpf* goes further: a BPF program decides,
for each directory, if the request needs the program at all; `Android/data/<package>` does not. It is most of the
4,500 lines that Android adds in `fs/fuse/`, and is not in Linux. The property
`ro.fuse.bpf.is_running` is `true` on our device. Before that, `sdcardfs` did the same in the kernel, with a stacked file system that
was never part of Linux. It is deprecated since Android 11 on kernels from 5.4 [@ak-sdcardfs].

**[F2FS]{.idx key="F2FS!features for Android"}.** The file system comes from Samsung, and most of what was added for Android is in Linux:
*atomic writes*, with which SQLite replaces its journal; pinned files, whose blocks never move, for the snapshots
of an update; compression of files that do not change; zoned storage. The feature list is in `/sys/fs/f2fs/features/`.

**[Encryption]{.idx key="encryption!in the kernel"}.** A phone encrypts without the CPU, because the UFS
controller has an AES engine in the data path. `blk-crypto` (Linux 5.8) attaches a key to an I/O request, `fscrypt` uses it since
5.9, and since 6.15 the key can be *hardware-wrapped*: Linux handles a blob that only the hardware
can open. `fscrypt` leaves the metadata of the file system in clear. `dm-default-key`, only in the Android tree,
encrypts every block that has no other key. `dm-crypt` cannot do this job: it would encrypt a second time the
blocks of the files.

```
$ adb shell su root dmctl table userdata
0-16777216: default-key, aes-xts-plain64 - 0 253:11 0 3 allow_discards sector_size:4096 ...
```

**Integrity.** `dm-verity` came with Chrome OS (Linux 3.4) and protects partitions; `fs-verity` (Linux 5.4) protects one
file at a time, for example an installed APK. **EROFS** (Linux 5.4 out of staging) came from Huawei
([chapter 59](#ch-flash)).

**Updates.** `dm-user` sends the requests of a block device to a program. It was the way to read a compressed snapshot
during an update, before Linux had `ublk` (Linux 6.0), which does the same with `io_uring`; `snapuserd` supports both
([chapter 53](#ch-updates)). [`dm-bow`]{.idx key="dm-bow"} (*backup on write*) protects an ext4 `/data` during the first start after an
update: it saves the old blocks in free space, and restores them if the update is abandoned. F2FS does this alone with its
checkpoints. **`incfs`** (8,500 lines) shows an APK while it is still arriving: a read of a missing block waits for the
program that downloads it. `adb install --incremental` uses it.

## Network {#sec-ak-network}

**Paranoid network.** In 2008 the permission INTERNET was a group: a patch refused `socket()` to
processes outside the group `inet` (3003). The option `CONFIG_ANDROID_PARANOID_NETWORK` is no longer in the tree. A BPF program
attached to the creation of sockets reads the permission of the UID in a map.

**Counters.** `xt_qtaguid` counted bytes per UID and per tag inside netfilter: a large module that
nobody else wanted. Since Android 9 a BPF program counts [@net-ebpf-doc]. The match `owner` of iptables also
became a BPF program; the rules of the firewall now only call them:

```
$ adb shell su root iptables -L -n | grep bpf
RETURN ... match bpf pinned /sys/fs/bpf/netd_shared/prog_netd_skfilter_allowlist_xtbpf
REJECT ... match bpf pinned /sys/fs/bpf/netd_shared/prog_netd_skfilter_denylist_xtbpf ...
```

Two netfilter pieces remain in the tree. [`xt_quota2`]{.idx key="xt\_quota2"} is a quota that can be raised without losing the count, with an
alert; `netd` uses it for the limits of mobile data (`/proc/net/xt_quota/globalAlert`). `xt_IDLETIMER` exists in
Linux; Android adds messages that name the UID which woke the radio.

**Routing by application.** `ip rule ... uidrange` (Linux 4.10) and marks on sockets select the routing table of each network:
an application of the work profile goes through the VPN. **clat** (IPv4 applications on IPv6 networks) and the *offload* of tethering were programs
or hardware; both are BPF programs attached to the interfaces today ([chapter 44](#ch-connectivity)).

**[BPF]{.idx key="BPF!loader"}** itself is not modified. What is particular to Android is who may use it. Two loaders
start before the others: `netbpfload` in the tethering APEX, `bpfloader` in the system. They load the programs compiled with
the platform and pin them in `/sys/fs/bpf/`. SELinux forbids nearly every other process to load a program, and
decides who reads each map.

## Security {#sec-ak-security}

Few lines, many options: the policy of Android is to enable what Linux already has. [This table](#tbl-ak-security) lists the protections of the
GKI and what they stop.

| Protection | Option | Effect |
|---|---|---|
| [seccomp]{.idx key="seccomp"} | `SECCOMP_FILTER` | filter installed by the zygote; `Seccomp: 2` in `/proc/PID/status` |
| [Control-flow integrity]{.idx key="CFI"} | `CFI` (kCFI, Linux 6.1) | an indirect call to a function of another type stops the kernel |
| [Shadow call stack]{.idx key="shadow call stack"} | `SHADOW_CALL_STACK` (Linux 5.8) | arm64: return addresses in a separate stack |
| Bounds of arrays | `UBSAN_BOUNDS`, `UBSAN_TRAP` | overflow stops the kernel |
| Memory at zero | `INIT_ON_ALLOC_DEFAULT_ON`, `INIT_STACK_ALL_ZERO` | no use of old data |
| Heap | `SLAB_FREELIST_HARDENED`, `HARDENED_USERCOPY` | corrupted lists and wrong copies are found |
| No helper programs | `STATIC_USERMODEHELPER`, empty path | the kernel never starts a program |
| Protected modules | `MODULE_SIG_PROTECT` (Android) | a vendor module cannot replace a GKI module |
| `hidepid=invisible` | mount option of `/proc` | an application sees only its processes |

: Protections of the kernel in Android 17 {#tbl-ak-security}

**SELinux.** The most used addition of Android is in Linux since 4.3: *extended permissions*. The rule
`allowxperm` gives an ioctl *number*, where `allow` gave all the ioctls of a file ([chapter 49](#ch-selinux)). The
same syntax now covers the messages of netlink (`netlink_xperm`). The class `memfd_file` separates a
memfd from the other files, which is needed to forbid the execution of its content; in 6.18 it is
an Android backport, and the list of `/sys/fs/selinux/policy_capabilities` contains `memfd_class`.

**perf.** `perf_event_open()` had several exploitable bugs, and an old patch added the level 3 to
`perf_event_paranoid`: forbidden for all. Today SELinux controls the call, and the file
`init-perfetto.rc` sets the level to -1 on a device with this control. The property
`security.perf_harden` remains for simpleperf.

**[Hypervisors]{.idx key="pKVM!in the kernel"}.** The 28,000 lines in `arch/arm64` give KVM a part at EL2 that the host kernel cannot read
([chapter 52](#ch-avf)). Its modules are special: `pkvm_load_el2_module()` loads code of a vendor in the
hypervisor before Linux gives up its privileges. MediaTek (`drivers/virt/geniezone`) and Qualcomm (`gunyah`) have
their own hypervisors. The drivers of
[Trusty]{.idx key="Trusty!driver"}, the TEE of Google, are not in the tree: they are modules with their own symbol list.

## Finding out why it died {#sec-ak-debug}

**The logger.** The driver with its files `/dev/log/main`, `system`, `radio` and `events` was removed from Linux in 4.0. The daemon `logd` was faster, could apply rights and
quotas, and is not in the kernel. What the logger did better was to survive the death of user space; `/dev/pmsg0`
does this today. `liblog`, in each process, writes a copy of the messages there (on a `user` build, only the
events and the security log).

**[pstore]{.idx key="pstore"}.** `ram_console` kept the kernel messages in a memory area that a reset does not
clear, and showed them in `/proc/last_kmsg`. The generalized version is `ramoops` (Linux 3.5), with one zone per type of message.
The device tree or the command line gives the address; the boot loader must not touch it. On our device:

```
$ adb shell
# cd /sys/module/ramoops/parameters
# grep . mem_size record_size console_size pmsg_size
mem_size:2097152
record_size:4096
console_size:4096
pmsg_size:4096
```

After a crash the files appear in `/sys/fs/pstore/`, and `bootstat` and `dumpstate` read them. These sizes are the defaults of a
virtual machine; give 256 KB or more to the console on a real board.
[Chapter 61](#ch-debugging) provokes a panic and reads the result.

**More, on arm64.** `debug_kinfo` (`CONFIG_ANDROID_DEBUG_KINFO`) writes at a fixed address the location of the symbol
table, the page tables and the version string: a boot loader or a debugging tool can decode the memory of a
dead kernel without its `vmlinux`. *Minidump*, of Qualcomm, saves only registered areas; its driver is in the
tree of the vendor, and the common tree exports the functions that it needs in the namespace `MINIDUMP`.
Persistent ring buffers of ftrace, reserved on the command line, keep the last events of
the scheduler ([chapter 62](#ch-tracing)). `CONFIG_DPM_WATCHDOG` resets a device whose driver blocks during the suspend, with the
stack of the driver in the log; Android made its delay configurable.

## Devices {#sec-ak-devices}

**[USB gadget]{.idx key="USB!gadget"}.** The driver `android.c` contained adb, MTP and mass storage, and a sysfs file to choose. In Linux
these are functions that `configfs` assembles. adb and MTP are now user programs, `adbd` and MediaProvider, over
`f_fs`. The Android tree keeps two pieces: `f_accessory`, the protocol of car docks and other
accessories (an accessory is the USB host and starts an application), and `android_configfs_uevent.c`,
which tells the framework that a cable is connected. The audio source function (`f_audio_source`, sound of the phone over USB
to a dock) is gone; `f_uac2` of Linux gives the standard class.

**[Alarms]{.idx key="alarm!in the kernel"}.** `/dev/alarm` could program the RTC to wake the device. `alarmtimer` (Linux 3.0) and the clocks
`CLOCK_REALTIME_ALARM` and `CLOCK_BOOTTIME_ALARM` of `timerfd` replaced it; the driver left staging in 4.0. The
alarm manager holds these descriptors ([chapter 35](#ch-power)).

**Small classes.** `switch` (is the headset plugged?) became `extcon` in Linux 3.4, or an input event. `timed_output`
(vibrate 50 ms) was removed in 4.7: the haptic chips use the force feedback of the input
system or an LED with a pattern, behind the vibrator HAL. The LEDs use the standard class. *Early suspend*, which switched off
drivers with the screen, was never accepted, and disappeared when runtime power management existed.
For the radio, `rfkill` is standard; the Bluetooth stack of Android does not use the one of Linux on
most devices, since it talks to the chip through the HAL.

**Virtual devices.** A Cuttlefish device needs no special driver. The graphics (`virtio_gpu`), disks, network, input, sound and
`vsock` are virtio drivers of Linux, as modules in the vendor part, with `vkms`, `mac80211_hwsim` and `v4l2loopback` where hardware is
simulated.

```
$ adb shell lsmod | awk '{print $1}' | grep -c -E 'virtio|hwsim|vkms|vsock'
17
```

## Summary: then and now {#sec-ak-table}

For each mechanism, this table gives the option to look for in `/proc/config.gz`, its client in Android,
and a place where it can be observed. All the paths exist on the virtual device; most need root.

| Mechanism | Option (`CONFIG_`) | Client | Where to look |
|---|---|---|---|
| Binder | `ANDROID_BINDER_IPC`, `_RUST`, `ANDROID_BINDERFS` | `libbinder` | `/dev/binderfs/binder_logs/` |
| ashmem | `ASHMEM` | `libcutils`, old applications | `/dev/ashmem*` |
| DMA-BUF heaps | `DMABUF_HEAPS`, `_SYSTEM` | allocator HAL, codecs | `/dev/dma_heap/`, `dmabuf_dump` |
| PSI | `PSI` | `lmkd` | `/proc/pressure/` |
| zram | `ZRAM`, `ZRAM_ANDROID_IOCTL` | `init`, `mmd` | `/sys/block/zram0/mm_stat` |
| Multi-generational LRU | `LRU_GEN` | kernel | `/sys/kernel/mm/lru_gen/` |
| GCMA | `GCMA`, `CLEANCACHE` | drivers of the vendor | `/sys/kernel/mm/gcma/` |
| Transition to 16 KB | none | dynamic linker | `/sys/kernel/mm/pgsize_migration/` |
| Wake locks | `PM_WAKELOCKS` | `SystemSuspend` | `/sys/class/wakeup/` |
| Reasons of wakeups | none | battery statistics | `/sys/kernel/wakeup_reasons/` |
| CPU time and I/O by UID | `UID_SYS_STATS`, `CPU_FREQ_TIMES` | battery statistics, `storaged` | `/proc/uid_cputime/`, `/proc/uid_io/` |
| Clamping | `UCLAMP_TASK_GROUP` | power HAL | `/dev/cpuctl/top-app/cpu.uclamp.min` |
| Freezer | `CGROUPS` | activity manager | `/sys/fs/cgroup/apps/` |
| Proxy execution | `SCHED_PROXY_EXEC` | kernel | `/sys/kernel/sched_proxy_exec/` |
| FUSE | `FUSE_PASSTHROUGH`, `FUSE_BPF` | MediaProvider | `/sys/fs/fuse/features/` |
| `incfs` | `INCREMENTAL_FS` | package manager | `/sys/fs/incremental-fs/features/` |
| F2FS | `F2FS_FS`, `F2FS_FS_COMPRESSION` | `vold`, SQLite | `/sys/fs/f2fs/features/` |
| Metadata encryption | `DM_DEFAULT_KEY` | `vold` | `dmctl table userdata` |
| Quota with an alert | `NETFILTER_XT_MATCH_QUOTA2` | `netd` | `/proc/net/xt_quota/` |
| Class of memfd | policy, no option | SELinux | `/sys/fs/selinux/policy_capabilities/` |
| Logs after a crash | `PSTORE_RAM`, `_CONSOLE`, `_PMSG` | `liblog`, `bootstat` | `/sys/fs/pstore/`, `/dev/pmsg0` |
| USB accessory | `ANDROID_USB_CONFIGFS_F_ACC` | USB service | `/config/usb_gadget/` |

: How to recognize and observe each mechanism {#tbl-ak-observe}

The slides of 2014 list the [Androidisms]{.idx key="Androidisms"}. [This table](#tbl-ak-history) gives what became of each
of them, and the additions since. The dates of the first column are those of files in the tags of Linux: the
presence of `drivers/staging/android/ashmem.c` in 5.17 and its absence in 5.18 is a fact that one request to
git.kernel.org verifies.

```{.gantt caption="Presence in the tree of kernel.org, in years after January 2008" end="19" step="2" #fig-ak-history}
Binder: 1.2-2.1 4.2-18.9
Low memory killer: 1.2-2.1 4.2-9.5
Logger: 1.2-2.1 4.2-7.3
ashmem: 4.2-14.4
ION: 6.2-13.1
wake_lock file: 4.5-18.9
ramoops: 4.5-18.9
sync, sync_file: 5.5-18.9
DMA-BUF heaps: 12.2-18.9
FUSE passthrough: 16.4-18.9
```

| Mechanism | First seen | Replaced by, or in Linux since | State in `android17-6.18` |
|---|---|---|---|
| Binder | 2008; staging 2.6.29 | Linux 3.19; `binderfs` 5.0; Rust 6.18 | in Linux; priority inheritance out of tree |
| ashmem | 2008; staging 3.3 | `memfd` 3.17; removed 5.18 | out of tree, Rust, for old applications |
| pmem, then ION | 2008; staging 3.14 | DMA-BUF heaps 5.6; removed 5.11 | heaps in Linux; uncached heap, `dmabuf_rss` out of tree |
| Low memory killer | 2008; staging 2.6.29 | PSI 4.20, pidfd 5.3; removed 4.12 | `lmkd` |
| Wakelocks | 2008 | wakeup sources; `wake_lock` 3.5 | in Linux; `wakeup_reason` out of tree |
| Early suspend | 2008 | runtime power management | gone |
| Logger | 2008; staging 2.6.29 | `logd`; removed 4.0 | gone |
| `ram_console` | 2008; staging 2.6.29 | `ramoops` 3.5 | in Linux |
| `/dev/alarm` | 2008; staging 3.4 | `alarmtimer` 3.0, `timerfd`; removed 4.0 | in Linux |
| `timed_output` | 2008; staging 3.3 | LED, force feedback; removed 4.7 | gone |
| `switch` | 2008 | `extcon` 3.4 | in Linux |
| Paranoid network | 2008 | BPF | gone |
| `xt_qtaguid` | about 2011 | BPF, Android 9 | gone; `xt_quota2` remains |
| Sync framework | 2012; staging 3.10 | `dma-fence`, `sync_file` 4.7 | in Linux |
| Android USB gadget | 2008 | `configfs`, FunctionFS | `f_accessory`, uevents out of tree |
| Governor `interactive` | before 2012 | `schedutil` 4.7 | in Linux |
| `uid_sys_stats`, `cpufreq_times` | 2014, 2018 | partly BPF | out of tree |
| `sdcardfs` | before 2017 | FUSE passthrough 6.9, `fuse-bpf` | gone; `fuse-bpf` out of tree |
| `dm-default-key`, `dm-bow` | 2017, 2018 | nothing | out of tree |
| `incfs` | 2018 | nothing | out of tree |
| Vendor hooks, KABI | 2020 | nothing; `sched_ext` 6.12 for a part | out of tree, by design |
| `dm-user` | 2020 | `ublk` 6.0 | out of tree, being replaced |
| pKVM | 2020 | merged part by part | the largest difference |
| Proxy execution | `android16-6.12` | first part in 6.17 | complete series |

: Every mechanism, its replacement and its state {#tbl-ak-history}

Three patterns appear. A mechanism with a general value enters Linux after a redesign: wakelocks, ION,
sync, PSI. A mechanism that existed because the kernel was faster than user space moves out: logger, low
memory killer, network permissions, today with BPF. And what serves a product organization, not a function,
stays out: hooks, padding, lists of symbols. If you write a driver for Android, the lesson is
to choose the first group from the start.

::: {.history title="From the 2014 course"}
The slides explain that the drivers entered *staging* in 2.6.29. They were removed
in 2.6.33 because nobody maintained them [@ak-kn-2633], and came back in 3.3. The advice of the course was to use the
kernel of Google and to add the drivers of the board to it. It is still right for a product, with the opposite
method: the kernel stays untouched, and the board is a set of modules.
:::

## Without the patches: Android on a kernel of kernel.org {#sec-ak-upstream}

Can Android 17 run on an unmodified Linux 6.18? The question has two levels.

**What the compatibility check requires.** The file `android-base.config` for 6.18 is empty
([chapter 56](#ch-kernel)): the check compares nothing, because the certified kernel is the GKI itself. For
6.12, the last version with a list, `examples/45-kernel-config` checks 273 options. The options of the GKI that kernel.org
does not have can be computed from the Kconfig files of both trees; there are about 45, and half of them are for hypervisors.

**What the system uses.** [This table](#tbl-ak-upstream) lists, for the others, the program
that notices the absence and what happens according to its source code.

| Absent in Linux 6.18 | User | Without it |
|---|---|---|
| `dm-default-key` | `vold`, when the `fstab` has `keydirectory=` | `/data` cannot be mounted: remove the metadata encryption |
| `CONFIG_ASHMEM` | applications that target API 36 or less | `ashmem_create_region()` fails for them; new ones use memfd |
| `fuse-bpf` | MediaProvider | normal FUSE, slower for `Android/data` |
| `incfs` | package manager | feature not declared, normal installation |
| `dm-user`, `dm-bow` | updates | `ublk`; F2FS checkpoints |
| `xt_quota2`, IDLETIMER messages | `netd` | rules of data limits and radio activity are refused |
| `uid_sys_stats`, `dmabuf_rss` | battery and memory statistics | counters missing |
| Binder real-time inheritance | audio, sensors | calls work, latency under load is worse |
| `f_accessory` | USB service | no accessory mode |
| pKVM additions | virtualization service | no protected virtual machine |

: What an unmodified Linux 6.18 lacks for Android 17 {#tbl-ak-upstream}

None of these stops the boot, except the first, which is a choice of the product. The
kernel of a development board supported by Linux is therefore a good start for a bring-up
([chapter 60](#ch-porting)): Binder, binderfs, PSI, memfd, the heaps, dm-verity, FUSE and BPF are there. Two
limits. The table comes from reading the sources, it was not tested with a complete start on such a kernel for this book.
And it is not a product: the VTS requires a boot image signed by Google.

::: exercises
1. Run `ack_diff.py -n fs/f2fs drivers/md`. For the file with most added lines, find in the `Kconfig` which option enables it, and
   on the device whether it is used.
2. Take a wake lock from the shell with `/sys/power/wake_lock`, find it in `/sys/class/wakeup/`, then in
   the table of `dumpsys suspend_control_internal`. Why is it not there with the type `Native`?
3. Start `shared dmabuf` in a loop that keeps its buffers, and observe them with `dmabuf_dump`,
   `/proc/PID/dmabuf_rss` and `dumpsys meminfo`. Which tool attributes them to the process?
4. Add to `meminfo_hook.c` a second hook of `include/trace/hooks/mm.h` that counts the calls of the slow path of the allocator, and
   show the counter in `/proc/meminfo`.
5. Send an application to the background and wait until it is frozen. Send it a synchronous
   Binder call with `cmd` or `dumpsys`. Explain the result.
6. A vendor gives you a 5.10 kernel with an `interactive` governor, ION and `sdcardfs`. List what has to be done to run Android 17
   vendor code with 6.18, and separate what is a configuration from what is a new development.
7. Choose one line of [the last table](#tbl-ak-upstream) and verify it in the source of its user: which function returns the error, and who handles
   it?
:::

## Going further {#sec-ak-further}

The articles of LWN on wakelocks [@ak-lwn-wakelocks; @ak-lwn-community] are the best record of the discussions
between Android and the kernel community. `kernel/common/README.md` gives the rules for contributions. The slides and videos of the
Android microconference of the Linux Plumbers Conference, each year, present what is going to be sent upstream.
