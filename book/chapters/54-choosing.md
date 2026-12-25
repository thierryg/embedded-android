# Android or Embedded Linux? {#ch-choosing}

"Why don't you just use embedded Linux?" is the right first question about any product with Android, and "why not Android?" is the right one about a Linux product with a screen. Both share a kernel; almost
everything above it differs. This chapter compares them with a small distribution, a general one, and a real-time system, on what a product
pays for during ten years. It gives our measurements where we have some, and says where we have none. Then it describes the systems that use both, and how to move from one to the other.

## Four families {#sec-choose-families}

| | [AOSP]{.idx key="AOSP!compared"} | [Yocto]{.idx}, [Buildroot]{.idx} | [Debian]{.idx} and derivatives | RTOS ([Zephyr]{.idx}, FreeRTOS...) |
|:---------------------|:-----------------------|:-----------------------|:----------------------|:----------------------|
| What you receive | A complete system, to remove from | A builder, to add to | Packages already compiled | A kernel and libraries |
| C library | Bionic | glibc or musl | glibc | Its own |
| First process | `init` of Android | systemd, BusyBox | systemd | None: one program |
| Services talk with | Binder, AIDL | D-Bus, sockets | D-Bus, sockets | Function calls, queues |
| Hardware access | HALs with stable interfaces | Kernel interfaces, libraries | The same | Drivers in the program |
| User interface | Included, complete | To choose: Qt, Flutter, web | GTK, Qt, web | Small libraries |
| Isolation of programs | One user for each application, SELinux, on by default | To design | Packages of the system trust each other | By memory protection, if any |
| Unit of update | Image, APEX, APK | Image or package | Package | Image |

