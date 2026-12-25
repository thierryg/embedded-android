# Memory: From an Allocation to a Kill {#ch-memory}

A small device runs more applications than its memory can hold. This is normal for Android: it
keeps everything it can, and takes back what it needs. This chapter answers the questions of the
engineer who has to choose the size of the RAM, or to explain why an application disappears: how
to read the numbers, what the system does as memory goes down, which program decides to kill, and
which settings exist for small devices. Chapter 24 explained how the importance of a process is
computed; this one uses the result.

## The path of a page {#sec-mem-path}

[Figure](#fig-mem-life) is the plan of the chapter.

![What happens to memory, from the allocation to the kill](figures/ch25-life.pdf){#fig-mem-life width=80%}

A page of RAM is in one of two states that matter here. A *file page*[]{.idx key="Memory!file
page"} is a copy of a part of a file: code, a DEX file, a font. If nobody changed it, the kernel
can drop it and read it again later. An *anonymous page*[]{.idx key="Memory!anonymous page"}
belongs to a program: heap, stack. Nothing on the disk can replace it, so the only way to
take it back is to put it in a swap, or to end the program. This is why "free memory" is a bad
measure: a healthy device has little of it. `MemAvailable` in `/proc/meminfo` is a better one: it
adds an estimate of the file pages that can be dropped.

`examples/25-memhog` shows how an allocation becomes memory. The program maps 32 MB, writes in it,
calls `fork()`, and gives it back:

```{.c include="25-memhog/memhog.c" snippet="lesson"}
```

```
                               VmSize      RSS      PSS      USS     swap
start                        10756492     3728      630      592        0
mmap 32 MB                   10789260     3728      630      592        0
write in each page           10789260    36496    33398    33360        0
child after fork             10789260    34004    16724       84        0
child writes one half        10789260    34004    24918    16472        0
MADV_PAGEOUT                 10789260     3728      630      592    32768
write one half again         10789260    20112    17014    16976    16384
MADV_DONTNEED                10789260     3728      630      592        0
```

- **VmSize** counts addresses. A program of twenty kilobytes has 10 GB of them: the allocator
  and the runtime reserve ranges in advance. The number says nothing.
- **RSS**[]{.idx key="RSS"} (*resident set size*) counts the pages present in RAM, shared or not.
- **PSS**[]{.idx key="PSS"} (*proportional set size*) divides each shared page by the number of
  processes that map it. The sum of the PSS of all processes is the memory they really use. After
  the `fork()`, the two processes share 32 MB, and each has 16 MB in its PSS.
- **USS**[]{.idx key="USS"} (*unique set size*) counts the private pages: what the system gets back
  if this process alone is killed.
- The swap is compressed memory; see [below](#sec-mem-swap).

The first version of this program had a mistake that is worth knowing. The compiler saw that
nobody read the memory after `malloc()`, and removed the writes: the program "used" 96 MB and its
RSS did not change. Check that a test of memory uses memory.

## Who uses the memory? {#sec-mem-who}

### The whole device {#sec-mem-device}

`examples/25-procmem` reads `/proc/PID/smaps_rollup`[]{.idx key="File!/proc/PID/smaps\_rollup"} of
all processes and adds the numbers for each class of importance. On our device (3869 MB for the
kernel, home screen displayed, a few applications opened):

```
   PID   ADJ     RSS     PSS     USS    SWAP  NAME
   885  -900   481.2   259.5   219.7     0.0  system_server
  2782  -800   360.4   171.9   153.2     0.0  com.android.systemui
  3567  -700   113.6   109.8   109.7     0.0  crosvm_isolated_storage_service_vm
  3062   100   257.8    83.1    64.3     0.0  com.android.launcher3
 18649   900   217.9    53.0    41.1     3.6  com.android.settings

CLASS                    COUNT      RSS      PSS      USS     SWAP
native                     104   1454.8    439.4    374.5      0.0
system                       1    481.2    259.5    219.7      0.0
persistent                  10   1485.8    443.8    394.8      0.0
foreground                   2    228.0     13.1      8.0      2.8
visible, perceptible         4    624.9    116.1     87.3      0.0
service, home, previous      1    145.4     17.8     12.0      0.0
cached                      35   4053.5    296.2    190.3     98.6
total                      157   8473.8   1585.9   1286.6    101.4

MemTotal 3869.3, MemAvailable 1884.7, swap used 102.1
```

```{.plot caption="Proportional memory (PSS) of each class of process, in megabytes" x="0 8 1 Class: 1 native, 2 system server, 3 persistent, 4 foreground, 5 visible, 6 service and home, 7 cached" y="0 500 100 MB" #fig-mem-classes}
bar PSS: 1,439 2,260 3,444 4,13 5,116 6,18 7,296
```

The sum of the RSS is more than twice the RAM of the device; it means nothing. The PSS says more:
native daemons, system server and persistent processes take 1143 MB before the first
application of the user. This part is the cost of the platform, and an embedded product can only
reduce it by removing things ([chapter 38](#ch-customizing)). The 35 cached processes together
cost less than 300 MB, thanks to the shared pages of the zygote ([chapter 29](#ch-zygote)).

The reading itself is not free: the kernel walks all the page tables of a process for each PSS. For
this reason the activity manager prefers the RSS, which is a simple counter, and calculates a PSS
rarely (`lastRssTime` in `dumpsys activity processes`).

### One application {#sec-mem-app}

`dumpsys meminfo PACKAGE`[]{.idx key="Command!dumpsys meminfo"} asks the process for its own numbers
and sorts them:

```
 App Summary
                       Pss(KB)                        Rss(KB)
           Java Heap:     6032                          34748
         Native Heap:    50136                          54424
                Code:     1764                         159468
               Stack:     1308                           1316
            Graphics:        0                              0
       Private Other:     5464
              System:    18371
             Unknown:                                   13016
           TOTAL PSS:    83075            TOTAL RSS:   262972      TOTAL SWAP (KB):        0
 Objects
               Views:      435         ViewRootImpl:        2
         AppContexts:       15           Activities:        1
```

Read it in this order:

1. `Activities` and `Views`: if you leave the screen and come back several times, and the number of
   activities grows, the application has a leak. No heap dump is needed to see it.
2. `Java Heap` against `Native Heap`: which tool comes next, a Java heap dump (`am dumpheap`) or
   the profiler of native allocations ([chapter 62](#ch-tracing)).
3. `Graphics`: buffers shared with the GPU. It is 0 here because the virtual device has no memory
   tracker of the vendor (`memtrack` HAL).
4. `Code`: large in RSS, small in PSS, because it is shared.

`dumpsys meminfo` without argument ends with a summary of the device, with the lines `Free RAM`,
`Used RAM`, `Lost RAM` (what nobody claims: 276 MB here, often driver memory), and the `Tuning`
of the levels.

`showmap PID`[]{.idx key="Command!showmap"} lists each mapping of a process. It answers the question
"which library is so big". For the launcher, the largest lines are the two areas of the native
allocator (`[anon:scudo:primary]`, `[anon:scudo:secondary]`), its own APK, and the Java heap
(`[anon:dalvik-main space]`). `procrank` and `librank` sort all processes and all libraries;
they are only in builds that are not `user`.

### Memory outside of the processes {#sec-mem-kernel}

A picture on the screen is in a *DMA-BUF*[]{.idx key="DMA-BUF"}: a buffer allocated by the kernel,
given as a file descriptor from the application to SurfaceFlinger, to the display, to the camera or
the video decoder. Processes allocate it from a *heap*, a device node of `/dev/dma_heap`[]{.idx
key="File!/dev/dma\_heap"}. Ours has two, `system` and `system-uncached`; a phone has more, for
example for protected video. These heaps replaced the old *ion* driver of Android.

```
# dmabuf_dump -b | tail
      Exporter Name              | Total Count |     Total Size(bytes)   |
                      virtio_gpu |           40| 80674816
                          system |           40| 491520
Total DMA-BUF count: 80, Total DMA-BUF size(bytes): 81166336
```

Three buffers of 4,325,376 bytes are the frame buffers of the screen: 768 × 1408 pixels (the
720 × 1348 of the screen, rounded up to multiples of 64) with 4 bytes each. A buffer that is
not in any process (`unmapped` in `dumpsys meminfo`) is not lost: a descriptor or a driver still
holds it. A leak of buffers does not appear in the PSS of anybody; `dmabuf_dump -a` finds the
owner.

In each application, `hwui` also keeps caches for the fonts, the paths and the textures, with a size
that depends on the size of the screen (`CacheManager.cpp` in `frameworks/base/libs/hwui`). It frees
them when the application receives `onTrimMemory()`.

## Compressed swap: zram and mmd {#sec-mem-swap}

Flash memory is slow and wears out, so Android swaps in the RAM itself. `zram`[]{.idx key="zram"} is
a block device whose blocks are compressed. A page of 4 KB becomes 1 to 2 KB: the gain is the
difference.

```
# cat /proc/swaps; cat /sys/block/zram0/comp_algorithm /sys/block/zram0/mm_stat
/dev/block/zram0      partition    2971620    87912    -2
lzo-rle lzo [lz4] zstd
134406144 39237665 42418176  0 53657600  48  2643  537  3554
```

The first three numbers of `mm_stat` are the original size, the compressed size and the memory
really used: 134 MB of data in 42 MB of RAM, a ratio of 3.2. Our device declares a swap of 75 % of
the RAM. This is a limit, not a reservation: an empty zram costs almost nothing.

For years, `swapon_all` in `init.*.rc` and `system_server` shared the work. From Android 17,
`mmd`[]{.idx key="mmd (memory management daemon)"}, a daemon written in Rust
(`system/memory/mmd`), can prepare the device after the boot and maintain it [@android-mmd].
It does two jobs once an hour, when the device is idle:

- *recompression*: old pages are compressed again with a slower and better algorithm;
- *writeback*: pages that nobody read for about a day leave the RAM for a file or a partition. The
  daily quantity is limited (1 GB by default) to protect the flash.

| Property | Default | Meaning |
|---------------------------------------|------------|------------------------------------|
| `mmd.zram.enabled` | false | `mmd` prepares the device |
| `mmd.zram.size` | 50% | size, in bytes or in percent of the RAM |
| `mmd.zram.comp_algorithm` | kernel | `lz4`, `zstd`... |
| `mmd.zram.recompression.enabled` | false | second compression |
| `mmd.zram.recompression.algorithm` | zstd | its algorithm |
| `mmd.zram.writeback.enabled` | false | write to the storage |
| `mmd.zram.writeback.device_size` | 1 GiB | size of the file |
| `mmd.zram.writeback.max_bytes_per_day` | 1 GiB | protection of the flash |

: Main properties of `mmd` {#tbl-mem-mmd}

On our device `mmd.zram.enabled` is not set: the one-time service `mmd_setup` ran and stopped, and the
`fstab` made the swap.

::: note
Which algorithm? `lz4` is fast, `zstd` compresses better. The good compromise is to compress first
with the fast one, and to do it again with `zstd` for the pages that stay. This is what the
recompression does.
:::

## Who kills: lmkd {#sec-mem-lmkd}

The kernel has an *OOM killer*, that acts when an allocation cannot succeed at all. For a device with
a screen, this is too late: before this point, everything is slow for many seconds. `lmkd`[]{.idx
key="lmkd"}, the *low memory killer daemon* (`system/memory/lmkd`), acts earlier. It is one of the
first daemons to start (`class core`), it is `critical`, and all its memory is locked in RAM, because
it must work when nothing else does.

```{.seq caption="From a stall to a kill" #fig-mem-lmkd}
participants: ActivityManager, lmkd, Kernel, Application
ActivityManager -> lmkd: LMK_PROCPRIO pid, uid, adj
lmkd -> Kernel: write oom_score_adj
lmkd -> Kernel: open /proc/pressure/memory, set a threshold
Kernel --> lmkd: tasks wait for memory
lmkd: read vmstat, meminfo, watermarks; decide
lmkd -> Application: SIGKILL (cgroup or pidfd)
lmkd -> Kernel: process_mrelease(): free now
lmkd --> ActivityManager: LMK_PROCKILL
ActivityManager: exit reason LOW_MEMORY, statistics
```

The signal comes from *PSI*[]{.idx key="PSI (pressure stall information)"}, *pressure stall
information*. The kernel measures the time during which tasks cannot work because they wait for
memory. This is the right question: a full memory is not a problem, waiting is. `lmkd` asks to be
woken up when the tasks wait for more than 70 ms in one second (`some`: at least one task), or 700 ms
(`full`: all of them).

```
# cat /proc/pressure/memory
some avg10=0.00 avg60=0.00 avg300=0.02 total=5176076
full avg10=0.00 avg60=0.00 avg300=0.00 total=3555165
```

(Our kernel starts with `cgroup_disable=pressure`. This removes only the measure for each cgroup; the
global files stay.)

When it wakes up, `__mp_event_psi()` compares the free memory with the *watermarks* of the
kernel (`min`, `low`, `high`), the free swap, and the *thrashing*[]{.idx key="Thrashing"}: the share
of the file pages that were dropped and read again at once. Then it finds a reason, and the
smallest `oom_score_adj` that it accepts to kill:

| Reason (`kill_reasons`) | Situation | Protected |
|--------------------------------|----------------------------------------|------------------|
| `NOT_RESPONDING` | everybody waits (`full`) | nobody (0) |
| `PRESSURE_AFTER_KILL` | below `min` just after a kill | nobody (0) |
| `LOW_SWAP_AND_THRASHING` | swap below 10 %, thrashing | up to 200 (1) |
| `LOW_MEM_AND_SWAP` | low memory, swap below 10 % | up to 200 (1) |
| `LOW_MEM_AND_THRASHING` | low memory, thrashing over 100 % | up to 200 (1) |
| `DIRECT_RECL_AND_THRASHING` | programs reclaim by themselves | up to 200 (1) |
| `LOW_FILECACHE_AFTER_THRASHING` | not enough file pages | up to 200 |
| `LOW_MEM` | low memory only | up to 700 |

: Why `lmkd` kills {#tbl-mem-lmkd}

"Low memory" means below the watermark `low`. (1) Except if thrashing is over 300 %, or, for the two
reasons with the swap, if the free memory is below `min`.

In the group of the processes above this value, it takes the highest `oom_score_adj` first, and the
largest one if `ro.lmk.kill_heaviest_task` is set or if the value is 200 or less. Then it waits for the
end of the process, up to 100 ms, before it looks again.

| Property `ro.lmk.*` | Default | Low RAM | Meaning |
|---------------------------------|---------|------|-----------------------------------------|
| `psi_partial_stall_ms` | 70 | 200 | threshold `some`, in a window of 1 s |
| `psi_complete_stall_ms` | 700 | 700 | threshold `full` |
| `thrashing_limit` | 100 | 30 | percent of the file pages read again |
| `thrashing_limit_critical` | 300 | 300 | over this, no protection |
| `swap_free_low_percentage` | 10 | 10 | the swap is "low" |
| `kill_timeout_ms` | 100 | 100 | pause after a kill |
| `use_minfree_levels` | false | false | old method, fixed levels of free memory |
| `lowmem_min_oom_score` | 701 | 701 | smallest value for the reason `LOW_MEM` |
| `debug` | false | false | explains each decision in the log |

: Main properties of `lmkd` {#tbl-mem-lmk-props}

::: {.history title="From the 2014 course"}
In Android 4.4 the *lowmemorykiller* was a driver of the Android kernel, with a table of six levels in
`/sys/module/lowmemorykiller/parameters/minfree`: below so many free pages, kill above this
`oom_adj`. The daemon came in Android 5.0; the driver left the kernel (4.12 for the main line), and
PSI replaced the levels in Android 10 [@android-lmkd]. The table still exists for the old method: the activity
manager sends it to `lmkd`, which publishes it in `sys.lmk.minfree_levels`, on our device
`18432:0,23040:100,27648:200,32256:250,55296:900,80640:950` (pages:value). If somebody tells you to
tune `minfree`, the advice is from this time.
:::

### Watching it work {#sec-mem-pressure}

We started seven applications on a second virtual device with 3 GB, pressed HOME, and started the program
of `examples/25-memhog` as root. It gives itself the value 900 and touches 8 MB at a time, without end:

```
# ./memhog eat 4400 900
# logcat -b all | grep -E "lowmemorykiller|killinfo|am_mem_factor|oom-kill"
```

At the beginning nothing dies: the free memory, the file pages and then the swap are enough. After the first
kill, `lmkd` killed 50 processes in 11 seconds. Here are some of its lines, shortened (time,
`oom_score_adj`, name, reason):

```
19:03:19.191 995 com.android.provision    low watermark is breached
19:03:19.206 995 com.android.photopicker  low watermark is breached
19:03:21.772 940 com.android.dialer       low watermark is breached
19:03:26.203 700 com.android.deskclock    low watermark is breached and swap is low
19:03:26.252 201 ...inputmethod.latin     low watermark is breached and swap is low
19:03:26.330 100 ...telephony.satellite   min watermark is breached even after kill
19:03:26.382   0 com.android.launcher3    min watermark is breached even after kill
19:03:27.283   0 com.android.launcher3    device is not responding
19:03:30.192   0 com.android.launcher3    device is low on swap and thrashing (308%)
19:03:32.000     memhog                   killed by the OOM killer of the kernel
```

Compare with the [table of the reasons](#tbl-mem-lmkd):

- The order is that of `oom_score_adj`: 37 cached processes, from 995 to 900, then the previous application (700),
  the keyboard, the services, and at last the home screen, which is in the foreground (0).
- The reason decides how far the kills go. "Low watermark" alone killed only cached processes, the last one at 925. From
  there the swap was low too, with less than 10 % free, and processes that the user needs could die: the keyboard, at 201, with 6 % of the swap free. The first kill at 0 came with
  `PRESSURE_AFTER_KILL`, a reason that protects nobody.
- A kill at 0 does not help for long. The activity manager starts the launcher again at once: it was killed eight
  times in four seconds.
- **The guilty program survived all this.** `lmkd` only knows the processes that were declared to it with
  `LMK_PROCPRIO`, and the activity manager declares its own. A native program that you start yourself is not in its list, whatever its `oom_score_adj`. Only the OOM killer of the kernel sees it,
  and it came last, when no swap was left.

The last point matters for an embedded product: a native daemon with a leak makes the *applications* die. When
`LOW_MEMORY` appears often in the exit reasons, look at the native processes too, and give your daemon a limit
in its own cgroup.

```
# dumpsys activity exit-info | grep "reason=3"
  process=com.android.deskclock reason=3 (LOW_MEMORY) subreason=0 (UNKNOWN) status=0
```

::: warning
Do not repeat this test on a device that you share, and never with a value of `oom_score_adj` below 0.
A root shell of `adb` has the value -1000, "never kill", and its children inherit it. We made this
mistake with a program in a cgroup with a limit of 64 MB: the kernel had no right to kill it, and it
turned in the reclaim code, at 100 % of a processor, until we stopped it by hand.
:::

## Cached processes: compaction and freezer {#sec-mem-cached}

Before anything is killed, the system makes the cached processes cheaper. `CachedAppOptimizer`[]{.idx
key="CachedAppOptimizer"} (package `am`) does it in two steps, already seen in
[chapter 31](#sec-am-freezer):

1. **Compaction**, when a process is cached or frozen. The kernel receives `process_madvise()` with
   `MADV_PAGEOUT` for the anonymous pages, the file pages, or both: exactly the line `MADV_PAGEOUT` of
   our small program. A process with less than 12 MB of anonymous memory, or which was compacted a
   short time ago, is left alone.
2. **Freeze**, 10 seconds after the process became cached. A frozen process does not touch its pages:
   they stay in the swap.

The event `am_compact` gives the RSS before (total, file, anonymous, swap) and the change:

```
am_compact: [7799,org.example.states,ANON,166828,115360,50576,0,-8660,0,-8644,8644,324,...
```

Here, 8.6 MB of anonymous memory went to the swap in 324 ms. In the table of the first section, the
line `cached` shows the result: 98.6 MB of swap out of 101.4 belong to cached processes.

`onTrimMemory()`[]{.idx key="onTrimMemory()"}, the older method, asked the applications to free their
caches. Since Android 14, they receive only two levels: `TRIM_MEMORY_UI_HIDDEN` when the
user interface is not visible any more, and `TRIM_MEMORY_BACKGROUND` when the process becomes cached. The
other constants are deprecated: a frozen process cannot run code to free memory. For a test:
`am send-trim-memory PACKAGE COMPLETE`.

## Limits for one application {#sec-mem-limits}

### The Java heap {#sec-mem-java}

The oldest limit is the size of the Java heap: `dalvik.vm.heapgrowthlimit`[]{.idx
key="Property!dalvik.vm.heapgrowthlimit"} for a normal application (192 MB on our device), and
`dalvik.vm.heapsize` for one with `android:largeHeap="true"` (512 MB). Over it, the application
receives an `OutOfMemoryError`. It says nothing about native memory, pictures and buffers, which are
the major part today.

### The memory limiter {#sec-mem-limiter}

Android 17 adds a limit for everything[]{.idx key="Memory limiter"}. The controller `memory` of the
cgroups version 2 counts the pages of each application, and `MemoryLimiter` (package `am`) sets the
values [@android-memory-limiter]:

| File | Cgroup | Value | Over the limit |
|---------------------|---------|-----------------|------------------------------------------|
| `memory.high` | UID | 90 % of the limit | the kernel slows it down and reclaims its pages |
| `memory.max` | UID | the limit | one of its processes is killed |
| `memory.swap.max` | process | the limit for swap | no more pages go to the swap |

: Files that carry the limits {#tbl-mem-limiter}

The limit depends on the RAM of the device and on the visibility of the application, in
`/system/etc/memory-limiter-config.xml`:

| RAM | Visible | Not visible | Swap, visible | Swap, not visible |
|:------------|--------:|--------:|--------:|--------:|
| less than 3.2 GB | none | none | none | none |
| 4 GB | 2 GB | 1 GB | 1 GB | 1 GB |
| 6 GB | 4 GB | 2 GB | 2 GB | 2 GB |
| 8 GB | 5 GB | 3 GB | 3 GB | 3 GB |
| 12 GB | 8 GB | 4 GB | 4 GB | 4 GB |
| 16 GB | 10 GB | 5 GB | 5 GB | 5 GB |

: Limits of the AOSP configuration {#tbl-mem-limits}

```
# am memory-limiter status
Memory limiter
  enabled                  limits=true              killing=true             ignored=none
  visible:                 mem=2048MB               swap=1024MB              anonSwap=3072MB
  not-visible:             mem=1024MB               swap=1024MB              anonSwap=2048MB
```

The limits are wide: they stop a leak, not a normal application. Only application UIDs (10000 and
more) are concerned, and a persistent process has no limit. For the native daemons, the build contains `pmgd`
(*process memory guardian*[]{.idx key="pmgd (process memory guardian)"},
`system/memory/guardian`), which kills the targets of a list when they are over their limit. Do not
use it in a new product: the documentation says that it is no longer supported. It replaces it with
the opposite idea, a *floor* for the daemons that must not become slow: a manager in
`system_server` writes `memory.min`, 90 % of what the process uses, behind the flag
`system_process_memory_budgets` [@android-system-budgets]. Our
image does not contain this class yet: check yours with `strings` on `services.jar`.

With QPR2, an application can also declare its own, lower budget in its manifest
(`<memory-budget>`) and follow its use with `MemoryBudgetManager`. An embedded product that contains
three known applications has here a simple and strong tool: a leak of one of them does not take
the memory of the others.

### A cage for a native program {#sec-mem-cage}

The same files protect the system from your own tools. `cage.sh` of `examples/25-memhog` creates a
cgroup, sets the two limits, and runs a command in it:

```{.sh include="25-memhog/cage.sh"}
```

With 64 MB of RAM and a free swap, a program that writes 96 MB ends normally: the kernel moved 33 MB
to the swap while it was running. Without swap, it is killed:

```
# sh cage.sh 64M max ./memhog eat 96                 # sh cage.sh 64M 0 ./memhog eat 96
exit code 0                                          exit code 137
peak 67108864, swap peak 34918400                    peak 67108864, swap peak 0
max 152                                              max 22
oom 0                                                oom 1
oom_kill 0                                           oom_kill 1
```

For a daemon of the product, `init` can do the same with task profiles or `memcg.*` options in the
`service` block ([chapter 19](#ch-initrc)).

## Choosing the size, and small devices {#sec-mem-small}

Android has a second configuration, *Go edition*[]{.idx key="Go edition"}, for devices with little
memory. In AOSP, it is a set of files that a product inherits
(`build/make/target/product/go_defaults.mk` or `go_defaults_512.mk`). The center is one property,
`ro.config.low_ram=true`[]{.idx key="Property!ro.config.low\_ram"}, which about forty files of the
framework read through `ActivityManager.isLowRamDevice()`.

| Setting | Normal | Go |
|-----------------------------------------|----------------------|------------------------|
| `ro.config.low_ram` | false | true |
| `dalvik.vm.heapgrowthlimit`, `heapsize` | 192m, 512m (ours) | 128m, 256m |
| system server compiled with | `speed-profile` (ours) | `speed-profile` |
| `MALLOC_LOW_MEMORY` (allocator) | no | yes |
| debug information of the Java code | full | minimal |
| `dalvik.vm.madvise-random` | false | true |
| `pm.dexopt.downgrade_after_inactive_days` | not set | 10 |
| processes that receive broadcasts together | 4 | 2 |
| services that start together in the background | 8 | 1 |
| recent applications kept | 48 | 36 |
| split screen, bubbles, pictures in notifications | yes | no |

: What the Go configuration changes in AOSP {#tbl-mem-go}

The last lines come from the calls of `isLowRamDeviceStatic()` in `frameworks/base`: a search with
`grep` gives the complete list, and it is the best documentation of the Go edition.

To choose the RAM of a product, do not start from a table. Start from a measure:

1. Run the real applications of the product, in the real use, for a day.
2. Add the PSS of the classes `native`, `system`, `persistent`, `foreground` and `visible`, the memory
   of the kernel, the DMA-BUF, and the file pages in use. This is the *working set*: it must fit, with a
   margin of 20 to 30 %.
3. Check the pressure: `total` of `/proc/pressure/memory` before and after. If `full` grows during
   normal use, the RAM is too small, whatever `MemAvailable` says.
4. Check the kills: `dumpsys activity exit-info`, reason `LOW_MEMORY`. Some kills of cached processes are
   normal. A kill below 200 is a defect of the product.

::: tip
Before you add RAM, remove processes. On our device the largest removable parts are the virtual
machine of the storage (110 MB), the media provider, and Bluetooth, telephone and NFC when the product
has no such hardware.
:::

::: exercises
1. Run `memhog lesson` and explain why the PSS of the child is 16.7 MB just after `fork()`, and why it
   grows when the child writes.
2. Run `examples/25-procmem` before and after you open five applications. Which class grows? What
   happens to the numbers 30 seconds after you go back to the home screen?
3. Use `cage.sh` with `memory.high` instead of `memory.max`. What is the difference for a program that
   goes over the limit?
4. Find the largest library of `com.android.systemui` with `showmap`. How much would you save by
   removing it from this process only?
5. A device with 2 GB of RAM kills the music player when the user opens the camera. Which values of
   [table](#tbl-mem-lmk-props) do you look at first, and which one do you *not* change?
6. Write a script that prints the ratio of the zram every minute. When is it a bad idea to increase
   the size of the zram?
7. Your product contains one application of 1.2 GB on a device of 4 GB. Will the memory limiter kill
   it? In which state? What do you do?
:::
