# Native Daemons and Tools {#ch-daemons}

Under `system_server` and the applications, about ninety native processes work without a window and almost without documentation. Which ones are they, who starts
them, with what rights, and how does one speak to them? This chapter draws the map, then opens three daemons that every developer uses without seeing them, `logd`,
`tombstoned`, and `statsd`, and ends with the commands of the shell.

## What a daemon is {#sec-daemons-anatomy}

On Android a [daemon]{.idx key="Daemon"} is a *service* in the sense of `init`: a program that a `.rc` file declares ([chapter 19](#ch-initrc)). No daemon puts itself in the
background, and none writes a PID file: `init` starts it, watches it, and starts it again. The declaration of `tombstoned` is complete in eight lines:

```rc
service tombstoned /system/bin/tombstoned
    user tombstoned
    group system

    socket tombstoned_crash seqpacket 0666 system system
    socket tombstoned_intercept seqpacket 0666 system system
    socket tombstoned_java_trace seqpacket 0666 system system
    task_profiles ServiceCapacityLow
```

`init` creates the sockets before the program starts, and the program finds their numbers in its environment (`android_get_control_socket()`). A client can thus connect before
the daemon is ready, and the daemon never needs the right to create a file in `/dev/socket`.

Three facts describe a daemon better than its name: its *user*, its *SELinux domain*, and its *door*, socket or Binder. The script `daemons.sh` of `examples/17-daemons` collects
them from the properties `init.svc.*`, the `.rc` files, and `/proc`:

```console
$ ./daemons.sh '^(logd|lmkd|netd|vold|statsd|tombstoned)$'
SERVICE  PID  USER    DOMAIN  CLASS    SOCKETS                 FILE
logd     421  logd    logd    default  logd,logdr,logdw        /system/etc/init/logd.rc
lmkd     426  lmkd    lmkd    core     lmkd                    /system/etc/init/lmkd.rc
vold     431  root    vold    core     -                       /system/etc/init/vold.rc
netd     625  root    netd    main     dnsproxyd,mdns,fwmarkd  /system/etc/init/netd.rc
statsd   626  statsd  statsd  main     statsdw                 /apex/com.android.os.stat...
...
```

On our device, 90 services run out of 186 that are declared. The others are started once, or on request. Three numbers show how the system has changed:

- **53 belong to the vendor**, and about fifty of them are HALs. The code for the hardware used to be a library in the process of a daemon; it now has processes of its own ([chapter 26](#ch-hal)).
- **50 come from an APEX**, not directly from a partition. 45 of these are in APEXes of the vendor.
- **13 are `root`**, and SELinux gives each of them only the access that its rules describe. The others have a user of their own, such as `lmkd` or `statsd`,
  or share `nobody` (18) and `system` (17).

![The families of native processes. Solid arrows: requests. Dashed arrows: records](figures/ch17-map.pdf){#fig-daemons-map width=92%}

## The map {#sec-daemons-map}

The table gives the daemons of the system image. The HALs are in [chapter 26](#ch-hal), and the services of Java in [chapter 36](#ch-catalog).

| Daemon | User | Role | Door |
|:-------------------|:-----------|:--------------------------------------------------|:----------------------------|
| `init`, `ueventd` | root | start of the services; nodes of `/dev` | socket `property_service` |
| `servicemanager` | system | names of the Binder services | Binder, handle 0 |
| `apexd` | root | verifies and mounts the APEXes | Binder `apexservice` |
| `logd` | logd | the logs | 3 sockets |
| `prng_seeder` | own user | random numbers for the start of BoringSSL | socket |
| `lmkd` | lmkd | kills processes when memory is short | socket `lmkd` |
| `vold` | root | volumes, encryption keys of files | Binder `vold` |
| `netd` | root | routes, firewall, DNS proxy, bandwidth | Binder `netd`, sockets |
| `installd` | root | directories and files of the packages | Binder `installd` |
| `artd` | artd | compilation of the applications | Binder `artd`, on request |
| `keystore2` | keystore | keys of the applications | Binder, AIDL |
| `gatekeeperd` | system | verification of PIN and password | Binder |
| `credstore` | own user | identity documents | Binder |
| `zygote` | root | creates the Java processes | socket `zygote` |
| `surfaceflinger` | system | composition of the screen | Binder |
| `gpuservice` | own user | statistics and choice of GPU drivers | Binder `gpu` |
| `audioserver` | audioserver | mixing and routing of sound | Binder `media.audio_*` |
| `cameraserver` | cameraserver | access to the cameras | Binder `media.camera` |
| `mediaserver` | media | playback and recording | Binder `media.player` |
| `mediaextractor` | mediaex | reads the containers (MP4...), isolated | Binder |
| `media.swcodec` | mediacodec | software codecs, isolated | Binder |
| `system_suspend` | system | puts the device to sleep, wakelocks | AIDL HAL |
| `statsd` | statsd | metrics | socket, Binder |
| `traced`, `traced_probes` | nobody | Perfetto traces | 2 sockets |
| `tombstoned` | tombstoned | files of the crashes | 3 sockets |
| `incidentd` | incidentd | structured bug reports | Binder |
| `storaged` | root | health and use of the storage | Binder |
| `update_engine` | root | A/B updates | Binder |
| `virtualizationservice` | system | virtual machines | Binder |
| `adbd` | shell | the device side of `adb` | USB, TCP, vsock |

: The main native daemons of Android 17 {#tbl-daemons-map}

The isolation of the media deserves a comment. In 2014, a single `mediaserver` read the files, decoded them, and accessed the camera and the audio hardware. In 2015, flaws in the reading of MP4 files, published
as *Stagefright*, gave an attacker all these rights at once. The process was then divided: the parser of files has neither the network, nor the camera, nor the right to open a file by itself
([chapter 42](#ch-media)). Look at a daemon as a set of rights, and the list becomes logical.

Some names in the list of processes are not declared daemons. A name between brackets, such as `[kswapd0]`, is a thread of the kernel: 237 of the 407 lines
of `ps -A` when we counted. The names with dots are applications.

::: {.history title="From the 2014 course"}
The course presented `servicemanager`, `vold`, `netd`, `rild`, `installd`, `keystore`, `debuggerd`, and `adbd`, and their commands on text sockets. All of these functions still exist, but their form has changed:
`vold`, `netd`, and `installd` speak Binder; `keystore` was written again in Rust as `keystore2`; `debuggerd` is not a daemon any more, only a command; `rild` belongs to the vendor
and implements AIDL interfaces ([chapter 45](#ch-telephony)). The example of the course for a new service, a line in `init.goldfish.rc`, is replaced by a file of its own in
`/vendor/etc/init` or in an APEX. The command `rawbu`, a raw backup of `/data`, has disappeared, and encryption would have made it useless.
:::

### From an unknown process to its source {#sec-daemons-investigate}

The table will be old one day. The method will not. You find `storaged` in the list of processes, and you want to know what it is:

```console
$ adb shell su root sh                                  # then, on the device
# cat /proc/779/attr/current                            # the domain, thus the policy file
u:r:storaged:s0
# grep -l storaged /system/etc/init/*.rc                # the declaration
/system/etc/init/storaged.rc
# grep Cap /proc/779/status                             # the real power of this root
CapEff:  0000000000000004
CapBnd:  0000000000000004
# ls -l /proc/779/fd                                    # what it holds open
3 -> /dev/binderfs/binder
4 -> /sys/kernel/tracing/trace_marker
# service list | grep storaged                          # its doors
storaged: [android.os.IStoraged]
storaged_pri: [android.os.storaged.IStoragedPrivate]
```

The user is `root`, but the only capability is `CAP_DAC_READ_SEARCH` (bit 2): this process can read every file that SELinux permits, and nothing more. It cannot change a file that belongs to somebody else, load a module, or kill a
process. The line `capabilities DAC_READ_SEARCH` of the `.rc` file is the reason, and it is good practice for each daemon that you write.

Three commands complete the answer. `dumpsys --pid NAME` gives the process behind a Binder service. `dumpsys NAME` often says what the service does. In the sources, the name of the interface leads to its `.aidl` file, and the name of the
program leads to its module: `grep -rn 'name: "storaged"' --include=Android.bp system/`. The answer is `system/core/storaged`, and its code shows what it measures: the bytes that each application reads and writes, and the wear that the flash memory reports.

## logd: where the messages go {#sec-daemons-logd}

A log on Android is not a file. [`logd`]{.idx key="logd"} keeps the messages in memory, in circular buffers, and gives them to those who have the right to read them.

![The entries and the exits of `logd`](figures/ch17-logd.pdf){#fig-daemons-logd width=80%}

`liblog` sends each message in one datagram to the socket `/dev/socket/logdw`. The protocol is small enough to do without the library:

```{.c include="17-daemons/logmini.c" snippet="write"}
```

```{.c include="17-daemons/logmini.c" snippet="send"}
```

```console
$ adb shell /data/local/tmp/logmini write mini "hello from a socket"
$ adb shell logcat -d -s mini
12-24 16:35:02.871  7120  7120 I mini    : hello from a socket
```

What this code does not contain is as important:

- **No identity.** The kernel adds the PID and the UID to the datagram (`SO_PASSCRED`): a process cannot sign with the name of another one.
- **No answer.** The socket is not blocking, except for the buffer `security`. If `logd` is late, `write()` fails with `EAGAIN`, and `liblog` counts the message as lost, then reports the number in the event `liblog`. A program never waits for its log,
  and a log is never a proof that something did *not* happen.
- **No filter.** `Log.isLoggable()` and the properties `log.tag.TAG` act before, in the process that writes.

To read, a client opens `logdr`, sends one line of text such as `stream lids=0,3 tail=100`, and receives one structure `logger_entry` per message, followed by the text. An application receives only its own messages; the
group `log`, which the shell has, sees everything. The third socket, `logd`, receives commands: size, statistics, erasure.

```console
$ adb shell logcat -g
main: ring buffer is 256 KiB (64 KiB consumed, 40 KiB readable), max entry is 5120 B, ...
...
$ adb shell logcat -S
size/num main               system             crash              kernel
Total    29833879/156137    19343357/138733    1132247/447        118307160/1918821
Now      41759/268          19824/83           2109/3             1511/11
...
Chattiest UIDs in main log buffer:                           Size
UID   PACKAGE                                               BYTES
10084 com.android.launcher3                                  7509
1000  system                                                 6866
```

The buffers are compressed since Android 12: *consumed* is the memory, *readable* is the text. Before this, `logd` deleted the messages of the noisiest programs and wrote `chatty` in their place; the file
`README.compression.md` of its sources tells why this was abandoned. A longer text than 4068 bytes is cut.

Two inputs do not come from programs. `logd` reads the log of the kernel and puts it in the buffer `kernel`; and it is the
*audit daemon* of the system: the SELinux denials arrive by netlink and appear as lines `avc: denied` ([chapter 49](#ch-selinux)). A service `logd-auditctl` limits them to five per second after the boot, so that some denials are missing from a noisy log:

```
W audit   : audit_lost=2055 audit_rate_limit=5 audit_backlog_limit=64
```

`liblog` also writes each message to `/dev/pmsg0`. If the kernel reserves a memory zone that survives a restart (pstore, with the driver `ramoops`), `logcat -L` shows the last messages before the crash of the *whole system*. After a cold start the zone is empty: this is the case of our virtual
device, which reserves 2 MB, but where `logcat -L` answers *"No such file or directory"*. On a product, `logcatd` writes the logs on the storage when `logd.logpersistd` contains its name; think of the wear of the flash memory, and of the private data that a log may contain.

::: warning
A daemon started by `init` has its `stdout` connected to `/dev/null`. A `printf()` in a service disappears. Use `liblog`, or start the program through `/system/bin/logwrapper`,
which copies its output into the log.
:::

## tombstoned: when a process dies {#sec-daemons-tombstoned}

[Chapter 22](#ch-bionic) shows how a crash becomes a list of calls. Two processes share the rest of the work:

```{.seq caption="The death of a native process" #fig-daemons-crash}
participants: program, crash_dump64, tombstoned, system_server
program: SIGSEGV: handler of the linker
program -> crash_dump64: fork and exec
crash_dump64 -> tombstoned: request for this PID
tombstoned --> crash_dump64: file descriptor
crash_dump64 -> program: ptrace, read registers and memory
crash_dump64: write the text and the protobuf
crash_dump64 -> system_server: "PID has crashed"
crash_dump64 -> tombstoned: done
tombstoned: rename to tombstone_NN
program: receives the signal again, and dies
```

Why so many? `crash_dump64` is a child of the dying program, with the same user and the same domain: it needs no privilege to attach to it, but for the same reason it has no right to write into `/data/tombstones`.
[`tombstoned`]{.idx key="tombstoned"} has this right and *lends* an open file. It also makes the dumps wait for each other, and keeps the number of files under a limit (32, or the property `tombstoned.max_tombstone_count`).
The message to `system_server` produces the dialog *"has stopped"* and the entry in the DropBox.

The command `debuggerd` uses the same path without killing anybody. It is the quickest answer to "what is this daemon doing?":

```console
$ adb shell su root debuggerd -b $(adb shell pidof lmkd)
"lmkd" sysTid=426
    #00 pc 000000000005d79a  /apex/.../bionic/libc.so (__epoll_pwait+10)
    #01 pc 000000000000c353  /system/bin/lmkd (mainloop()+1011)
    #02 pc 0000000000010ae1  /system/bin/lmkd (main+833)
...
```

::: warning
Do not try this on `tombstoned` itself. It would have to answer the request that concerns it; its source chooses to avoid the deadlock: *"Don't try to connect to ourselves if we crash"*. The signal of `debuggerd` makes it
exit with status 1, and `init` starts a new one. We made this mistake while we were writing this section.
:::

## statsd: numbers instead of texts {#sec-daemons-statsd}

A log is for a person. To know how many times the screen was switched on in a fleet of ten thousand devices, one needs numbers. [`statsd`]{.idx key="statsd"} receives *atoms*, small structures with a
number and typed fields, defined in `frameworks/proto_logging`. There are two kinds:

- a **pushed** atom arrives by the socket `statsdw`, when an event happens: a process has started, a wakelock is taken;
- a **pulled** atom is requested by `statsd` when it needs it: the memory of a process, the temperature.

```console
$ adb shell cmd stats pull-source 10021
{ uid(-1) ... (10021)0x10000->3[I] 0x20000->skin[S] 0x30000->301[I] 0x40000->0[I]  }
{ uid(-1) ... (10021)0x10000->2[I] 0x20000->battery[S] 0x30000->302[I] 0x40000->0[I]  }
Pull from 10021: Received 2 elements
```

The atom 10021 is a temperature: the sensor `skin`, 30.1 degrees. `statsd` does not keep all of this. A *configuration*, sent by an application that has the permission, says which atoms to count, by which field, and for how long; without a configuration, atoms are received and forgotten. This is the case
of our device:

```console
$ adb shell dumpsys stats --metadata
0 Active Configs
Atom 10->(total count)3208, (error count)0, (drop count)0, (skip count)3208 (peak rate)80
Atom 27->(total count)2334, (error count)0, (drop count)0, (skip count)2334 (peak rate)17
```

A manufacturer adds its own atoms with numbers above 100,000, and sends them with `libstatslog`, which a tool generates from the definition. [Chapter 62](#ch-tracing) compares `statsd` with Perfetto, whose
`traced` receives a detailed trace during a few seconds instead of a few numbers during months.

## The shell and its commands {#sec-daemons-tools}

`adb shell` starts `/system/bin/sh`, which is [mksh]{.idx} (MirBSD Korn Shell, R59 here), not bash: there is no `[[ x =~ y ]]`, and its start file is `/system/etc/mkshrc`; but arrays, `$(...)`, and functions work. The commands come from
[toybox]{.idx}, a single program that chooses its function from the name with which it is called:

```console
$ adb shell ls -l /system/bin/grep
lrwxr-xr-x 1 root shell 6 2009-01-01 00:00 /system/bin/grep -> toybox
$ adb shell toybox --version
toybox 0.8.14-android
```

On our device 189 names of `/system/bin`, among 461 files, are links to it. BusyBox has the same architecture, and the difference is elsewhere:

| | toybox | BusyBox | toolbox |
|:---------------------|:--------------------------|:--------------------------|:--------------------------|
| License | 0BSD | GPL version 2 | BSD |
| In Android | since version 6.0 | never | since version 1.0 |
| Commands here | 210 | add it yourself | 5: `getevent`, `getprop`, `setprop`, `start`, `stop` |
| `sh`, `awk` | no: `mksh` and `one-true-awk` | yes | no |
| Specific to Android | `-Z` of `ls`, `ps`, `id` for SELinux; `log` | no | properties, input events |

: Three programs with many names {#tbl-daemons-toybox}

What is missing surprises the person who comes from a distribution: there is no `less`, `wget`, `curl`, `ssh`, `telnet`, `python`, or `perl`. What is there can surprise too: `strace`, `tcpdump`, `perfetto`, `simpleperf`, `sqlite3`, `iptables`, `ip`,
`bc`, `vi`, `nc`, `watch`; some of these exist only in `userdebug` images. In the basic expressions of `grep`, `\|` is not supported: write `grep -E 'a|b'`. The vendor has a copy of its own, `/vendor/bin/toybox_vendor`, because a script of the vendor must not
depend on the system image.

The commands that control the framework are of another kind:

```console
$ adb shell cat /system/bin/am
#!/system/bin/sh

if [ "$1" != "instrument" ] ; then
    cmd activity "$@"
else
    ...
    export CLASSPATH=$base/framework/am.jar
    exec app_process $base/bin com.android.commands.am.Am "$@"
fi
```

`am`, `pm`, `wm`, `settings`, and `input` are such scripts. [`cmd`]{.idx key="cmd (command)"} is a small native program: it finds the Binder service `activity`, and sends to it the arguments and its three descriptors in a transaction (`SHELL_COMMAND_TRANSACTION`).
The *service* analyzes the arguments and writes the result. The older way, `app_process`, starts a complete Java virtual machine for the command. The difference is easy to measure:

```console
$ adb shell time cmd activity get-current-user
    0m00.01s real     0m00.00s user     0m00.00s system
$ adb shell time svc
    0m01.40s real     0m00.11s user     0m00.42s system
```

Every service can offer such commands: `cmd -l` gives the names, and `cmd NAME help` the syntax. [Chapter 37](#ch-new-service) adds them to a new service.

### Your own native program {#sec-daemons-own}

There are four ways to execute a native program, and they do not give the same rights:

| How | User | SELinux domain | For what |
|:-------------------------------------|:-----------------|:----------------------|:-----------------------------|
| service in a `.rc` file | as declared | yours, required | a daemon of the product |
| `adb shell`, in `/data/local/tmp` | `shell` | `shell` | tests |
| `su root`, `userdebug` only | `root` | `su`, no restriction | development |
| `Runtime.exec()` of an application | the application | the application | a tool in an APK |

: Four ways to execute a program {#tbl-daemons-run}

For the last way, an application whose target is API level 29 or higher cannot execute a file that it wrote in its own directory: a rule of the SELinux policy forbids it (`app_neverallows.te`), since nobody should execute what can be modified. The
program must be in the APK, under a name such as `lib/arm64-v8a/libmytool.so`, and be extracted at the installation (`android:extractNativeLibs="true"`). The system then places it in a directory that the application can read but not modify.

A last advice for a new daemon: ask first if it should run all the time. `artd`, `gsid`, or `lpdumpd` do not exist until somebody calls them: `init` starts them when a client requests their Binder interface, and they exit a few seconds after the last one leaves
([chapter 25](#ch-aidl)). A process that does not exist uses no memory, and offers no door.

::: exercises
1. With `daemons.sh`, list the services that run as `root`. For three of them, find in the `.rc` file or the source why a specific user is not enough.
2. Fill a buffer: write 20,000 messages in a loop with `logmini` or `log`, then compare `logcat -g`, `logcat -S`, and the number of messages that you can read. How many did you lose, and where?
3. Read the log without `logcat`: use `logmini read`, then compare its output with `logcat -d -b main`. What does an application see if it does the same?
4. Take a native process of your choice and find what its threads wait for with `debuggerd -b`. Compare with `/proc/PID/task/*/wchan`.
5. Write a `.rc` file for a program that prints with `printf()`, first without, then with `logwrapper`. Where does the text appear?
6. For the commands `pm`, `svc`, `input`, `dumpsys`, and `screencap`, say which are scripts, which use `cmd`, and which start a virtual machine.
7. `logd` must never write to the log with `liblog`. Why? What does it use?
:::