: Four families of systems {#tbl-choose-families}

The first line explains most of the others. AOSP is one product, designed as a whole by one company for phones. You remove what you do not want, and everything that remains works together. With Yocto or
Buildroot you assemble independent projects; the result contains only what you asked for, and the integration is your work.

## What a system costs in resources {#sec-choose-resources}

### Memory {#sec-choose-memory}

All values below come from virtual machines with 3 GB of memory and 3 processors ([chapter 65](#sec-variants-headless) explains the method):

| Configuration, without any application of the product | Memory in use |
|:-------------------------------------------------------------|---------------:|
| Android 17, home screen displayed | 1,322 MB |
| The same device after `stop`: native services only | 520 MB |
| The same kernel with BusyBox (13 runs) | 84 to 113 MB |

: Memory in use (`MemTotal - MemAvailable`) {#tbl-choose-memory}

These numbers are not a promise for your board. The home screen of Android adapts to the memory: with less, it kills cached processes sooner and compresses more. The compatibility document accepts 1,280 MB of memory for a 64-bit handheld with a full HD
screen [@var-cdd]; we would not design a new product with less than 2 GB. The last line is the floor of Linux, not a product: add a graphics library, a browser engine, and your services. Debian recommends
1 GB for a system without a desktop and 2 GB with one, and says that its real minimum is much lower [@choose-debian-min]. An RTOS counts in kilobytes.

### Storage {#sec-choose-storage}

The images of our device, a `userdebug` build with test tools, occupy 1.0 GB for `system`, 265 MB for `vendor`, 274 MB for `product`, 225 MB for `system_ext`, already compressed by erofs. With A/B slots, count the snapshots of
[chapter 53](#ch-updates), then `/data`, at least 4 GB for a compatible device. In practice: 16 GB of eMMC. The user space of our BusyBox system is an archive of 1.2 MB. A Linux image with a graphical application lies between the two, and
each library is your decision.

### Boot {#sec-choose-boot}

| Moment, from the start of the kernel | Android on Cuttlefish | Same kernel, BusyBox |
|:----------------------------------------|---------------:|---------------:|
| First program of the user space | 0.9 s | 0.5 to 2.4 s (13 runs) |
| `zygote` starts | 8.6 s | |
| Boot animation | 9.7 s | |
| Home screen, end of the animation | 22.5 s | |

: Boot on a loaded virtual machine {#tbl-choose-boot}

The kernel is not the difference; the framework is. On real boards with fast storage, Android needs less time than here, and [chapter 21](#ch-boottime) shows how to shorten it, but it does not become a system that is ready in two seconds. Products that need that suspend instead of stopping, or show
something native first. A Linux system with one application can be ready in a few seconds if somebody works on it.

### Real time {#sec-choose-realtime}

Neither is a real-time system as delivered. The kernel of our device says:

```console
# zcat /proc/config.gz | grep -E "CONFIG_PREEMPT(_RT)?[ =]"
CONFIG_PREEMPT=y
# CONFIG_PREEMPT_RT is not set
```

On Linux you may build the same kernel with [`PREEMPT_RT`]{.idx}. On a device with the generic kernel image you may not change this option ([chapter 56](#ch-kernel)). In both cases, a loop that must never miss a deadline belongs to another processor.

## What a system costs in time {#sec-choose-life}

A product lives longer than a version. Compare what each project promises, at the end of 2026:

| System | Life of one version | Rhythm | Source |
|:-----------------------|:-----------------------------------------|:--------------------------|:----------------------|
| Android platform | About 3.5 years of bulletins, observed, not promised | One major version each year | [Chapter 3](#ch-ecosystem) |
| Android common kernel | 4 years for each branch, from 6.6 on | One branch each year | [@arch-ack] |
| Yocto LTS | 4 years: 6.0 until April 2030 | Every two years | [@choose-yocto] |
| Buildroot LTS | 3 years, since 2025.02 | Every year | [@choose-buildroot] |
| Debian stable | 5 years, the last two by the LTS team | About two years | [@choose-debian] |
| Zephyr LTS | 5 years or more | | [@choose-zephyr] |

: Support of one version {#tbl-choose-life}

No line reaches ten years. Any product sold for a long time must *change version* during its life, whatever the system, and the European rules now require the updates ([chapter 3](#ch-ecosystem)). The useful question is therefore: what does a change of version cost?

- On **Android**, the vendor partition can stay while the system changes, thanks to Treble, within the limits of the compatibility matrices ([chapter 26](#ch-hal)). The changes that you made in `frameworks/base` must be merged again each time. This is the greatest cost, and it is under your control.
- On **Yocto and Buildroot**, all versions of all packages change together. Your recipes are few, but each library may break your application.
- On **Debian**, `apt full-upgrade` in the field is possible and seldom chosen: an image that was tested as a whole is safer.
- On an **RTOS**, the interface with the hardware changes, and the whole program is tested again.

### The supplier of the processor decides more than you {#sec-choose-bsp}

In all these systems, the drivers come from the [BSP]{.idx key="board support package"} of the supplier. The best system on the paper is a bad choice if its BSP is frozen on an old kernel. Ask, in writing: which versions of Android and of Yocto are supported, which kernel, until when,
how often the security corrections are merged, and which parts are only binary. The answer differs from one supplier to the next, and from one processor to the next of the same supplier: nothing replaces the question.

### Build and people {#sec-choose-people}

| | AOSP | Yocto |
|:----------------------|:------------------------------------------|:-----------------------------------------|
| Disk for a build | 400 GB [@choose-aosp-req] | 140 GB, more for a large image [@choose-yocto-req] |
| Memory of the machine | 64 GB | 32 GB |
| First build | 40 minutes on 72 cores, 6 hours on 6 cores | Depends on the image; the results are cached |
| Developers of applications | Many: the API is the one of phones | Qt, web, or C++ |
| Developers of the platform | Few, and expensive | More: general knowledge of Linux |
| Documentation | Good for the public interfaces, the source for the rest | Manuals and books; each package has its own |

: Building and hiring; values from the documentations except the opinions of the last three rows {#tbl-choose-people}

## Security, licenses, obligations {#sec-choose-legal}

| | AOSP | Yocto, Buildroot | Debian |
|:-----------------------------|:---------------------------|:-----------------------------|:-----------------------------|
| Confinement by default | SELinux enforcing, seccomp, a user for each application | To enable and to write | Partly: AppArmor profiles |
| Verified boot, A/B update | Included | Layers to choose and integrate | To add |
| Encryption of the data | Included | To design | At the installation |
| List of known vulnerabilities | Monthly bulletin | Tools of the project | Security tracker |
| [SBOM]{.idx} | `m sbom` | SPDX by default (Yocto) [@choose-yocto-sbom]; `legal-info`, CycloneDX (Buildroot) | From the packages |
| License of the user space | Apache 2.0 for most of it | Mixed: GPL, LGPL, and others | Mixed |
| License of the kernel | GPL 2.0 | GPL 2.0 | GPL 2.0 |
| Name and certification | Rules of Google ([chapter 3](#ch-ecosystem)) | None | Trademark policy |

: Security and legal aspects {#tbl-choose-legal}

Two remarks. The security of Android is a real advantage for a small team, because it is already integrated and tested; to reproduce the same level on an assembled Linux takes months. And a system "without GPL" does not exist here: the
kernel is the same. What Android avoids is GPL 3.0 and LGPL in the user space, which matters to those who lock the boot and do not want to give the means to install a modified library.

## The decision {#sec-choose-decision}

![Questions in the order in which they eliminate](figures/ch54-decision.pdf){#fig-choose-decision width=86%}

The order matters: a "no" on the applications or on the BSP cannot be repaired, while a taste for one build system can. Some signs on each side:

| Android is probably right | Linux is probably right |
|:---------------------------------------------|:---------------------------------------------|
| A touch screen used by the public | No screen, or a page served to a browser |
| Applications by several teams or by customers | One application, always in front |
| Camera, video, Bluetooth audio, cellular together | Industrial buses, network functions |
| Strong separation between applications | Ready in a few seconds after the power |
| Users who expect the gestures of a phone | Less than 1 GB of memory |
| A supplier with Android for this processor | A life of 10 years with few changes |

: Signs {#tbl-choose-signs}

::: warning
Three bad reasons are frequent. "Android is free": the license is, the merges and the updates are not. "Linux is lighter": the empty system is; with a browser engine and a compositor the difference shrinks, so measure your own program. "We know Linux, so we know Android": the kernel is common, and this book
exists because the rest is not.
:::

::: {.history title="From the 2014 course"}
The course asked the same question and answered with two ways: Android without Java (`BUILD_TINY_ANDROID`), or a complete stack from which SurfaceFlinger and the window manager were cut out. Both were ways to fight against a system that had only one shape. In 2026 a native system is a product of the
tree ([chapter 65](#sec-variants-headless)), and hypervisors are present in ordinary processors: the usual answer is no longer to transform Android, but to put it beside something else.
:::

## Both: the hybrid architectures {#sec-choose-hybrids}

| Architecture | Shared | If the other side fails | Good for |
|:--------------------------|:------------------|:--------------------------|:--------------------------------|
| A program of glibc on Android | Kernel, and all its files | Only this program stops | One legacy program |
| Linux container on Android | Kernel | A fault of the kernel stops both | A set of Linux services |
| Android container on Linux | Kernel | The same | A Linux product that needs some applications |
| Virtual machines | Hypervisor, processor | Each one restarts alone | Different criticality, different suppliers |
| Two processors | A bus, shared memory | Independent | Real time, safety, low power |

: Hybrid architectures, from the closest to the most separate {#tbl-choose-hybrids}

### A Linux program on Android {#sec-choose-meld}

The kernel does not know C libraries. A program for GNU/Linux runs on Android if it finds its loader and its libraries. The example `54-meld` does it with two files copied from a PC: a server compiled for glibc answers a client compiled for Bionic, through an
[abstract socket]{.idx}, whose name exists in the kernel and not in a file system:

```console
$ /data/local/tmp/linux
/data/local/tmp/linux: No such file or directory
$ ./ld-linux.so --library-path . ./linux 1 &
$ ./android
Bionic, API level 35, process 18846, user shell
glibc 2.35 on Linux 6.18.32-android17-5-..., my peer is process 18846 of user 2000,
unknown: no /etc/passwd here
```

"No such file" does not speak of the program, which is there, but of its loader, whose path is written in the ELF file. The last words show the real difficulty: the kernel is shared, but not the conventions. There is no `/etc/passwd`, no D-Bus, no `/tmp`, no systemd; the DNS goes through `netd`; the
files have SELinux labels. A static program is the simplest case, and often the best: compile it again with the NDK if you have its source.

### A Linux container on Android {#sec-choose-container}

A complete root file system in a directory, started with `chroot` or in namespaces, by a service of `init` with its own SELinux domain: this gives a normal Linux user space beside the framework. Before you plan it, read the kernel configuration. This is the one of our device, a generic kernel image:

| Option | State | Consequence |
|:-----------------------------------|:-------|:------------------------------------------------|
| `CONFIG_NET_NS`, `CONFIG_UTS_NS` | Yes | A separate network and name are possible |
| `CONFIG_OVERLAY_FS` | Yes | Images in layers |
| `CONFIG_PID_NS` | No | No process 1 of its own: systemd cannot run |
| `CONFIG_USER_NS` | No | No container without privileges |
| `CONFIG_SYSVIPC` | No | Old programs with `shmget()` fail |
| `CONFIG_CGROUP_DEVICE` | No | Usual engines cannot filter the devices |

: Container options in the kernel `6.18-android17` of the device {#tbl-choose-gki}

The usual engines, Docker or LXC, therefore do not run unmodified on a [GKI]{.idx key="GKI!containers"}. If the product does not need the generic image, build the kernel with these options and accept the maintenance ([chapter 56](#ch-kernel)). Otherwise, use a virtual machine.

### Virtual machines {#sec-choose-vm}

A hypervisor gives each system its kernel. On ARM processors that support it, Android has its own framework for this, with pKVM ([chapter 52](#ch-avf)): Android is the host, and a small Linux system is the guest. In cars, the hypervisor is below all the systems
([chapter 65](#sec-variants-sdv)). The price is memory, reserved for each guest, and the devices: one system owns the GPU, the others go through VirtIO. The gain is the separation of the updates and of the responsibilities, which is often the true reason in a project with several companies.

### A second processor {#sec-choose-coprocessor}

```{.stack caption="Android for the interface, an RTOS for the control" #fig-choose-amp}
Cortex-A cores [blue]: Applications | framework | HAL of the product
Shared memory [violet]: RPMsg, on `remoteproc`
Cortex-M core [orange]: RTOS | control loop | motors, sensors
```

Most processors for embedded systems contain a microcontroller. The kernel loads its program with [`remoteproc`]{.idx} and exchanges messages with `rpmsg`; a HAL presents the result to the framework. The control continues when Android restarts, for an update for example. The Context Hub of
phones works on this principle ([chapter 46](#ch-sensors)). For a new machine with a screen, this is the architecture that we recommend first: each system does what it does well, and the interface between them is small enough to be tested.

## Moving from one to the other {#sec-choose-migration}

| In Linux | In Android | What to do |
|:----------------------------|:------------------------------------|:-------------------------------------------|
| A systemd unit | A file `.rc` and a SELinux domain | [Chapter 19](#ch-initrc), [chapter 49](#ch-selinux) |
| A D-Bus interface | An AIDL interface | [Chapter 25](#ch-aidl) |
| glibc, `/usr/lib` | Bionic, `vendor` partition | Compile with the NDK or Soong; replace the missing functions |
| `/etc`, writable | Read-only images; properties and `/data` | Separate defaults and state |
| A library that opens a device | A HAL process | [Chapter 26](#ch-hal) |
| Qt or web application | An activity, or a WebView in full screen | [Chapter 38](#ch-customizing) |
| cron, NTP, NetworkManager | `JobScheduler`, `time_detector`, `ConnectivityService` | Remove yours |

: Concepts from Linux to Android {#tbl-choose-migration}

**From Linux to Android**, keep the programs, change the borders. First run the daemons on Cuttlefish, compiled with the NDK and started by hand as root. Then give each one an `.rc` file and a SELinux domain. Then put an AIDL interface in front. The user interface comes last, and it is written again. The usual mistake is to
keep a private network or time manager that fights with the one of the framework.

**From Android to Linux**, the native half moves easily: a HAL without Binder is a library and a daemon. The applications do not move. What you must replace is long, and mostly invisible in the plan: the input method, the settings, the permission dialogs, the media player, the accessibility, the update system, the lock screen. Make this list before the
decision. If the reason of the move is only the size, first try a reduced AOSP ([chapter 38](#ch-customizing)).

**In both directions**, two investments survive: a written interface between the product logic and the platform, and tests that run without the hardware.

::: exercises
1. Run `examples/54-floor` with `MEM=512` and `CPUS=1`. What changes in the time and in the memory used, and why does the memory change?
2. Run `examples/54-meld`, then make `linux` static with `-static`. Which files are no longer necessary? Call `getaddrinfo()` in the program: what happens on Android?
3. Read `/proc/config.gz` of your board and complete [the table of the container options](#tbl-choose-gki). Can it run Docker?
4. A coffee machine has a 7-inch touch screen, a payment terminal, one application, and must dose water within 10 ms. Propose an architecture with the reasons.
5. For a product that you know, write the four questions for the supplier of the processor, and look for the answers in the public documentation.
6. Make the list of the changes that your product (or `opal`) has in `frameworks/base`. For each one, is there an overlay, a flag, or a HAL that would avoid the merge?
:::
