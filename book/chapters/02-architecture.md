# The Architecture of Android {#ch-arch}

A diagram of layers says what Android is made of. It does not say what runs, who owns each file, or
which processes a touch of the finger crosses. This chapter answers these three questions on the
running device: the processes, the partitions and their owners, the three frontiers that let each
owner update its part alone, and then two complete journeys, that of a touch and that of a network
connection, with the name of every process, socket, and source file on the way.

## The layers, with their processes {#sec-arch-layers}

[Figure](#fig-arch-layers) is the usual diagram, but each box contains things that you can find with `ps`, `ls`,
or `service list`.

```{.stack caption="The layers of Android and what represents them on the device" #fig-arch-layers}
Applications [violet]: `com.android.settings` | `com.android.launcher3` | `com.android.systemui` | Your application
-- classes of the SDK, Binder --
Framework [blue]: `system_server`: activities, windows, packages, power... *3 | `com.android.phone`
-- Binder, JNI --
Runtime and libraries [green]: `app_process64` + ART | `libbinder`, `libhwui`, `libgui` | Bionic, `linker64`
-- Binder, UNIX sockets --
Native services [green]: `surfaceflinger` | `audioserver`, `cameraserver` | `netd`, `vold`, `keystore2`
-- stable AIDL (VINTF) --
Services of the vendor [orange]: `composer3-service` | `audio.service` | `keymint-service` | `rild`
-- system calls, /dev, sysfs --
Kernel [gray]: Generic Kernel Image: Binder, dma-buf, input, network *2 | Modules of the vendor
```

The layers are not a hierarchy of calls. An application talks directly to `surfaceflinger` for its images, to
`netd` for its connections, and to the kernel for everything else. `system_server` *decides*
(which window has the focus, which network an application may use, which process must die) and stays out of
the paths where the data flows. Keep this rule in mind: **the control goes through the framework, the data does not**.
Audio samples, video frames, and packets that crossed a Java process would cost too much memory bandwidth and
too many context switches.

Three ideas distinguish this architecture from that of a GNU/Linux system.

1. **Everything is a service reached by [Binder]{.idx}**, the inter-process communication of the kernel
   ([chapter 24](#ch-binder)). A library function of the SDK, such as `getSystemService()`, returns a
   *proxy*: its methods are executed in another process, which knows the identity of the caller and
   checks its permission.
2. **An application is a user.** At installation, each one receives a Linux user ID; its files and
   its processes are separated from the others by the kernel, before any check by the framework.
3. **Processes are disposable.** The framework may kill the process of an application at any
   moment and create it again later. Applications save their state, or lose it.

## A tour of the running device {#sec-arch-tour}

Thirty minutes after its boot, the device of this book has 395 lines in `ps`: 241 threads of the
kernel and about 150 processes. All of them descend from two parents.

![Who creates whom](figures/ch02-processes.pdf){#fig-arch-processes width=80%}

`init` starts the native programs that are described in its scripts ([chapter 19](#ch-initrc)). `zygote` creates all
processes that execute Java or Kotlin code, by `fork()`, from an image where the runtime and the common classes
are already loaded ([chapter 29](#ch-zygote)). That is why 50 processes share the same
executable, `/system/bin/app_process64`: their name in `ps` is only a string that they write after
the fork.

```console
$ adb shell su root ps -A -o PID,PPID,USER,LABEL,NAME
  PID  PPID USER         LABEL                          NAME
    1     0 root         u:r:init:s0                    init
  122     1 root         u:r:ueventd:s0                 ueventd
  427     1 system       u:r:servicemanager:s0          servicemanager
  625     1 root         u:r:netd:s0                    netd
  627     1 root         u:r:zygote:s0                  zygote64
  659     1 system       u:r:hal_graphics_composer_default:s0 android.hardware.gr...
  714     1 system       u:r:surfaceflinger:s0          surfaceflinger
  782     1 mediacodec   u:r:mediaswcodec:s0            media.swcodec
  885   627 system       u:r:system_server:s0           system_server
 2782   627 u0_a89       u:r:platform_app:s0:c512,c768  com.android.systemui
 3062   627 u0_a84       u:r:priv_app:s0:c512,c768      com.android.launcher3
...
```

The third and the fourth columns are the two identities of a process: its Linux user, and its [SELinux
domain]{.idx key="SELinux!domain"}, the second identity, which a process cannot change by itself. More
than 110 different domains are in use at this moment. `u0_a89` means "application number 89 of user 0" (user ID 10089).

| Process | Role | Chapter |
|:----------------------------|:--------------------------------------------------------------|:------------------|
| `init`, `ueventd` | Start and supervise; create the files of `/dev` | [18](#ch-init) |
| `servicemanager` | The directory of Binder services: name to reference | [25](#ch-aidl) |
| `logd`, `tombstoned`, `statsd` | Logs, reports of crashes, metrics | [23](#ch-daemons) |
| `lmkd` | Kills processes when the memory is short | [32](#ch-memory) |
| `vold`, `apexd` | Volumes and encryption; modules | [47](#ch-storage) |
| `keystore2` | Keys of the applications, with the help of the secure hardware | [51](#ch-keys) |
| `netd` | Routes, firewall, DNS resolver | [44](#ch-connectivity) |
| `surfaceflinger` | Composes the windows on the screens | [40](#ch-graphics) |
| `audioserver`, `cameraserver` | Mix the sound; share the cameras | [41](#ch-audio) |
| `media.swcodec`, `media.extractor` | Decode and parse media, in small sandboxes | [42](#ch-media) |
| `android.hardware.*` | HALs: the code of the vendor | [26](#ch-hal) |
| `zygote64` | Parent of all processes with a runtime | [29](#ch-zygote) |
| `system_server` | The framework: 236 services in one process | [30](#ch-system-server) |
| `com.android.systemui` | Status bar, notifications, lock screen | [34](#ch-windows) |
| `update_engine` | Writes the updates in the other slot | [53](#ch-updates) |

: The main processes {#tbl-arch-processes}

`system_server` deserves its reputation of giant: 276 threads and 440 MB of resident memory (shared pages included). The command
`service list` shows 367 services on this device; `dumpsys --pid NAME` tells which process
publishes each one, and 236 answers are the pid of `system_server`. The other services belong to the native daemons, to
the HALs (91 names begin with `android.hardware`), and to a few applications such as the telephone.

::: {.history title="From the 2014 course"}
In Android 4.4, a process named `mediaserver` contained the audio, the
camera, the codecs, and the parsers of media files, all together with the rights to access the hardware. The security
bugs found in these parsers in 2015 led to the division above, in Android 7 [@arch-media]. In the same way the HALs were
libraries loaded *inside* `mediaserver`, `surfaceflinger`, or `system_server`; a bug in the driver of a sensor
crashed the whole framework. They are separate processes since Android 8.
:::

## Partitions and their owners {#sec-arch-partitions}

A file of Android belongs to somebody, and its partition tells to whom. This rule makes the updates
possible: the owner of a partition may replace all of it without asking the others.

```{.stack caption="The storage of the device. Green: the platform; red: the hardware vendor; violet: data" #fig-arch-storage}
Boot, generic [green]: boot: kernel (GKI) | init_boot: generic ramdisk | pvmfw
Boot, vendor [red]: vendor_boot: ramdisk and modules
Verification [gray]: vbmeta | vbmeta_system | vbmeta_system_dlkm | vbmeta_vendor_dlkm
super, group of the system [green]: system 1.0 GB *2 | system_ext 225 MB | product 274 MB | system_dlkm 9 MB
super, group of the vendor [red]: vendor 265 MB *2 | odm | vendor_dlkm | odm_dlkm
Not updated [violet]: userdata: /data, 7.9 GB *3 | metadata | misc, frp
```

| Partition | Owner | Content | Updated by |
|:--------------------|:------------------------|:---------------------------------------------|:----------------------|
| `boot` | Android project | Generic Kernel Image, signed | OTA |
| `init_boot` | Android project | Ramdisk with the first stage of `init` | OTA |
| `system` | Android project | Framework, native services, generic applications | OTA; modules one by one |
| `system_dlkm` | Android project | Modules compiled with the GKI | OTA |
| `system_ext` | Manufacturer, tied to `system` | Extensions of the framework | OTA |
| `product` | Manufacturer | Applications, configuration, and overlays of the product | OTA |
| `vendor_boot`, `vendor`, `vendor_dlkm` | Processor vendor | HALs, firmware, modules, `init.*.rc`, SELinux rules | OTA, less often |
| `odm`, `odm_dlkm` | Designer of the board | Differences between boards with the same processor | OTA, less often |
| `userdata` | User | Applications, data, updated modules | Encrypted, never replaced |
| `metadata` | System | State needed before `/data` is readable: keys, snapshots | Never |
| `misc`, `frp` | Bootloader, system | Messages to the recovery; protection against theft | Never |

: The partitions and their owners [@arch-partitions] {#tbl-arch-owners}

The names from `system` to `odm_dlkm` are not entries of the partition table. They are [logical partitions]{.idx key="partition!logical"} inside
one physical partition, `super`, which the kernel assembles with device-mapper; an update can therefore
change their sizes ([chapter 13](#ch-images)). All of them are read-only (EROFS) and verified block by block when
they are read. The only file system where an application may write is `/data`.

The path of an executable is enough to know its owner, with one exception: files in `/apex/NAME/`
belong to a module, and the partition that contains the module must be looked up. The example
`02-journey` does this for every running process: `snapshot.sh` collects `/proc/PID/exe` and the list of
modules on the device, and `owners.py` counts.

```console
$ ./owners.py snapshot.txt
partition  programs  in APEX processes  domains
product           1        0         1        1
system           40        8        94       62
system_ext        1        0         1        1
vendor           54       47        54       49
all              96       55       150      113
```

More than a third of the running programs belong to the vendor, and 47 of these 54 are packed in APEX modules,
so that a HAL can be replaced without a new image of `/vendor`. Each has a domain of its own, or almost: a
bug in one HAL gives access to one piece of hardware.

## Three separations {#sec-arch-separations}

Before Android 8, a new version of Android required the work of everybody in the chain: the processor vendor
ported its kernel and its libraries, then the manufacturer its product. Many devices never received an
update. The answer was built in three steps. Each of them freezes an interface, so that both
sides can change separately.

![The three separations and their contracts](figures/ch02-separations.pdf){#fig-arch-separations width=92%}

| | [Treble]{.idx} (Android 8) | [Mainline]{.idx} (Android 10) | [GKI]{.idx key="Generic Kernel Image"} (Android 11 and 12) |
|:----------------|:--------------------------|:---------------------------|:---------------------------|
| Separates | Framework from vendor code | Modules from the framework | Kernel from its drivers |
| Contract | [VINTF]{.idx}: stable AIDL interfaces, sepolicy, properties | System and module APIs | [KMI]{.idx}: list of symbols with their types |
| Verified by | VTS; `checkvintf` at build; the system at boot | CTS, MTS | ABI monitoring at build, symbol CRCs at load |
| Unit replaced | `system` image | One APEX or APK | `boot` and `system_dlkm` |
| Who delivers | Manufacturer | Google or the manufacturer | Google builds, the manufacturer delivers |
| Lifetime | 8 vendor levels, from `202404` [@arch-fcm] | Until the next version | 4 years for a branch from 6.6 on [@arch-ack] |

: The three separations compared {#tbl-arch-separations}

### Treble

The framework accepts vendor code that is older than itself. The vendor declares in
`/vendor/etc/vintf/` which level it was made for (`target-level="202604"` here), and each HAL declares its interfaces. The
framework contains one *compatibility matrix* for each supported level. The command `vintf`
compares everything on the device:

```console
$ adb shell su root vintf | tail -8
Device Manifest?    GOOD
Device Matrix?      GOOD
Framework Manifest? GOOD
Framework Matrix?   GOOD
Device HAL Manifest <==> Framework Compatibility Matrix? GOOD
Framework HAL Manifest <==> Device Compatibility Matrix? GOOD
Runtime info <==> Framework Compatibility Matrix?        GOOD
VintfObject::checkCompatibility?                         GOOD
...
```

The practical proof is the [Generic System Image]{.idx} (GSI): the same `system` image, built by Google, boots on
every compliant device ([chapter 13](#ch-images)). The last-but-one line shows that the kernel and its configuration are
part of the contract.

### Mainline

A module is an [APEX]{.idx}: a file that contains a file system image, verified and mounted under
`/apex`, before most services start. 38 of the 88 modules of this device come from `/system` and 7
from `/system_ext`: the runtime, the DNS resolver, the tethering and connectivity services, the media codecs,
the time zones. A newer version is put in `/data/apex` and is chosen at the next boot. The other 43 come
from `/vendor`: the format is also useful to the vendor, but these are not Mainline modules. On
certified devices, Google signs and distributes the modules; in a pure AOSP product, the
manufacturer does it in its updates, with its own keys ([chapter 53](#ch-updates)).

### GKI

The kernel image of `boot` is the same binary on all devices with the same architecture and version. What is
specific is in modules: 34 are in `vendor_dlkm` here, plus those that are needed to mount it, in the ramdisk of
`vendor_boot`. 100 other modules, compiled with the kernel but useful to some devices only, are in
`system_dlkm`; 14 of them are loaded. A module may use only the functions listed in the KMI; the
generation number, the `5` of `6.18.32-android17-5`, changes when the list breaks ([chapter 56](#ch-kernel)).

## How the processes talk {#sec-arch-ipc}

Seven mechanisms are enough to read any diagram of this book.

| Mechanism | Used for | Example |
|:-----------------------------|:----------------------------------------------|:------------------------------------|
| Binder call | Requests, with identity of the caller | Almost everything |
| UNIX socket | A stream without Binder, or before it exists | `/dev/socket/zygote`, `logdw`, `dnsproxyd` |
| Socket pair | Events with a flow control | Input channels, VSYNC |
| dma-buf | Buffers shared with the hardware | Images, video frames |
| Shared memory (memfd, ashmem) | Large or fast data | Audio, databases, properties |
| [System property]{.idx} | Small state, readable by all | `sys.boot_completed` |
| BPF map | Tables shared with the kernel | Traffic counters, firewall by application |

: The mechanisms of communication {#tbl-arch-ipc}

They are combined in one way that returns everywhere: a Binder call passes **a file descriptor**, then the
data takes the direct path. An application asks for a window with Binder and receives a socket for its events and
a queue for its buffers. It asks for a file of another application with Binder and receives
an open descriptor. The check is done once, on the control path; the data path has no more
permission to verify.

## The journey of a touch {#sec-arch-touch}

A finger lands on the screen, on a line of the Settings application, and leaves it 80 ms later.

### From the panel to the window

```{.seq caption="A touch, from the interrupt to the application" #fig-arch-touch}
participants: Kernel, InputReader, InputDispatcher, App main thread
Kernel -> InputReader: struct input_event (/dev/input/event5)
InputReader: cooks: slots -> pointers, panel -> screen
InputReader -> InputDispatcher: notifyMotion() through 7 stages
InputDispatcher: findTouchedWindowTargets()
InputDispatcher -> App main thread: MOTION (socket pair)
App main thread: ViewRootImpl, then the views
App main thread --> InputDispatcher: FINISHED
== no answer after the time limit: ANR ==
```

**Kernel.** The driver of the panel receives an interrupt and describes the contact with the
[multi-touch protocol]{.idx key="input!multi-touch protocol B"} of the Linux input subsystem. The example
`02-journey/tap.c` does the same thing without hardware, by creating a touch screen with `/dev/uinput`:

```{.c include="02-journey/tap.c" snippet="create"}
```

`getevent -lt` prints what a program that opens `/dev/input/event6` receives:

```console
$ adb shell getevent -lt
[    2531.061762] /dev/input/event6: EV_ABS       ABS_MT_TRACKING_ID   00000001
[    2531.061762] /dev/input/event6: EV_ABS       ABS_MT_POSITION_X    000001f4
[    2531.061762] /dev/input/event6: EV_ABS       ABS_MT_POSITION_Y    000001f4
[    2531.061762] /dev/input/event6: EV_KEY       BTN_TOUCH            DOWN
[    2531.061762] /dev/input/event6: EV_SYN       SYN_REPORT           00000000
[    2531.141922] /dev/input/event6: EV_ABS       ABS_MT_TRACKING_ID   ffffffff
...
```

**InputReader** is a thread of `system_server`, but its code is in C++, in
`frameworks/native/services/inputflinger/`. `EventHub` waits with `epoll_wait()` for the events of all files in
`/dev/input`, and with `inotify` for new devices. `InputReader` converts the raw
events into a `MotionEvent`: here the position 500 of 999 becomes the pixel 360 of 720.
The event then crosses a chain of stages, built in `InputManager.cpp`: rejection of the palm, pointers of mice, a
classification by an optional HAL, filters for accessibility.

**InputDispatcher**, a second thread, chooses the window. `SurfaceFlinger` gives it the list of the windows at each
change, with their position and their owner. For each window, there is an [input channel]{.idx key="input!channel"}: a pair of
connected sockets (`SOCK_SEQPACKET`) created by `InputChannel::openInputChannelPair()`. One end went to the
application with the reply of a Binder call when the window was added.

**The application.** The main thread waits in its `Looper`, whose `epoll` contains the socket. `ViewRootImpl` receives the
event and passes it down the tree of views until one consumes it. The application then sends a `FINISHED` message. If it does
not come before the time limit (5 seconds, multiplied on slow virtual devices), the
dispatcher reports an [ANR]{.idx key="ANR (application not responding)"}, *application not responding*
([chapter 31](#ch-am)). One event is thus also a heartbeat of the main thread.

`dumpsys input` keeps the last ten events. The date is that of the *kernel*, to the microsecond, and not
that of the reception by Android: compare it with the output of `getevent` above.

```console
$ adb shell su root dumpsys input | grep -A 10 RecentQueue
  RecentQueue: length=10
    MotionEvent(deviceId=26, eventTime=2531061762000ns, source=TOUCHSCREEN, displayId=0,
      action=DOWN, ..., pointers=[0: (360.0, 674.0)]),
      policyFlags=TRUSTED | INTERACTIVE | PASS_TO_USER, age=6035ms
```

::: tip
The first thing to check for a new touch panel is the `Classes:` line of its device in `dumpsys input`. The
first version of `tap.c` lacked one `ioctl()`, the declaration of `EV_ABS`: the kernel dropped the
coordinates, and Android, which guesses the type of a device from the events it declares, saw
`EXTERNAL_STYLUS` instead of `TOUCH | TOUCH_MT`. No message says that something is wrong.
:::

### From the window to the panel

The view asks for a new drawing. Nothing is drawn at once: the application waits for the next signal of the display.

```{.seq caption="A frame, from the application to the panel" #fig-arch-frame}
participants: App main thread, RenderThread, SurfaceFlinger, Composer HAL
SurfaceFlinger -> App main thread: VSYNC for the application (socket)
App main thread: Choreographer.doFrame(): layout, record
App main thread -> RenderThread: DrawFrameTask: display lists
RenderThread: commands for the GPU
RenderThread -> SurfaceFlinger: buffer + fence, in a transaction
SurfaceFlinger: at its own VSYNC: commit(), composite()
SurfaceFlinger -> Composer HAL: layers + fences (Binder)
Composer HAL: DRM/KMS: the frame is shown at the next VSYNC
Composer HAL --> SurfaceFlinger: present fence
```

[`Choreographer`]{.idx} runs the callbacks of a frame in a fixed order: input, animations, layout and drawing. The result of the
drawing is a list of operations, not pixels. The `RenderThread` of the same process translates it for the GPU, and
sends the buffer to `surfaceflinger` in a Binder transaction, *before* the GPU has finished: a [fence]{.idx key="fence (synchronization)"}, a file
descriptor of the kernel, will tell when the content is ready. `surfaceflinger` assembles all visible windows at
its own VSYNC, and lets the display controller or the GPU do the superposition ([chapter 40](#ch-graphics)).

### With a clock

The categories `input`, `view`, and `gfx` of `atrace` mark each of these steps. [Figure](#fig-arch-touch-gantt) is the
result for the release of the finger, measured on Cuttlefish with a warm application. Its origin is the date of the event in the
kernel.

```{.gantt caption="The release of the finger and its frame, on Cuttlefish (milliseconds)" end="20" step="2" #fig-arch-touch-gantt}
Input threads: 0-0.38
Application, input: 0.56-1.2
Application, doFrame: 1.8-2.9
RenderThread (no GPU): 2.9-14.9
Wait for the VSYNC: 15.1-18.5b
SurfaceFlinger: 18.5-19.3
Composer HAL: 19.5-20
```

The journey through the two threads of `system_server` and the socket takes 0.56 ms. The rest is drawing and
waiting: this virtual device has no GPU, so the processor computes the pixels for 12 ms, and the frame then waits for its turn. It
appears on the panel at the VSYNC that follows, about 35 ms after the finger left. On a real device the GPU
part is shorter and the latency of the panel itself is added. When the same frame was drawn for the first time by a
cold application, the compilation of the shaders made it last 130 ms: the first frame is always
the worst, and an average hides it. [Chapter 62](#ch-tracing) records the same trace with Perfetto.

| Step | Source |
|:---------------------------|:-------------------------------------------------------------------------|
| Read, convert | `frameworks/native/services/inputflinger/reader/EventHub.cpp`, `InputReader.cpp` |
| Choose the window | `.../inputflinger/dispatcher/InputDispatcher.cpp` |
| Channel | `frameworks/native/libs/input/InputTransport.cpp` |
| Receive | `frameworks/base/core/jni/android_view_InputEventReceiver.cpp`, `core/java/android/view/ViewRootImpl.java` |
| Organize the frame | `frameworks/base/core/java/android/view/Choreographer.java` |
| Draw | `frameworks/base/libs/hwui/renderthread/DrawFrameTask.cpp`, `CanvasContext.cpp` |
| Send the buffer | `frameworks/native/libs/gui/BLASTBufferQueue.cpp` |
| Compose | `frameworks/native/services/surfaceflinger/SurfaceFlinger.cpp` |

: Where to read the journey of a touch {#tbl-arch-touch-files}

## The journey of a connection {#sec-arch-network}

An application calls `new URL("https://example.org").openStream()`. The code in Java ends in two functions of the C library:
`getaddrinfo()` and `connect()`. Neither does what its Linux version does.

```{.seq caption="A connection: the name, then the socket" #fig-arch-connection}
participants: Application, netd, Kernel, Network
Application -> netd: name (/dev/socket/dnsproxyd)
netd: DnsResolver: cache, private DNS of the network
netd -> Network: DNS query
Network --> netd: answer
netd --> Application: addresses, sorted
Application -> Kernel: socket()
Kernel: BPF: does this UID have INTERNET?
Application -> netd: the descriptor (/dev/socket/fwmarkd)
netd: chooses the network for this UID
netd -> Kernel: setsockopt(SO_MARK, network 100)
netd --> Application: permission granted
Application -> Kernel: connect()
Kernel: ip rule: mark -> table of the interface
Kernel -> Network: TCP SYN
```

**The name.** Bionic does not read `/etc/resolv.conf`, which does not exist: it sends the question to
`netd` through the socket `dnsproxyd`. The module DnsResolver, loaded in `netd`, knows the servers of *each network*, since
a device often has several of them (Wi-Fi, mobile, a VPN), and encrypts the question if the network allows it.

**The socket.** The kernel executes a [BPF program]{.idx key="BPF!control of sockets"} each time a process creates a socket.
The program `inet_socket_create` of `packages/modules/Connectivity/bpf/progs/netd.c` looks up the user ID in a table and
refuses the creation to applications without the permission `INTERNET`. In 2014, the same check
was a test of the group `inet` in a patched kernel.

**The mark.** `connect()` of Bionic first passes the file descriptor of the socket to `netd`, through the socket
`fwmarkd`. `netd` writes in the [mark]{.idx key="fwmark"} of the socket (`SO_MARK`) the number of the network that this user must
use, and gives the descriptor back. The example `netpath.c` prints the mark:

```{.c include="02-journey/netpath.c" snippet="mark"}
```

```console
$ adb shell /data/local/tmp/netpath
after socket()             mark 0x00000: network 0, explicit 0, permission 0
after connect()            mark 0xc0064: network 100, explicit 0, permission 3
after a raw connect()      mark 0x00000: network 0, explicit 0, permission 0
```

The third line calls the kernel directly with `syscall()`: without the C library, no mark. This is what happens to
a static program compiled for GNU/Linux and copied on Android: it works, with the default network, but ignores
the VPN and the choice of the user.

**The route.** The mark selects a routing table; there is one for each interface:

```console
$ adb shell ip rule
...
16000: from all fwmark 0x10064/0x1ffff iif lo lookup buried_eth0
23000: from all fwmark 0x64/0x1ffff iif lo lookup buried_eth0
31000: from all fwmark 0x0/0xffff iif lo lookup buried_eth0
32000: from all unreachable
```

`system_server` does not appear in the figure. Its `ConnectivityService` did its work *before*: it compared the networks, declared network
100 the best one (here an emulated LTE connection), and wrote the rules through `netd`. Then the packets travel
between the application and the kernel, without any other process. It is the general rule of
the first section: the framework controls, the data goes directly.

## When a part fails {#sec-arch-failure}

The division in processes is also a division of failures. What the user sees depends on the process that dies.

![What restarts when a process dies](figures/ch02-failure.pdf){#fig-arch-failure width=88%}

The relations are written in the scripts of `init`. For instance, `/system/etc/init/surfaceflinger.rc` says
`onrestart restart --only-if-running zygote`: the applications hold buffers and connections that the new `surfaceflinger` would
not know, so they must die too. In the other direction, the native part of `zygote` watches its first child: when `system_server` ends,
`zygote` kills itself (`frameworks/base/core/jni/com_android_internal_os_Zygote.cpp`), and `init` starts everything again.
This [soft restart]{.idx key="restart!of the framework"} takes a few seconds, without the kernel and the bootloader. On a product, it looks like
a boot that starts from the animation: look for the word `Watchdog` or `FATAL EXCEPTION IN SYSTEM PROCESS` in the logs.

The word `critical` in the description of `servicemanager` has a stronger meaning: if it exits more than four times
in the window (four minutes by default), or before the end of the boot, `init` reboots the device.

::: {.history title="From the 2014 course"}
The course drew one block "Libraries" with WebKit, SQLite, OpenGL ES, and Surface Manager under the framework, and
one "HAL" block above the kernel, both without processes. The drawing hid what matters for a product:
the HAL was code linked into the processes of the framework, in the same partition, with the same rights, and compiled together. A change of one
header broke all of it at the next version.
:::

::: exercises
1. Run `adb shell su root ps -A -o PID,PPID,LABEL,NAME`. Find the children of process 2, of `init`, and of
   `zygote64`. Which processes named like a package are not children of `zygote64`, and why?
2. With `dumpsys --pid`, find the processes that publish the services `SurfaceFlinger`, `media.camera`, `isub`, and
   `android.hardware.light.ILights/default`.
3. Run the example `02-journey` with `owners.py -l`. Which programs of `/system` are in a module? Choose one, and find its
   module with `cat /apex/apex-info-list.xml`.
4. Inject a touch with `input tap 360 674`, then with `tap 500 500`. Compare the two events in
   `dumpsys input` (device, flags). Which steps of the first figure are skipped by `input`?
5. Kill `system_server` with `kill -9` on a device of your own, with `logcat -b all` running. Which processes keep
   their pid? Explain each restart with the `.rc` files.
6. In `netpath.c`, the mark contains `permission 3` when the program runs as `shell`. Run it as root and from an application.
   Where are the bits defined?
7. A vendor delivers a HAL as a library to put in `/system/lib64`, "because it is simpler". Which of the
   three separations is broken, and what will happen at the next update?
:::
