# init, the First Process {#ch-init}

The kernel starts one program, and only one. When it does, there is no driver for the disk, no
`/system`, no security policy, and no other process. This chapter follows `init` from this empty
world to the loop in which it will spend the rest of its life: how it finds and verifies the
partitions, how it puts SELinux in place, how it creates the system properties, how it executes its
scripts, and how it stops the device. The language of the scripts is the subject of [chapter
13](#ch-initrc).

## One program, four roles {#sec-init-roles}

`init` is a single executable, `/system/bin/init`, which starts itself again several times. Its
`main()` looks at its name and at its first argument [@aosp-init]:

| Command | Role | SELinux domain |
|:---------------------------------|:-------------------------------------------|:-------------------|
| `/init` | first stage: find and mount the partitions | `kernel` |
| `init selinux_setup` | load the policy | `kernel` |
| `init second_stage` | execute the scripts, supervise the services | `init` |
| `init subcontext CONTEXT FD` | execute the commands of vendor scripts | `vendor_init` |
| `ueventd` | create the files of `/dev`, load firmware | `ueventd` |

: The roles of the executable `init` {#tbl-init-roles}

The first three are the *same process*, pid 1: each stage ends with `execv()`, not with `fork()`.
Two reasons force these successive executions. The first is memory: the first stage comes from the ramdisk
and is linked statically, whereas the following ones come from `/system`, verified, and updated with
it. The second is SELinux: the domain of a process changes when it executes a file. The first stage
runs before any policy, in the domain `kernel`; to become `init`, pid 1 must execute a file labeled
`init_exec` *after* the policy is loaded.

```{.seq caption="The stages of init (dates of a real boot, in seconds)" #fig-init-stages}
participants: Kernel, First stage, SELinux stage, Second stage, Children
Kernel -> First stage: /init (0.390)
First stage: /dev, /proc, /sys; 19 modules
First stage: dm-linear, dm-verity, mounts
First stage -> SELinux stage: execv (0.599)
SELinux stage: loads the policy, enforcing
SELinux stage -> Second stage: execv (0.634)
Second stage: properties, namespaces, scripts
Second stage -> Children: vendor_init (0.653)
Second stage -> Children: ueventd (0.665)
Second stage: loop: one command at a time
```

On a device that runs, one sees the second stage, its subcontext, and `ueventd`:

```console
$ adb shell su root ps -A -o PID,PPID,LABEL,ARGS | grep -E "init|ueventd"
    1     0 u:r:init:s0                    init second_stage
  121     1 u:r:vendor_init:s0             init subcontext u:r:vendor_init:s0 16
  122     1 u:r:ueventd:s0                 ueventd
```

::: {.history title="From the 2014 course"}
In 2014, `init` was one program with one stage, in the ramdisk with its scripts; the ramdisk stayed
mounted as `/` for the whole life of the device; and `init.rc` mounted `/system` with a plain
`mount` command. The stages appeared with verified dynamic partitions: today `/` *is* the system
partition, and the ramdisk is erased after half a second.
:::

## The first stage {#sec-init-first}

The first stage has one objective: to mount `/system` and its neighbors. It cannot use anything that
is in them, so its own binary, its libraries, and the kernel modules are all in the ramdisk.

**1. A minimal environment.** `init` mounts a tmpfs on `/dev`, then `devpts`, `proc`, `sysfs`, and
`selinuxfs`; it creates by hand the six device nodes it needs (`kmsg`, `random`, `urandom`, `ptmx`, `null`,
and `kmsg_debug` in builds that can be debugged). `/proc` is mounted with `hidepid=2`, so that a process sees only its own
entries unless it belongs to the group `readproc`: an application cannot list the others. `/proc/bootconfig`
becomes readable by root only.

**2. The kernel modules.** With a GKI kernel, the drivers of the storage are modules. `init` reads
`modules.load` in `/lib/modules`, or `modules.load.recovery` and `modules.load.charger` in these
modes, and loads the files in that order with their dependencies. If there is a directory named after the exact version of
the kernel, only this one is used. The virtual device loads 19 modules in 127 ms, of which 72 ms
for `virtio_pci`, which probes its devices while it loads. The parameter `androidboot.load_modules_parallel`
starts one thread per processor, which load at the same time the modules that do not depend on each other. Its values differ
by the size of the batches: `true`, `performance` (a new batch as soon as one thread is idle), or `conservative` (never more modules than threads).

**3. Console and recovery.** If the bootconfig asks for a [first stage console]{.idx} (`androidboot.first_stage_console=1`,
userdebug and eng builds), a shell starts here: it is the only way to look around when no partition can be mounted. If the
device starts in recovery mode, the stage ends here: the ramdisk already contains the complete recovery system.
What distinguishes the two cases is `androidboot.force_normal_boot=1`, or the absence of the recovery
files in the ramdisk.

**4. The fstab.** The ramdisk contains `fstab.$(hardware)` or `fstab.$(fstab_suffix)`, and `init` keeps the lines that
have the flag `first_stage_mount`:

```text
#device    mount      type  options   flags
system     /system    erofs ro        wait,logical,first_stage_mount,slotselect,
                                      avb=vbmeta_system,avb_keys=/avb
vendor     /vendor    erofs ro        wait,logical,first_stage_mount,slotselect,avb=vbmeta
.../metadata /metadata ext4 noatime   wait,check,formattable,first_stage_mount
.../userdata /data    f2fs  noatime   latemount,wait,check,quota,formattable,
                                      fileencryption=...,keydirectory=...,checkpoint=fs
```

| Flag | Effect |
|:-----------------------|:--------------------------------------------------------------|
| `first_stage_mount` | mounted by the first stage, not by the scripts |
| `logical` | the name is a logical partition of `super` |
| `slotselect` | `_a` or `_b` is appended to the name |
| `avb=NAME` | verified with dm-verity, descriptor found in `NAME` |
| `avb_keys=DIR` | public keys accepted for a generic system image (GSI) |
| `latemount` | mounted by `mount_all --late` |
| `formattable` | formatted if it is empty: first boot of a new device |
| `check` | `fsck` before the mount |
| `fileencryption`, `keydirectory` | encryption of files and of metadata ([47](#ch-storage)) |
| `checkpoint=fs` or `block` | changes can be undone if an update fails ([53](#ch-updates)) |
| `wait`, `nofail` | wait for the device; continue without it |

: The fstab flags that belong to Android {#tbl-init-fstab}

**5. The block devices.** `ueventd` does not run yet, therefore `init` asks the kernel to repeat its events (it writes `add` in
the `uevent` files of `/sys`) and creates only the nodes it is looking for: `super`, `metadata`, the `vbmeta` partitions. It mounts
`/metadata` first, because that is where an update leaves its state.

**6. The logical partitions.** `super` begins with a table, the *LP metadata*: name and extents of each logical
partition. For each one, `init` creates a device-mapper device of type `linear`. If an update is in
progress, this table does not suffice: some blocks are still in a compressed copy-on-write file in `/data`,
and `init` starts a copy of the daemon `snapuserd` that was in the ramdisk to serve them
([chapter 53](#ch-updates)).

**7. The verification.** For a partition that has the flag `avb`, `init` reads the hash tree descriptor
of `vbmeta`, whose digest the bootloader has published, and stacks a second device of type `verity` on top of
the first one. From now on, any block read from the partition is hashed and compared; what the kernel
does with an error was decided by the bootloader ([section](#sec-boot-verity-errors)).

**8. The mounts.** `/system` is mounted first, and `init` then changes the root: `/system` *becomes* `/`. The other
partitions follow: `odm`, `product`, `system_ext`, `vendor`, and the three partitions of modules.
Finally `init` deletes the files of the ramdisk one by one, because nothing else would give their memory back.

![From the partition `super` to a mounted `/system`](figures/ch12-dm.pdf){#fig-init-dm width=72%}

All these steps between the end of the modules and the last mount take 20 ms: device mapper only builds tables, and it reads data on demand.
The result can be inspected with `dmctl`, whose output is the exact image of [the figure](#fig-init-dm):

```console
$ adb shell su root dmctl list devices
system-verity        : 254:9
system_a             : 254:1
vendor-verity        : 254:13
vendor_a             : 254:6
userdata             : 254:17
...
$ adb shell su root dmctl table system_a
0-2335024: linear, 253:10 575488
$ adb shell su root dmctl table system-verity
0-2291136: verity, 1 254:1 254:1 4096 4096 286392 286392 sha256 0896116d3038... cd7ff2155ea5...
$ adb shell mount | grep " / "
/dev/block/dm-9 on / type erofs (ro,seclabel,nodev,relatime,user_xattr,acl,...)
```

`system_a` has 2,335,024 sectors but only 2,291,136 are protected data: the 22 MB of difference contain the hash
tree, error correction codes, and a `vbmeta` structure.

::: note
**The debug ramdisk.** A `user` build can be tested with the tools of a `userdebug` build without changing `/system`:
flash `vendor_boot-debug.img` (or `boot-debug.img`) on an *unlocked* device. This ramdisk contains the file
`/force_debuggable`, properties that allow `adb root`, and a more permissive policy, which the first stage copies for the next
ones. The vendor tests (VTS) work this way: they test the final image of the system.
:::

## The SELinux stage {#sec-init-selinux}

The second execution of pid 1 is the shortest: 29 to 35 ms. It must load the policy *before* any other process
exists, since a process started without a policy would keep the domain `kernel`, which may do nearly everything.

Since Treble, no single file contains the policy ([chapter 49](#ch-selinux)). `system`, `system_ext`, `product`, `vendor`, and `odm` each
contribute rules in CIL, the text format of SELinux, and any of them may be updated without the
others. Compiling them delays the boot (by 0.74 s on our virtual device), so the build also produces a compiled policy for the exact combination of the factory image:

1. Find `/odm/etc/selinux/precompiled_sepolicy`, or the same file in `/vendor` if there is no `odm`.
2. Next to it are the SHA-256 of the platform parts with which it was compiled. Compare them with those of the present
   `system`, `system_ext`, and `product`.
3. If all match, load the file. Otherwise, for example with a GSI, or after an update of `system` alone, call `secilc` to
   compile all the parts now, and load the result.
4. Switch to enforcing mode: always in a `user` build; elsewhere, unless `androidboot.selinux=permissive`.
5. Restore the label of `/system/bin/init`, and execute it: the policy contains the transition from `kernel` to `init`.

```console
$ adb shell su root ls -l /odm/etc/selinux /sys/fs/selinux/policy
-rw-r--r-- 1 root root 908630 2009-01-01 00:00 precompiled_sepolicy
-rw-r--r-- 1 root root     65 2009-01-01 00:00 precompiled_sepolicy.plat_sepolicy_and_mapping...
...
-r--r--r-- 1 root root 908630 2026-12-24 16:17 /sys/fs/selinux/policy
```

The sizes are the same: the kernel has loaded the precompiled file. When a boot becomes slower by several seconds
after a change in the policy, compare the two digests first.

This stage also handles `adb remount`: if overlays are active, it prepares them while it still has the rights of the kernel domain,
and passes through a small program, `overlay_remounter`, before the second stage.

## The second stage, in order {#sec-init-second}

`SecondStageMain()` is a long function that reads like a list. The order is dictated by
dependencies, and each line of [the table](#tbl-init-second) is a possible cause of failure.

| # | Step | Why at this place |
|--:|:--------------------------------------------------|:------------------------------------------------|
| 1 | `oom_score_adj` = -1000; priority raised during the boot | the kernel must never kill pid 1 |
| 2 | create the properties, load the `.prop` files | everything else reads them |
| 3 | labels of `/dev`, of the property areas | created before the policy knew them |
| 4 | `epoll`, `signalfd` for `SIGCHLD` | before the first child |
| 5 | property service: two sockets, two threads | before the first `setprop` |
| 6 | dates `ro.boottime.init*`, lock state, USB controller | uses the properties |
| 7 | mount namespaces for the APEXes | before the first service |
| 8 | subcontext `vendor_init` | before the vendor scripts |
| 9 | parse all scripts | about 90 files, 8 ms |
| 10 | fill the queue of actions, enter the loop | |

: What the second stage does before its loop {#tbl-init-second}

### The properties are born {#sec-init-properties}

A property is visible to all processes through shared memory ([section](#sec-prop-memory)), and only `init` may write there.
`PropertyInit()` compiles the `property_contexts` files of all partitions into one lookup
structure, creates an area of memory for each SELinux type, then loads values in this order:

1. device tree, bootconfig, and command line: `androidboot.x` becomes `ro.boot.x`, and a few aliases follow, such as `ro.hardware` and `ro.serialno`;
2. the `build.prop` files: `system`, `system_ext`, `system_dlkm`, `vendor`, `vendor_dlkm`, `odm_dlkm`, `odm`, `product`. A later
   file replaces the values of an earlier one, even for `ro.*`: at this moment only, they are not yet frozen;
3. derived values: `ro.product.*` is chosen among the partitions, `ro.build.fingerprint` is assembled, the list of ABIs is computed.

`persist.*` is not in this list, since these values live in `/data/property`. They arrive much later, when `init` executes
`load_persist_props`; only then does `ro.persistent_properties.ready` become true. A daemon that reads a `persist.*` property too early gets
its default value, without any error: a classical bug.

### Two threads for the properties {#sec-init-prop-threads}

`init` executes its commands one after the other, and some of them last for seconds. If the same thread served the requests to set properties,
all programs that call `setprop` would wait during this time, and `init` itself might wait for one of them: a deadlock. The service therefore runs in
separate threads, one for each socket:

| Socket | Open to | Purpose |
|:----------------------------------------|:---------------------|:-------------------------------------|
| `/dev/socket/property_service` | everybody (0666) | applications, vendor, tools |
| `/dev/socket/property_service_for_system` | root, group `system` (0660) | not blocked by a flood of requests on the other one |

: The two sockets of the property service {#tbl-init-prop-sockets}

These threads check the rights and write the value; if a trigger waits for the property, they wake up the main thread.

### One or two mount namespaces {#sec-init-namespaces}

Here is a circular problem. The C library, the linker, and ART come from APEX modules, which can be updated: the new
versions are in `/data`. But the programs that mount `/data` (`vold`, `keystore2`, `logd`...) need a C library. For years, the solution
has been to start them with the *factory* version, and the rest of the system with the current version: `init`
creates two [mount namespaces]{.idx}, identical except for `/apex` and `/linkerconfig`.

- *bootstrap*: contains the few APEXes that `apexd --bootstrap` mounts at `early-init` from the read-only partitions: runtime, i18n,
  tzdata, and a few others. A service started before `/data` is ready stays there forever.
- *default*: contains the active version of all modules. `init` moves there with the command `enter_default_mount_ns`, once `apexd` has finished.

Recent devices have a simpler arrangement. The payload files of the updated modules stay in `/data`, but `apexd` records *where their blocks are* in `/metadata`,
and maps these blocks directly on the partition with device mapper. The updated APEXes are then available before `/data` is
mounted, and one namespace suffices. `init` publishes its decision:

```console
$ adb shell getprop ro.init.mnt_ns.count
1
$ adb root && adb shell
# for p in init vold zygote64; do readlink /proc/$(pidof -s $p)/ns/mnt; done
mnt:[4026531832]
mnt:[4026531832]
mnt:[4026533858]
```

`init` and `vold` share the same namespace on this device; the Zygote has its own for another reason, storage
([chapter 29](#ch-zygote)). With the value 2, `vold` and `servicemanager` would live in another namespace than `surfaceflinger`, and a library
that "exists" for one would be absent for the other.

### Vendor commands run elsewhere {#sec-init-subcontext}

`init` may do almost everything, and vendor scripts are written by somebody else. To prevent a line of `/vendor/etc/init/*.rc` from using the
rights of `init` against the platform, its commands are not executed by pid 1. `init` forks a [subcontext]{.idx key="init!subcontext"}: a second copy of itself, in the domain
`vendor_init`, connected by a socket. It sends each command that touches files, properties, or devices of a vendor action, and receives
the result. The policy of `vendor_init` cannot touch the data of `system`. In the log, a refusal then appears like this:

```text
init: Command 'chown system system /data/system/foo' action=boot (/vendor/etc/init/x.rc:12)
      took 0ms and failed: lchown() failed: Permission denied
avc: denied { setattr } for name="foo" scontext=u:r:vendor_init:s0
      tcontext=u:object_r:system_data_file:s0
```

### The queue and the loop {#sec-init-loop}

After reading the scripts, `init` has not executed anything yet. It fills a queue: `SetupCgroups`, the trigger `early-init`, a wait until
`ueventd` has created `/dev`, `post-early-init`, `init`, and finally `late-init` or, for a device started by its charger, `charger`. Then it
enters the loop that it will never leave.

![The main loop of init](figures/ch12-loop.pdf){#fig-init-loop width=85%}

Three properties of [this loop](#fig-init-loop) explain most behaviors of `init`:

- **One command per turn.** Between two commands, `init` looks at its events: a dead child is buried even in the middle of a long action.
- **Dead children first.** The handler that collects processes runs before all others. Otherwise a program could learn that a service has exited, and ask
  `init` to start it again, before `init` itself knows that it is dead.
- **Waiting is a state, not a pause.** `exec` and `wait_for_prop` do not block the thread: they suspend the *queue*, and the loop continues to serve
  children and control messages. On the other hand, a command such as `mount_all` or `mkdir` with a slow disk blocks everything.

`init` complains about any command that lasts for more than 50 ms: `Command 'class_start hal' ... took 375ms and succeeded`. Searching for
`took` in the log of the kernel is the fastest way to find a slow boot script.

## When pid 1 fails {#sec-init-fatal}

If pid 1 exits, the kernel panics. `init` therefore handles its own failure: `LOG(FATAL)`, a failed assertion, or a signal such as `SIGSEGV`
call `InitFatalReboot()`, which prints a backtrace in the log of the kernel and restarts the device to the target written in
`androidboot.init_fatal_reboot_target`, by default `bootloader`. A child process is ready to restart the device after 5 seconds if the
backtrace itself hangs. With `androidboot.init_fatal_panic=true`, `init` causes a kernel panic instead, to obtain a full dump of the memory.

The same path is used when a *critical* service dies too often ([section](#sec-rc-restart)). A device that "goes back to fastboot alone" has often met one of these two
cases, and the reason is in the last lines of `/sys/fs/pstore/console-ramoops-0`.

## Stopping the device {#sec-init-shutdown}

A stop is also a sequence of `init`. Everything begins with one property:

```console
$ adb shell setprop sys.powerctl reboot,recovery       # what "adb reboot recovery" does
```

`PowerManager.reboot()` does the same after it has stopped the applications and asked the storage to finish. The value is
`shutdown` or `reboot`, then a comma and a detail. For `recovery`, `bootloader`, `fastboot`, and `sideload`, `init` writes a message in `misc`
([section](#sec-boot-misc)); for others, the word is only a reason that will be recorded.

| # | Step | Limit |
|--:|:-----------------------------------------------------------|:----------------------------------|
| 1 | trigger `shutdown`: last actions of the scripts | |
| 2 | record the reason in `/data` and `/metadata` | |
| 3 | start `watchdogd`; services `shutdown critical` stay alive | |
| 4 | `SIGTERM` to all other services | half of the total limit |
| 5 | `SIGKILL` to those that remain | |
| 6 | `vdc volume shutdown`: unmounts of `vold` | |
| 7 | `sync()`, end of zram, unmount of the APEXes | |
| 8 | unmount `/data`; if it stays busy, `F2FS_IOC_SHUTDOWN` | the rest of the total limit |
| 9 | `reboot()` system call with its argument | |

: The shutdown sequence {#tbl-init-shutdown}

The total limit is 6 seconds by default (`ro.build.shutdown_timeout`), never more than 10, and 3 for a thermal emergency. A separate thread watches the
whole: if the sequence itself hangs, it prints the state of the blocked tasks and restarts the device by force. In a log, `init: powerctl_shutdown_time_ms:3412:0` gives the
duration and the result of the unmount; anything else than 0 means that `/data` was not unmounted, and that the next boot will run a file system check.

::: tip
A daemon that writes files must handle `SIGTERM` and finish within a second or two. The option `shutdown critical` in its `.rc` is for those that the
sequence itself needs, such as `vold`, not for those that are slow.
:::

## See it on your device {#sec-init-observe}

| Question | Command (as root) |
|:------------------------------------------|:-----------------------------------------------------|
| What did init do, and when? | `dmesg | grep "init:"` |
| Which commands were slow? | `dmesg | grep -E "took [0-9]{3,}ms"` |
| Which commands failed? | `dmesg | grep "and failed"` |
| How long did each stage last? | `getprop | grep ro.boottime.init` |
| Which partitions are verified? | `dmctl list devices`, `dmctl table NAME` |
| Which lines of the fstab were used? | `getprop ro.boot.fstab_suffix`, `cat /vendor/etc/fstab.*` |
| What is pid 1 waiting for? | `getprop | grep init.svc`, `cat /proc/1/stack` |

: Observing init {#tbl-init-observe}

The messages of `init` go to the ring buffer of the kernel, because `logd` does not exist at the beginning, and because it must be possible to read them even if it never does.
On a device that has been running for a long time, they have been overwritten: read them soon after the boot.

::: exercises
1. Run `adb shell su root dmctl table NAME` for `vendor_a` and `vendor-verity`. From the first one, compute where the partition begins inside `super`.
   Verify with `lpdump`.
2. In the log of the kernel, find the first line of each stage of `init`. Which stage is the longest on your device, and on what does it depend?
3. Compare the digests in `/system/etc/selinux/*.sha256` and `/odm/etc/selinux/*.sha256` (or `/vendor`). What happens at the next boot if they differ?
4. Read `ro.init.mnt_ns.count`. If the value is 2, compare `ls /apex` as seen by `vold` and by `system_server` (`nsenter -t PID -m`).
5. Execute `adb reboot`, then read `console-ramoops` after the restart. Find the total duration of the shutdown and the services that did not obey `SIGTERM`.
6. Why does the first stage delete the files of the ramdisk one by one instead of unmounting it?
7. `init` could execute the commands of two independent actions in parallel. Give two reasons why it does not.
:::
