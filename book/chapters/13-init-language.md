# Services, Properties, and Devices {#ch-initrc}

`init` knows how to do very little by itself. What it does on a given device is written in about 160
text files, the `.rc` scripts: which directories exist, which daemons run, with which rights, and in which order. This
chapter describes their language completely, then the two other services that pid 1 and its twin give to the whole
system: the properties, and the files of `/dev`.

## The language {#sec-rc-syntax}

A script contains three kinds of sections. A section begins with `import`, `on`, or `service` and ends at the next one; there is
no block, no loop, no `if`. A line that ends with a backslash continues on the next one; a word that begins with `#` starts a comment.

```{.text include="13-service/opald.rc"}
```

- An **action** (`on TRIGGER`) is a list of *commands*, executed when something happens.
- A **service** is a program, with *options* that describe how to run it. Declaring a service does not start it.
- An **import** adds another file.

```bash
import /system/etc/init/hw/init.${ro.zygote}.rc      # ${property}, or ${property:-default}
```

Inside `init`, each kind is an object: [the figure](#fig-rc-objects) shows the classes to look for when you read the code.

![The main classes of init](figures/ch13-objects.pdf){#fig-rc-objects width=92%}

### Where the scripts are, and in which order {#sec-rc-order}

| Order | Files | Written by |
|---:|:-------------------------------------------------------|:-------------------------------|
| 1 | `/system/etc/init/hw/init.rc`, then its imports: `init.$(zygote).rc`, `init.usb.rc`, `/vendor/etc/init/hw/init.$(hardware).rc` | the platform |
| 2 | `/system/etc/init/*.rc` | each daemon of the platform |
| 3 | `/system_ext/etc/init/*.rc` | the extensions of the platform |
| 4 | `/vendor/etc/init/*.rc` | the chip and board vendors |
| 5 | `/odm/etc/init/*.rc` | the device maker |
| 6 | `/product/etc/init/*.rc` | the product |
| 7 | `/apex/*/etc/*.rc` | the modules, when they are mounted |

: The order of the scripts {#tbl-rc-order}

In each directory, the files are read in alphabetical order. The order matters: for the same trigger, the actions are executed *in the order in which they were
read*, so that a vendor may count on what `init.rc` has just done. All scripts are read before the first command is executed, except those of the
APEXes, which do not exist yet: `init` reads them when it executes `perform_apex_config`.

A daemon carries its own script. In its `Android.bp`, `init_rc: ["opald.rc"]` installs the file next to the program, in the right partition. Before this rule existed, `init.rc` had to know all the
daemons of the system. If two scripts declare the same service, the second one is refused with an error, unless it has the option `override`: this is how a vendor replaces a service of
the platform.

An APEX may contain several versions of a script, `NAME.rc` and `NAME.34rc`, for example: `init` takes the highest number that does not exceed the API level of the system. A module can
thus use a recent option and still start on an older device.

The example `13-init-rc` does the same work as the parser of `init` on a copy of these files, and answers questions that are painful to answer with `grep`:

```console
$ ./pull.sh /tmp/rc
167
$ ./initrc.py /tmp/rc trigger boot | grep "^/" | head -5       # who acts on "boot"?
$ ./initrc.py /tmp/rc services early_hal
keystore2             keystore   early_hal   critical   /system/bin/keystore2
system_suspend        system     early_hal   -          /system/bin/hw/android.system.suspend...
vendor.boot-default   root       early_hal   -          /apex/com.android.hardware.boot/bin/...
...
$ ./initrc.py /tmp/rc waits | head -4                          # what makes init wait?
early-init       init.rc:15  exec_start init_dev_config
early-init       init.rc:15  exec_start apexd-bootstrap
early-init       init.rc:15  perform_apex_config
post-fs          init.rc:521  exec - system system -- /system/bin/vdc checkpoint markBootAttempt
```

## Actions and triggers {#sec-rc-actions}

A [trigger]{.idx key="init!trigger"} is an event, one or more conditions on properties, or both:

| Trigger | Runs |
|:------------------------------------------|:-----------------------------------------------------------|
| `on boot` | when the event `boot` is dequeued |
| `on property:a.b=1` | each time `a.b` is *set* to 1, even if it was already 1 |
| `on property:a.b=*` | each time `a.b` is set, whatever the value |
| `on property:a=1 && property:b=2` | when one of them is set and both are true |
| `on boot && property:ro.debuggable=1` | when `boot` is dequeued, if the condition is true at this moment |

: The forms of a trigger {#tbl-rc-triggers}

One rule surprises everybody once. Conditions on properties alone are not tested before the end of `boot`: during the first stages, `init` queues nothing for them. Then the built-in action
`queue_property_triggers` evaluates them all once, on the current values. This has two consequences. A value that a property had for a moment
before that is never seen. And `on property:ro.x=1` works, even though a read-only property never changes: it runs exactly once, at this point.

The events of the boot are not magic: apart from `early-init`, `init`, `late-init`, and `charger`, which the program queues itself, they are created by the command `trigger` in `init.rc`:

```text
on late-init
    trigger early-fs
    trigger fs                      # mount_all --early
    trigger post-fs
    trigger late-fs                 # mount_all --late: /data
    trigger post-fs-data
    trigger load-bpf-programs
    trigger zygote-start
    trigger firmware_mounts_complete
    trigger early-boot
    trigger boot
```

`trigger` adds an event at the end of a queue; the current action continues. These lines are the skeleton of the whole boot, and [the table](#tbl-rc-stages) puts flesh on them, with the durations of a normal boot of the virtual device.

| Trigger | What happens (platform and vendor) | Date (s) | Lasts |
|:---------------|:---------------------------------------------------------|-----:|------:|
| `early-init` | `ueventd`, `apexd --bootstrap`, cgroups, linker configuration | 1.11 | 0.55 |
| `init` | directories, `sysctl`; `logd`, `lmkd`, `servicemanager` | 1.66 | 0.06 |
| `early-fs` | `vold` | 1.73 | 0.01 |
| `fs` | vendor: `mount_all --early` | 1.73 | 0.02 |
| `post-fs` | rights of `/metadata`; update attempt counted; flags | 1.75 | 0.09 |
| `late-fs` | class `early_hal` (keystore, KeyMint, boot control); `/data` | 1.84 | 0.15 |
| `post-fs-data` | encryption policies, `/data` tree, `apexd`, `odsign`, class path | 1.99 | 1.0 |
| `load-bpf-programs` | network and statistics programs in the kernel | | 0.2 |
| `zygote-start` | `statsd`, `zygote` | 3.20 | 0.01 |
| `boot` | limits, network; classes `hal` then `core` | 3.22 | 0.6 |
| property triggers | all the conditions that are already true | 3.78 | 0.5 |
| `nonencrypted` | classes `main` and `late_start` | 4.32 | 0.1 |

: The stages of the boot and their content {#tbl-rc-stages}

`post-fs-data` deserves its second. It is the moment when the device passes from "read-only system" to "Android with its data": the directories of `/data` are created with their encryption policy (a
policy can only be given to an *empty* directory); the updated APEXes are activated, and their scripts are read; `odsign` checks the compiled code; `derive_classpath` computes the class path of the Java processes.
The Zygote starts before the HALs, because it needs seconds to preload its classes, on a processor that would otherwise wait for the disk.

::: warning
The Zygote starts at `zygote-start`, *before* `boot`. A service or a property that the framework needs must therefore exist at the end of `post-fs-data`. If you prepare a directory in `on boot`, `system_server` will sometimes find it, and sometimes not.
:::

### The commands {#sec-rc-commands}

| Group | Commands |
|:----------------------|:----------------------------------------------------------------------|
| Files | `mkdir` (with `encryption=`), `copy`, `copy_per_line`, `write`, `symlink`, `rm`, `rmdir`, `chmod`, `chown`, `restorecon`, `restorecon_recursive`, `readahead` |
| Mounts | `mount`, `mount_all`, `umount`, `umount_all`, `swapon_all`, `swapoff`, `verity_update_state` |
| Services | `start`, `stop`, `restart`, `enable`, `class_start`, `class_stop`, `class_reset`, `class_restart`, `interface_start`, `interface_stop`, `interface_restart` |
| Programs | `exec` (waits), `exec_background`, `exec_start SERVICE` (waits) |
| Synchronization | `trigger`, `wait FILE [SECONDS]`, `wait_for_prop NAME VALUE` |
| Properties, environment | `setprop`, `export`, `load_exports`, `load_persist_props`, `load_system_props` |
| System | `insmod`, `ifup`, `hostname`, `domainname`, `setrlimit`, `sysclktz`, `loglevel`, `bootchart` |
| Android | `perform_apex_config`, `enter_default_mount_ns`, `installkey`, `init_user0`, `mark_post_data` |

: All the commands of init (Android 17) {#tbl-rc-commands}

There is no shell: no pipe, no redirection, no wildcard. `write FILE TEXT` replaces `echo TEXT > FILE`. If you need more, write a program or a script and start it as a `oneshot` service with its own SELinux domain;
`exec -- /system/bin/sh` is refused, because the policy gives no domain to a shell started by `init`.

A command that fails does not stop the action. It leaves a line in the log, `and failed`, and `init` goes on.

## Services {#sec-rc-services}

```text
service <name> <path> [ <argument> ]*
    <option>
```

| Option | Effect |
|:-------------------------------|:-------------------------------------------------------------|
| `class NAME...` | group started by `class_start`; `default` if absent |
| `disabled` | not started with its class: `start NAME` only |
| `oneshot` | not restarted when it exits |
| `user`, `group`, `capabilities` | identity; root without them: always write them |
| `seclabel CONTEXT` | domain, when it cannot be computed from the label of the program |
| `socket NAME TYPE MODE [USER [GROUP]]` | created in `/dev/socket`, passed to the program |
| `file PATH r|w|rw` | a file opened by init, passed in the same way |
| `interface aidl NAME` | the AIDL service it offers; allows a start on demand |
| `critical [window=MIN] [target=T]` | too many crashes restart the device |
| `updatable` | may be replaced by an APEX: started late if needed |
| `onrestart COMMAND` | executed before each restart |
| `restart_period`, `timeout_period` | minimum time between two starts (5 s); maximum duration |
| `reboot_on_failure TARGET` | restarts the device if it exits with an error |
| `oom_score_adjust N` | from -1000 (never killed) to 1000 |
| `priority`, `ioprio`, `task_profiles` | CPU and I/O priority; cgroups ([32](#ch-memory)) |
| `rlimit`, `memcg.*` | limits |
| `namespace mnt|pid|net`, `enter_namespace` | isolation |
| `shutdown critical`, `gentle_kill` | behavior when the device stops; `SIGTERM` before `SIGKILL` |
| `setenv`, `writepid`, `stdio_to_kmsg`, `keycodes`, `sigstop` | environment, various, debugging |

: The options of a service {#tbl-rc-options}

The [classes]{.idx key="init!classes of services"} are only names, but the platform gives them a meaning: `early_hal` before `/data`, `hal` and `core` at `boot`, `main` and `late_start` afterwards. A HAL that is needed to
mount the data (KeyMint, boot control) belongs to `early_hal`; the others to `hal`.

### How a service is started {#sec-rc-start}

`Service::Start()` checks that the executable exists, computes the domain (the label of the file and the policy give the transition; without any transition,
the start is *refused*, because the program would run with the rights of `init`), creates the sockets, and forks. The child then enters its namespaces, publishes its file descriptors in the
environment, sets its cgroups, limits, groups, user, and capabilities, in this order, and calls `execv()`. The parent writes `init.svc.NAME=running`.

A program receives its socket already created, with an owner, a mode, and a label that it would not have the right to give itself:

```{.c include="13-service/opald.c" snippet="socket"}
```

This is more than a convenience: the socket exists *before* the program runs. A client that connects early waits in the queue of the socket instead of getting an error, and
`opald` does not need the right to create a file in `/dev/socket`.

The label of the socket comes from `file_contexts`, and forgetting it is the first error that a new daemon meets:

```text
init: Could not create socket 'opald': Failed to bind socket 'opald': Permission denied
```

The daemon is started all the same, without its socket. The cause is not the service: `init` may create sockets of any type of *file*, but the default label
of the directory, `socket_device`, is a type of *device*. One line solves the problem, and gives a type that other rules can name: `/dev/socket/opald  u:object_r:opald_socket:s0`.

### How it dies, and comes back {#sec-rc-restart}

When a service exits, `init` receives `SIGCHLD`, kills the rest of its process group, removes its sockets, and decides, as [the figure](#fig-rc-service) shows.

![The life of a service, as seen in `init.svc.NAME`](figures/ch13-service.pdf){#fig-rc-service width=100%}

- The delay is counted from the last *start*: a daemon that has run for an hour is restarted at once; one that crashes immediately is started every 5 seconds.
- A `critical` service that crashes more than 4 times in its window (4 minutes by default), or before the end of the boot, causes a restart of the device, to the bootloader unless `target=` says otherwise. This is done at most
  once in 24 hours, so that a device with a broken daemon does not restart forever.
- A service that comes from an updated module does not condemn the device: `init` sets `sys.init.updatable_crashing`, and `apexd` goes back to the previous version of the modules ([chapter 53](#ch-updates)).
- `onrestart` repairs the consequences. If `servicemanager` dies, all the services registered with it are lost: its script restarts
  `audioserver`, then the classes `main`, `hal`, and `early_hal` with `onrestart class_restart --only-enabled`. In the same way, the death of the Zygote
  restarts `audioserver`, `cameraserver`, `media`, `netd`, and `wificond`.

The example `13-service` installs `opald` in a virtual device and verifies each of these rules.

### Starting on demand {#sec-rc-ondemand}

A HAL that is used once a week should not occupy memory all the time. A service with the options `interface aidl NAME`, `disabled`, and `oneshot` is *lazy*. When a client asks for this name with `waitForService()`, `servicemanager` sets the property `ctl.interface_start` to `aidl/NAME`, `init` starts the service that has declared
it, and the service exits by itself when it has no more clients ([chapter 25](#ch-aidl)).

### Controlling the services by hand {#sec-rc-ctl}

```console
$ adb root
$ adb shell getprop init.svc.surfaceflinger      # state of one service
running
$ adb shell stop opald; adb shell start opald    # one service
$ adb shell stop; adb shell start                # the framework: Zygote, SurfaceFlinger...
$ adb shell setprop ctl.restart vendor.foo-hal
```

`start` is a small program that sets the property `ctl.start`. There is no other interface: every request to `init` is a property, checked by SELinux as `ctl.start$NAME` or `ctl.NAME`.

## The properties {#sec-prop}

A [system property]{.idx} is a name and a value, both strings, visible to all processes, that `init` alone may write. They serve three purposes at once: constants of the build
(`ro.product.model`), settings that survive a restart (`persist.*`), and signals between processes (`sys.boot_completed`).

| Prefix | Behavior |
|:-----------------|:---------------------------------------------------------------------|
| `ro.` | written once; any later write is refused |
| `persist.` | also saved in `/data/property/persistent_properties` |
| `next_boot.x` | saved now; at the next boot, the value is given to `x` |
| `ctl.` | not stored: a command for `init` |
| `init.svc.` | state of the services, written by `init` |
| `sys.powerctl` | stops or restarts the device |
| `ro.boot.` | came from the bootloader |
| `debug.`, `log.tag.` | the user `shell` may change them |

: The prefixes that have a meaning {#tbl-prop-prefixes}

A name may contain letters, digits, and `.`, `-`, `@`, `:`, `_`. A value has at most 91 bytes, except for `ro.*`, which may be longer. The old limit of 32 characters for names disappeared with Android 8.

### Shared memory, without a lock {#sec-prop-memory}

Reading a property must be extremely cheap: `libc` reads some at the start of each process, and `liblog` for each message. There is therefore no message and no system call. `init` creates in `/dev/__properties__` one file of 128 KB per SELinux
*type* of property (about 400 of them), and each process maps those it may read. SELinux then protects each file as it protects any file: a process that may not read the type `bluetooth_prop` cannot map its area.

```{.stack caption="One area: a file of /dev/__properties__" #fig-prop-area}
Header, 128 bytes [blue]: bytes used | serial | magic `PROP` | version
Dirty backup, 92 bytes [yellow]: previous value of the property being changed
Nodes of the trie [green]: length, prop, left, right, children | name
prop_info records [violet]: serial | value, 92 bytes | full name
Long values [gray]: text of the `ro.` values longer than 91 bytes
```

Inside an area, the names form a tree with one level for each word between two dots; the words of the same level form a binary tree ([figure](#fig-prop-trie)). Links are offsets, not pointers, because each process maps the file at a different address.

![The trie of a property area: solid links go down one word, dashed links stay at the same level](figures/ch13-trie.pdf){#fig-prop-trie width=70%}

The interesting part is how a process may read a value while `init` is changing it, without a lock. Each property has a *serial*, whose lowest bit means "being written":

1. `init` copies the old value to the backup zone, then sets the low bit of the serial;
2. it writes the new value, then stores a new even serial, and wakes up the waiting processes with a futex;
3. a reader takes the serial, copies the value (or the backup if the bit is set), and takes the serial again; if it has changed, it starts again.

The reader never waits for the writer. If `init` were stopped in the middle of a change, the readers would still work, with the old value. The upper byte of the serial holds the length. All of this is visible with `propdump`, a reader without libc:

```{.c include="13-properties/propdump.c" snippet="walk"}
```

```console
# ./propdump /dev/__properties__/u:object_r:build_prop:s0
...
ro.system_ext.build.version.release_or_codename serial 0x02000000 [17]
ro.system_ext.build.fingerprint              serial 0x32010000 long [generic/aosp_cf_x86_64...]
u:object_r:build_prop:s0: 83 properties, 13780 of 130944 bytes used, serial 0
```

In the first line, `02` is the length of `17`. In the second one, the flag `0x00010000` says that the value is long: the record only contains a message for old programs and the position of the real text.

An area is never cleaned: a property cannot be deleted, and the memory of an area is finite. A program that creates properties with a different name each time (a pid, a date) will eventually fill its area, and nobody will be able to add a property of this type until the next boot.

### Writing: a request to init {#sec-prop-set}

```{.seq caption="setprop, from the call to the trigger" #fig-prop-set}
participants: Program, libc, Property thread, Main thread
Program -> libc: __system_property_set()
libc -> Property thread: name, value (socket)
Property thread: SO_PEERCRED, SO_PEERSEC
Property thread: SELinux: may this domain set this type?
Property thread: legal name, type of the value
Property thread: writes the shared memory, futex
Property thread -> Main thread: only if a trigger may match
Property thread --> libc: status
Main thread: queues the actions "on property:"
```

The check uses the identity given by the kernel, not by the client. The file `property_contexts` associates each name with a type, and optionally with the kind of its value; `init` refuses `true` for a property declared as `int`:

```text
# property_contexts: name or prefix, SELinux type, exact match, kind of value
ro.opal.                       u:object_r:opal_config_prop:s0
persist.opal.led_mode          u:object_r:opal_prop:s0   exact enum off on auto
```

A property without a specific line falls into `default_prop`, that most domains may not even read. A program that sees an empty value should therefore suspect SELinux: `getprop` does not print any error.

::: tip
In new code, do not call `property_get("opal.led_mode")` with a string in each program. Describe the property once in a `.sysprop` file; the build generates typed functions in Java, C++, and Rust, and an owner and a scope for each property. `Public`
ones form an interface between partitions, with the same promise of stability as an API [@android-sysprop].
:::

### Waiting for a change {#sec-prop-wait}

A script that writes `while [ "$(getprop x)" != 1 ]; do sleep 1; done` wastes both time and battery. `libc` offers `__system_property_wait()`, a futex on the serial, and `__system_property_read_callback()`, which has no limit of size:

```{.c include="13-properties/propwatch.c" snippet="visit"}
```

Without a name, the function waits for the change of *any* property, and a program can watch the life of the whole system:

```console
$ adb shell /data/local/tmp/propwatch 10
watching 715 properties
   1.002  debug.aa.one = [hello]  serial 0x05000000
   1.312  debug.aa.one = [world]  serial 0x05000002
```

`watching 715 properties`, whereas root sees 1,180: the user `shell` may not map the other areas.

::: {.history title="From the 2014 course"}
The course showed a single shared area of 128 KB for all the properties, readable by all processes, and rights decided by a table of user ids compiled into `init`. Both disappeared in Android 8: one area per type, and SELinux for reading as well as for writing.
:::

## `/dev`: ueventd {#sec-ueventd}

On most Linux systems, `devtmpfs` creates the files of `/dev`, and `udevd` adjusts them. Android mounts an ordinary, empty `tmpfs` instead: no device file exists until `ueventd` has decided its owner, its mode, and its label. This is a policy: a device that nobody has described belongs to root with the mode 0600.

`ueventd` is the same executable as `init`. It listens to the [uevents]{.idx key="uevent"} that the kernel sends through a netlink socket. The example `13-uevents` does the same:

```{.c include="13-uevents/uevents.c" snippet="open"}
```

```console
# ./uevents 30         # then: losetup -f file.img
add     block      loop75         /devices/virtual/block/loop75
change  block      loop75         /devices/virtual/block/loop75
```

**Cold boot.** Many devices appeared before `ueventd`. It therefore walks through `/sys/devices`, `/sys/class`, and `/sys/block`, and writes `add` in each file `uevent`, which makes the kernel send the event again. Several processes share the work. `init` waits for the end of this phase, the property `ro.cold_boot_done`, before
the trigger `init`: from then on, a script may count on `/dev`.

**Rights.** They come from `ueventd.rc` files, read in the same order of partitions as those of `init`:

```text
# device            mode   user    group
/dev/opal0          0660   system  system
/dev/video*         0660   system  camera

# file in /sys                              attribute    mode   user    group
/sys/devices/platform/opal/leds/*           brightness   0664   system  system

subsystem opal
    devname uevent_devpath
    dirname /dev/opal

firmware_directories /vendor/firmware/ /odm/firmware/
parallel_restorecon enabled
```

**Names.** Block devices get, besides `/dev/block/sda1`, a link `/dev/block/by-name/NAME` if they are on the controller that the bootloader has designated (`androidboot.boot_devices`): a partition named `system` on a USB stick must not replace the real one.

**Firmware.** When a driver asks for a firmware that the kernel does not find itself, `ueventd` looks for it in the directories of the list and copies it through `/sys/class/firmware`. A request that arrives before `/vendor` is mounted is repeated as long as `/dev/.booting` exists.

**Modules.** With `modalias_handling enabled`, `ueventd` loads the module that matches a new device, which is necessary for USB peripherals.

After the cold boot, `ueventd` stays, to handle USB, SD cards, and the new device-mapper devices. A wrong mode in `ueventd.rc` gives `Permission denied` in a HAL although SELinux says nothing: look at `ls -lZ /dev/opal0` before anything else.

## Finding errors {#sec-rc-debug}

| Symptom | Check |
|:-------------------------------------------|:--------------------------------------------------|
| The service does not exist | `dmesg | grep opald`: parse error; wrong partition; not in the build (`init_rc`) |
| `init.svc.opald` is empty | its class was not started, or it is `disabled` |
| `File ... has incorrect label or no domain transition` | `file_contexts`, `init_daemon_domain()` ([49](#ch-selinux)) |
| `restarting` forever | the program exits: `logcat`, tombstones, or `stdio_to_kmsg` |
| The action does not run | condition never true after `boot`; event already passed |
| `mkdir` or `chown` fails for a vendor script | `vendor_init` has no right: use a vendor directory |
| The property stays empty | type of the property, `avc: denied` for `set` |

: The usual errors in `.rc` scripts {#tbl-rc-errors}

Two tools save a complete rebuild. `host_init_verifier`, which the build runs automatically, checks the syntax, the names of the users, and the commands allowed for vendors, on the development machine. And on the device, after `adb remount`, a script can be replaced
with `adb push`, and tested with a restart: `init` reads it again only at boot. To debug the first instructions of a daemon, set `ctl.sigstop_on=opald`: `init` then starts it stopped, ready for a debugger.

::: exercises
1. With `13-init-rc`, list the services that run as root on your device. For three of them, find why in their sources.
2. List all the commands that make `init` wait before `zygote-start`. Which of them could be moved after the end of the boot?
3. Write a `oneshot` service that writes the temperature of the battery to a property each time `sys.boot_completed` becomes 1. Which three SELinux rules does it need in a `user` build?
4. Run `propwatch 20` during the start of an application, then while you turn Wi-Fi off and on. Which properties serve as signals?
5. Use `propdump` on `u:object_r:vendor_default_prop:s0` before and after `setprop` (as root). Which fields of the record have changed? Which one of the header?
6. Remove `oneshot` from a service that ends normally. What do you observe in `init.svc.*` and in `dmesg`, and with which period?
7. `on property:sys.usb.config=adb` runs again when the same value is set again. Give a case where this is useful, and one where it is dangerous.
8. Plug in a USB device (or run `losetup`) while `uevents` runs. Find in `ueventd.rc` the line that gives its mode to the new file.
:::
