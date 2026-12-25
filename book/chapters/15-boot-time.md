# Boot Time, Boot Modes, and Boot Repair {#ch-boottime}

The previous chapters described the normal boot. This one is about the three questions that remain in a product: how to make it shorter, how a device starts when it does not start normally (recovery, fastbootd,
charger, safe mode, DSU), and how to find out why it does not start at all.

## Define what you measure {#sec-bt-target}

"The boot time" does not exist: there are several, and shortening one may lengthen another. Choose the milestone from the point of view of the user:

| Product | Milestone that matters | How to read it |
|:--------------------|:----------------------------------------|:------------------------------------|
| Phone, tablet | lock screen, then usable home | `sys.boot_completed`, end of the CPU load |
| Car | rear view camera, then navigation | first frame of the camera program |
| Payment terminal | the business application accepts input | an event of the application |
| Set-top box | first video frame | an event of the player |
| Factory | first `adb` or first test | `init.svc.adbd` |

: Milestones for the boot time {#tbl-bt-milestones}

The car is an extreme case. In the United States, the image of the rear camera must appear within 2 seconds of the moment when the driver engages reverse gear, whatever the state of Android. No optimization of
the framework achieves that: automotive products start a native program, the Extended View System, from an early stage of `init`, or a separate operating system ([chapter 65](#ch-variants)).

Then measure *correctly*:

- Separate the four kinds of boots: normal; first after a reset; first after an update; after a crash (file system check). Only the first kind is optimized for its own sake.
- Repeat at least ten times, look at the median and the spread. A difference of 200 ms on a single boot means nothing.
- Use a `user` or `userdebug` build, never `eng`; let the device cool down; remove the SIM, or always keep the same network.
- Keep the time of the bootloader, which is often missing from the numbers ([section](#sec-boot-reason)).
- Follow the values from one build to the next: a boot gets longer by 50 ms at a time.

## Tools {#sec-bt-tools}

| Tool | Shows | Cost |
|:---------------------------------------|:-------------------------------------------|:--------------------|
| `11-boot-timeline`, `bootstat -p` | milestones | none |
| `dmesg`, `took NNNms` | slow commands of `init` | none |
| `14-server-timing` | steps of `system_server` | larger log |
| boot chart | CPU, disk, processes, over time | low |
| Perfetto at boot | scheduling, locks, Binder, disk | medium |
| `initcall_debug` | drivers of the kernel | long log |
| `bootanalyze.py` (`system/extras/boottime_tools`) | statistics on many restarts | restarts |

: Tools for the boot time {#tbl-bt-tools}

### The boot chart {#sec-bt-chart}

`init` contains a small recorder. If the file `/data/bootchart/enabled` exists, it copies `/proc/stat`, `/proc/diskstats`, and `/proc/PID/stat` of all processes every 200 ms, until the end of the boot. The recording starts when `/data` is mounted; with `androidboot.bootchart.enabled=1` in
the bootconfig, it starts at `early-init`, in `/dev/bootchart`. The example `15-bootchart` records and summarizes:

```console
$ ./capture.sh /tmp/chart                 # restarts the device
$ ./bootchart.py /tmp/chart top 8
   cpu s  user   sys  start s    pid  process
    4.29  2.83  1.46     6.72    877  system_server
    1.79  0.19  1.60     0.20      1  init second_stage
    1.48  1.07  0.41     9.09   1146  com.android.systemui
    1.26  0.08  1.18     4.36    780  logcat -b all -v threadtime -f /dev/hvc2 *:V
    1.25  0.52  0.73     3.20    610  zygote64
    0.62  0.19  0.43     1.66    416  logd
    0.62  0.40  0.22     5.54    848  bootanimation
    0.57  0.52  0.05    10.67   1509  com.android.launcher3
```

```{.plot caption="Use of the processors during a normal boot (virtual device, 3 CPUs)" x="2 12 1 Time since the start of the kernel (s)" y="0 100 20 Percent" #fig-bt-load}
idle: 2.64,63 3.05,54 3.47,23 3.89,1 4.30,5 4.75,0 5.17,6 5.59,16 6.01,11 6.43,35 6.84,58 7.24,52 7.66,43 8.06,34 8.48,24 8.90,15 9.31,14 9.74,8 10.19,5 10.61,9 11.02,6 11.44,6 11.86,7
waiting for the disk: 2.64,12 3.05,5 3.47,5 3.89,14 4.30,69 4.75,24 5.17,39 5.59,22 6.01,21 6.43,13 6.84,2 7.24,3 7.66,5 8.06,3 8.48,5 8.90,7 9.31,2 9.74,2 10.19,2 10.61,2 11.02,1 11.44,2 11.86,3
user: 2.64,4 3.05,5 3.47,16 3.89,19 4.30,4 4.75,11 5.17,14 5.59,14 6.01,25 6.43,28 6.84,17 7.24,22 7.66,29 8.06,28 8.48,28 8.90,33 9.31,37 9.74,29 10.19,52 10.61,53 11.02,57 11.44,64 11.86,67
```

[The curve](#fig-bt-load) tells the story of this boot in three acts, and each one calls for a different remedy:

- **3.9 to 6 s: saturation by the disk.** The classes `hal`, `core`, and `main` start together. There is no idle time, and up to 69% of the time is spent waiting for reads. This is where the Zygote lost its two seconds. Remedy: start fewer things at once, or read earlier and
  sequentially.
- **6.4 to 8.5 s: one thread works.** Half of the processors are idle: `system_server` starts its services one after the other. A faster processor would help; more processors would not. Remedy: shorten or move the long steps of the main thread.
- **After 9 s: saturation by the processors.** SystemUI, home, and the applications are all started at the same time. Remedy: delay what is not visible.

The list of processes also contains a nice surprise. The fourth consumer is a `logcat` that copies the whole log to a console: a debugging tool, specific to the virtual device, costs 1.3 s of processor. Look for yours before you optimize anything else.

### Perfetto from the first second {#sec-bt-perfetto}

To know *why* a thread does not progress, record its scheduling, its Binder calls, and its locks with Perfetto ([chapter 62](#ch-tracing)):

```console
$ adb push boottrace.pbtxt /data/misc/perfetto-configs/boottrace.pbtxt
$ adb shell setprop persist.debug.perfetto.boottrace 1 && adb reboot
$ adb pull /data/misc/perfetto-traces/boottrace.perfetto-trace       # when the boot is over
```

The property clears itself: one recording per request. The trace starts with the daemons `traced`, after `/data` is mounted; for what happens before, the kernel can record from its first second with `trace_event=sched_switch,block` on its command line.

## Making the boot shorter {#sec-bt-levers}

First find the *critical path*: the chain of steps in which each one waits for the previous one. Shortening a step that is not on it changes nothing. Then, for each step of the path, ask four questions, in this order: can it be removed? Can it be done after the boot? In parallel? Faster?

| Stage | Levers | Gain measured by Google in 2017 |
|:---------------|:-------------------------------------------------------|:------------------------------|
| Bootloader | no log on the serial port; no waiting for keys; load in parallel | 1.6 s |
| | LZ4 instead of gzip for the kernel and the ramdisks | 0.4 s |
| Kernel | fewer drivers and options, asynchronous probes | 0.3 s |
| | prefetch of the hash tree of dm-verity | 0.3 s |
| Disk | larger read-ahead and queue during the boot | 2 s |
| `init` | parallel services instead of commands; no useless `exec` | 1.5 s |
| | `zygote-start` as early as possible | 0.25 s |
| Animation | starts early, ends at once | 2 s, 5 s |

: Levers, with the gains published for the first Pixel {#tbl-bt-levers}

These numbers [@android-boottimes] are old and belong to one device, but the order of magnitude is instructive: the largest gains do not come from clever algorithms but from things that should not have been there.

**Kernel modules.** Load in the first stage only the modules needed to mount the partitions, and the others later from `vendor_dlkm`, by a service that `init` does not wait for. Compare `modules.load` with what the storage really needs. `androidboot.load_modules_parallel=true` helps when the probes are slow.

**`init` scripts.** Search for `took` in the log. Each `exec`, `exec_start`, and `wait_for_prop` on the path between `early-init` and `zygote-start` delays everything ([13-init-rc](#sec-rc-order) lists them). Replace a long command by a service that sets a property when it has finished, and make only those that need it wait for it.

**Reading ahead.** Android 17 contains `prefetch`: a program that records, during a boot, which blocks are read, and that reads them in advance during the next ones, with a queue depth suited to flash memory. It is installed but not started: the manufacturer enables it in a vendor script, and chooses the moment. Measure: on a device limited by its processor, it does not
help.

**ART.** The boot image and `system_server` must be compiled in advance; if they are not, `odsign` or the Zygote compile them at boot, which takes tens of seconds. Look for `odrefresh` in the log, and check that `dalvik.vm.*` was not modified ([chapter 27](#ch-art)).

**`system_server`.** Remove the services that the product does not have, through the `PackageManager` features (`android.hardware.*`) that they test, rather than by editing `SystemServer.java`. For your own services: nothing slow in the constructor or in `onStart()`; prepare the
data in `SystemServerInitThreadPool`; wait for phase 1000 for what is not urgent.

**Applications.** `android:persistent="true"` and a receiver of `BOOT_COMPLETED` in each pre-installed application cost as much as the framework. Count the `am_proc_start` events of the first minute; there are 44 on our virtual device, which has almost no applications.

::: warning
Some "optimizations" found on the internet destroy the device or its security: disabling dm-verity or SELinux, removing the wait for `keystore2`, `odsign`, or the boot control HAL, mounting `/data` without a check, keeping processors at their maximum frequency forever. They also make the compatibility tests fail.
:::

The fastest boot is the one that does not happen. A tablet on a wall or a car can suspend to RAM and wake up in less than a second ([chapter 35](#ch-power)); some devices also suspend to disk (`androidboot.hibernation_resume_device`), where the first stage of `init` restores the image before it mounts anything.

## The other ways to start {#sec-bt-modes}

The same kernel and the same `init` serve all the modes of the device. What changes is the root file system and the list of scripts.

| Mode | Entered by | Root | What runs |
|:-------------------|:-----------------------------------|:-----------------------------|:------------------------|
| Normal | default | `/system` | everything |
| Bootloader (fastboot) | keys, `adb reboot bootloader` | none: no kernel | the fastboot server |
| Recovery | keys, `adb reboot recovery`, updates | ramdisk of `vendor_boot` or `recovery` | `recovery`, `adbd` |
| fastbootd | `adb reboot fastboot` | same as recovery | `fastbootd` |
| Sideload | `adb reboot sideload` | same as recovery | `recovery`, `minadbd` |
| Charger | charger connected, device off | `/system` or recovery | `charger`, health HAL |
| Safe mode | volume down during the boot | `/system` | without installed applications |
| Quiescent | `adb reboot quiescent` | `/system` | everything, screen off |
| DSU | "DSU Loader" | another system, in `/data` | a GSI |

: The boot modes {#tbl-bt-modes}

### Recovery and fastbootd {#sec-bt-recovery}

[Recovery]{.idx} is a small Linux system in a ramdisk, with its own `init.rc`. It does what a running system cannot do to itself: erase `/data`, install an update package on a device without A/B, repair.

```{.seq caption="A factory reset, from the settings to the first boot" #fig-bt-reset}
participants: Settings, init, Bootloader, Recovery
Settings -> init: BCB: boot-recovery, --wipe_data
Settings -> init: sys.powerctl=reboot,recovery
init -> Bootloader: restart
Bootloader: reads misc
Bootloader -> Recovery: kernel, without force_normal_boot
Recovery: copies the arguments, keeps the BCB
Recovery: formats /data and /metadata
Recovery: erases the BCB
Recovery -> Bootloader: restart
Bootloader -> init: normal boot: "formattable"
```

The order of the two last operations of the recovery makes the reset *resumable*: if the battery is removed in the middle, `misc` still contains the request. Destroying `/metadata` destroys the keys that encrypt the metadata of `/data`: the old content is unreadable even if some blocks have survived.

`fastbootd` runs in the same environment. The bootloader cannot write into `system` since dynamic partitions exist, because it would need to understand the metadata of `super`; a program of Android does it, with the fastboot protocol ([chapter 15](#ch-adb)).

On a `user` build, the recovery only accepts packages signed with a key of its `otacerts.zip`, and does not offer a shell. On `userdebug`, `adb shell` works, which makes it the best observation post for a system that does not start: mount the partitions, read the logs, replace a file.

### Charger {#sec-bt-charger}

If a device that is off receives power, the hardware starts it. The bootloader recognizes the case, and passes `androidboot.mode=charger`. `init` then replaces the trigger `late-init` with `charger`: only the class `charger` starts, with the health HAL that draws the battery. Without `/data`, without the Zygote, the consumption stays low. A long press on
the power button causes a complete restart; it is also possible to continue the boot in the same session, if `ro.enable_boot_charger_mode=1`.

### Trying another system: DSU {#sec-bt-dsu}

[Dynamic System Updates]{.idx} start another system image, typically a GSI, without touching the installed one. `gsid` writes the image in a file of `/data` and a marker in `/metadata/gsi`. At the next boot, the first stage of `init` sees the marker ("DSU detected"), builds the logical partitions
from this file instead of `super`, and uses another `/data`. A normal restart returns to the original system. This is the easiest way to know whether a fault belongs to `vendor` or to `system` ([chapter 13](#ch-images)).

## Repairing a boot {#sec-bt-repair}

Do not guess: find the last thing that worked. [The figure](#fig-bt-repair) divides the sequence into six pieces with five questions.

![Where to look when a device does not start](figures/ch15-repair.pdf){#fig-bt-repair width=80%}

**Before adb.** Three sources exist, and it is worth preparing them all before the first failure:

- the serial console, with `console=ttyXXX` and `printk.devkmsg=on`;
- *pstore*: after a warm restart, `/sys/fs/pstore/console-ramoops-0`, readable from the recovery;
- the first stage console, `androidboot.first_stage_console=1`, on a debug build.

**Logs of the previous boot.** `logd` keeps nothing after a restart, unless you ask for it: `setprop persist.logd.logpersistd logcatd` writes the log in `/data/misc/logd`. `adb logcat -L` shows what pstore has kept of it, and `dropbox` contains the crashes: `dumpsys dropbox --print SYSTEM_BOOT`.

**Divide in two.** When a new image does not start, replace its halves by those of an image that does: a GSI in `system` clears or accuses `vendor`; the kernel and `vendor_boot` of the previous build do the same for the modules. The other slot is often a good reference: `fastboot set_active other`.

| Message or symptom | Cause | Remedy |
|:------------------------------------------|:------------------------------------|:------------------------------|
| `Unable to mount root fs`, `No working init` | ramdisk absent or of another format | header of `init_boot`, compression |
| `partition(s) not found in /sys` | storage module not loaded, wrong `boot_devices` | `modules.load`, bootconfig |
| `Failed to read default fstab` | file name differs from `ro.hardware` | `fstab_suffix`, content of the ramdisk |
| `Error verifying vbmeta image` | `vbmeta` from another build | flash the whole set |
| `Failed to mount /vendor` | `super` incomplete or old | `fastbootd`, `flashall` |
| long pause, then `Loading SELinux policy` | policy compiled on the device | same build for `system` and `vendor` |
| `critical process 'X' exited 4 times` | crash of a daemon | tombstone, console |
| `keystore2` or `vold` wait forever | KeyMint or Gatekeeper HAL missing | manifest, class `early_hal` |
| `Waited one second for ...` | HAL declared but absent | VINTF, `.rc`, domain |
| `/data` erased at each boot | keys refused: other OS version or lock state | rollback of the security patch level |

: Messages that explain a failed boot {#tbl-bt-messages}

**SELinux, only as a question.** Starting once in permissive mode (`androidboot.selinux=permissive`, on a debug build) answers one question: "is it a denial?" If the device then starts, read the `avc` lines and write the rules; do not ship the answer.

::: {.history title="From the 2014 course"}
The advice of the course for a shorter boot was to remove services from `SystemServer.java`, to reduce the list of preloaded classes, and to put the animation in the ramdisk. The first one makes updates painful, the second one makes every application slower and larger, and the third one is no longer possible. Android has since then done the work itself where it was
possible: parallel phases, compiled `system_server`, tables instead of scripts for the labels of `sysfs`.
:::

::: exercises
1. Record a boot chart of your device with `15-bootchart`, and draw the three curves of [the figure](#fig-bt-load). Identify the periods limited by the disk, by one thread, and by all the processors.
2. List the commands of `init` that took more than 50 ms. Which ones are on the critical path to `zygote-start`?
3. Measure ten boots with `11-boot-timeline`, and compute the median and the spread of `sys.boot_completed`. How many boots do you need to prove a gain of 100 ms?
4. On a virtual device, add `sleep 3` in a service started with `exec_start` at `post-fs`, then in a service started with `start`. Compare the timelines.
5. Start the recovery (`adb reboot recovery`), and compare `ps -A`, `mount`, and `getprop ro.bootmode` with those of the normal mode.
6. Install a GSI with DSU on a device that you can erase. Which partitions of `dmctl list devices` have changed?
7. A colleague proposes to mount `/data` after the home screen in order to save 500 ms. Which three things would stop working?
8. A device returns to fastboot 20 seconds after each start. Describe your first five commands, and what you will do for each possible answer.
:::
