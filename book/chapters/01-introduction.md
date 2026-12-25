# What Android Is {#ch-intro}

"Android" names four different things: a source tree that anybody can download, a program that
certifies devices, a trademark, and the software of a given telephone. An engineer who builds a
product must know which of the four they are dealing with, because the rights, the duties, and the
people to ask are not the same. This chapter gives the definition, the history in dates, the
versions with their API levels and what each of them changed under the applications, and the exact
border of what the public source tree contains.

## A definition {#sec-intro-definition}

[Android]{.idx} is an operating system for devices that run applications written by other people.
Every word of the sentence has consequences on the design:

- **Operating system**: a [Linux kernel]{.idx key="Linux!kernel of Android"}, but not a Linux distribution. There is no glibc, no
  systemd, no X11 or Wayland, no package manager with dependencies. The C library
  ([chapter 22](#ch-bionic)), the first process ([chapter 18](#ch-init)), the inter-process
  communication ([chapter 24](#ch-binder)), and the graphics stack ([chapter 40](#ch-graphics)) were
  written for Android.
- **Applications**: the unit of the system is not the program but the *component*, which the system
  starts, stops, and kills when it needs to ([chapter 4](#ch-apps)).
- **By other people**: the system does not trust the applications. Each of them is a separate Linux
  user, in a [sandbox]{.idx key="sandbox!of an application"} checked by the kernel ([chapter 48](#ch-security)).
- **Devices**, in the plural: the same applications run on the hardware of many
  manufacturers. So there is a stable contract upward (the API and its tests) and, since Android 8, a
  stable contract downward (the interfaces of the hardware, [chapter 26](#ch-hal)).

The [Android Open Source Project]{.idx} (AOSP) is the public source tree. The build that serves as a
reference in this book is made of 1089 Git repositories: 549 of them, half of the total, are external projects
that Android imports, and 163 contain applications and updatable modules. The tree is published by
Google, which also develops it: unlike the Linux kernel, the development is not done in public
([chapter 3](#ch-ecosystem)).

What is between the kernel and the applications has no official name. This book calls it the
[middleware]{.idx}: the native services, the runtime, the framework in Java and Kotlin, and the
hardware interfaces. It is the largest part of Android, it is what a manufacturer adapts, and it is
the subject of most chapters.

```{.stack caption="What the word Android covers. The middleware is the green and orange part" #fig-intro-stack}
Applications [blue]: Launcher, Settings, Phone | Store and Google applications | Applications of the user
-- the public API --
Framework (Java, Kotlin) [green]: system_server and its 236 services | SystemUI | Android Runtime
-- Binder and sockets --
Native services (C++, Rust) [green]: SurfaceFlinger, audio, media | netd, vold, keystore2 | Bionic, init, logd
-- stable AIDL interfaces --
Hardware interfaces [orange]: HALs of the vendor *2 | Configuration of the device
-- system calls --
Linux [gray]: Generic Kernel Image | Kernel modules of the vendor
Below [gray]: Bootloader | Trusted environment | Firmware: modem, Wi-Fi, GPU
```

## History in dates {#sec-intro-history}

The company [Android, Inc.]{.idx key="history!Android, Inc."} was founded in 2003 in Palo Alto by Andy Rubin, Rich Miner, Nick
Sears, and Chris White. In 2005, Google acquired it; the Supreme Court of the United States
describes it as "a startup firm that hoped to become involved in smartphone software"
[@eco-scotus-oracle]. The reasoning of the time is worth knowing because it still explains the
architecture. A telephone manufacturer had the choice between writing a system and buying a license
for one, and every application had to be ported to each of them. The new system would be free of
charge, under a license that lets a manufacturer keep its changes private, with one API for the developers of
applications, who already knew Java.

- **November 5, 2007**: thirty-four companies (operators, manufacturers, semiconductor and software
  companies) announce the [Open Handset Alliance]{.idx} and Android [@eco-oha]. The alliance
  organized the launch; it does not direct the project today.
- **September 23, 2008**: SDK of Android 1.0 [@eco-sdk10]. **October 21**: the source is published, one
  day before the first telephone, the T-Mobile G1 made by HTC, is on sale [@eco-open2008].
- **February 2011**: Android 3.0, for tablets, is delivered to manufacturers but its source is *not*
  published. It arrives in November 2011, inside the history of Android 4.0, without a tag of its own
  [@eco-honeycomb].
  This episode is the first reminder that the date of the source is a decision of Google.
- **2014**: Android 5.0 replaces the virtual machine Dalvik by the Android Runtime and supports 64-bit
  processors. Wear, TV, and Auto are announced the same year.
- **2017**: Android 8.0 separates the framework from the code of the hardware vendors: this is
  [Project Treble]{.idx key="Treble"}, the largest change for the readers of this book.
- **2019**: Android 10 delivers parts of the system as modules, updated between two versions
  ([Project Mainline]{.idx key="Mainline"}).
- **2021**: devices launched with Android 12 and a kernel 5.10 use the [Generic Kernel Image]{.idx}, compiled by
  Google. The same year, the Supreme Court decides the lawsuit about the Java API
  ([next chapters](#sec-eco-oracle)).
- **March 2025**: the development of AOSP leaves the public servers entirely; only releases are published.
- **2025**: Android 16 arrives in June instead of the autumn, followed in December by a first *minor*
  version of the SDK, 36.1.
- **2026**: the source is published twice a year, in the second and in the fourth quarter
  [@eco-aosp-home]. Android 17 dates from June 16, and Android 17 QPR2, the reference of this book, from
  December.

::: {.history title="From the 2014 course"}
The course of 2014 counted activations per day (1.5 million) and compared Android with Symbian,
BlackBerry, Windows Mobile, and bada. All four are gone. Android and iOS remain, plus HarmonyOS, which
no longer contains any code of Android ([chapter 65](#sec-variants-forks)). The course also placed
WebKit, Dalvik, and OpenCORE in the architecture: they were replaced by Chromium, by ART, and by
Stagefright, then Codec2.
:::

## Versions and API levels {#sec-intro-versions}

A release has several numbers, for several readers:

- the **version** (`17`), for the user;
- the [API level]{.idx} (`37`), an integer that identifies the public API, for applications;
- since 2025, a [minor version of the SDK]{.idx key="API level!minor version"} (`37.2`), for the APIs that quarterly releases add;
- the **vendor API level** (`202604`), a year and a month, that identifies the contract with the
  hardware vendor ([chapter 26](#ch-hal));
- the **build ID** (`CP4A.261205.010`) and the **security patch level** (`2026-12-05`), for the
  manufacturer ([chapter 3](#sec-eco-builds)).

All of them are system properties:

```console
$ adb shell getprop | grep -E "ro.build.version.(rel|sdk|sec|inc)|ro.build.id|vendor.api"
[ro.build.id]: [CP4A.261205.010]
[ro.build.version.incremental]: [17174557]
[ro.build.version.release]: [17]
[ro.build.version.release_or_codename]: [17]
[ro.build.version.release_or_preview_display]: [17]
[ro.build.version.sdk]: [37]
[ro.build.version.sdk_full]: [37.2]
[ro.build.version.security_patch]: [2026-12-05]
[ro.vendor.api_level]: [202604]
```

In Java, `Build.VERSION.SDK_INT` gives 37 and `Build.VERSION.SDK_INT_FULL` gives 3700002: the major
number times 100000, plus the minor one (`frameworks/base/core/java/android/os/Build.java`). A
manifest names only major levels. An application that calls a method of 37.2 must therefore test
`SDK_INT_FULL` before the call.

| Version | API | Date | Version | API | Date |
|:-------------------|----:|:---------|:-------------------|-----:|:---------|
| 1.0 | 1 | Sep 2008 | 5.0 Lollipop | 21 | Nov 2014 |
| 1.1 | 2 | Feb 2009 | 5.1 | 22 | Mar 2015 |
| 1.5 Cupcake | 3 | Apr 2009 | 6.0 Marshmallow | 23 | Sep 2015 |
| 1.6 Donut | 4 | Sep 2009 | 7.0 Nougat | 24 | Aug 2016 |
| 2.0 Eclair | 5 | Oct 2009 | 7.1 | 25 | Oct 2016 |
| 2.0.1 | 6 | Dec 2009 | 8.0 Oreo | 26 | Aug 2017 |
| 2.1 | 7 | Jan 2010 | 8.1 | 27 | Dec 2017 |
| 2.2 Froyo | 8 | May 2010 | 9 Pie | 28 | Aug 2018 |
| 2.3 Gingerbread | 9 | Dec 2010 | 10 | 29 | Sep 2019 |
| 2.3.3 | 10 | Feb 2011 | 11 | 30 | Sep 2020 |
| 3.0 Honeycomb | 11 | Feb 2011 | 12 | 31 | Oct 2021 |
| 3.1 | 12 | May 2011 | 12L | 32 | Mar 2022 |
| 3.2 | 13 | Jul 2011 | 13 | 33 | Aug 2022 |
| 4.0 Ice Cream S. | 14 | Oct 2011 | 14 | 34 | Oct 2023 |
| 4.0.3 | 15 | Dec 2011 | 15 | 35 | Sep 2024 |
| 4.1 Jelly Bean | 16 | Jul 2012 | 16 | 36 | Jun 2025 |
| 4.2 | 17 | Nov 2012 | 16 QPR2 | 36.1 | Dec 2025 |
| 4.3 | 18 | Jul 2013 | 17 | 37 | Jun 2026 |
| 4.4 KitKat | 19 | Oct 2013 | 17 QPR1 | 37.1 | Sep 2026 |
| 4.4W (watches) | 20 | Jun 2014 | 17 QPR2 | 37.2 | Dec 2026 |

: Every API level of Android [@eco-build-numbers; @eco-wiki-versions]. The source of 17 QPR1 was published with that of QPR2 {#tbl-intro-versions}

Since Android 10 the names of desserts are internal; they survive in the source, where `CinnamonBun`
is Android 17 and `Baklava` is Android 16. After "V", Google restarted the alphabet for the letters
of the build IDs: `B` for 16, `C` for 17.

A [QPR]{.idx key="QPR (quarterly platform release)"} is a *quarterly platform release*: an update of the
current version with fixes and new functions, not only security patches. Three QPRs come between two versions. Since
the sources are published only in the second and fourth quarters, a manufacturer that works from
AOSP sees two points per year: the new version and its QPR2.

## What each version changed under the applications {#sec-intro-changes}

Lists of new features usually describe the screen of the user. [Table](#tbl-intro-changes) keeps what matters for
those who build the system. It also helps to date a document: a tutorial that mounts `/system` in
read-write, or that writes a HAL with `hw_get_module()`, describes a system of before 2017.

| Version | For those who build devices | Chapter |
|:----------|:--------------------------------------------------------------------|:-------------------|
| 1.5 (2009) | The NDK: native code in applications | [22](#ch-bionic) |
| 2.2 (2010) | A JIT compiler in Dalvik [@intro-froyo] | [27](#ch-art) |
| 2.3 (2010) | ext4 replaces YAFFS on the first devices with eMMC [@intro-ext4] | [59](#ch-flash) |
| 4.1 (2012) | Drawing synchronized by VSYNC, triple buffering [@intro-jb] | [40](#ch-graphics) |
| 4.2, 4.3 | Several users; SELinux installed, permissive [@intro-jb; @intro-selinux] | [49](#ch-selinux) |
| 4.4 (2013) | ART as an option; verified boot with dm-verity; devices with 512 MB [@intro-kitkat] | [51](#ch-keys) |
| 5.0 (2014) | ART replaces Dalvik; 64 bits [@intro-lollipop]; SELinux enforced everywhere | [27](#ch-art) |
| 6.0 (2015) | Permissions asked at run time; Doze [@intro-marshmallow] | [48](#ch-security) |
| 7.0 (2016) | File-based encryption; verified boot enforced; JIT guided by profiles; A/B updates | [53](#ch-updates) |
| 8.0 (2017) | Treble: `/vendor`, HIDL, VNDK; Android Verified Boot 2.0 [@intro-avb] | [26](#ch-hal) |
| 9 (2018) | Hidden APIs restricted; signatures with key rotation [@intro-pie] | [33](#ch-packages) |
| 10 (2019) | APEX and Mainline; dynamic partitions; HIDL deprecated for AIDL | [13](#ch-images) |
| 11 (2020) | HALs in AIDL; first Generic Kernel Image; Virtual A/B | [56](#ch-kernel) |
| 12 (2021) | GKI required with 5.10; Rust in the platform; dma-buf heaps [@intro-12] | [56](#ch-kernel) |
| 13 (2022) | `init_boot`; Android Virtualization Framework; HALs of graphics and camera in AIDL [@intro-13] | [52](#ch-avf) |
| 14 (2023) | Audio HAL in AIDL; hypervisor modules of the vendor [@intro-14] | [41](#ch-audio) |
| 15 (2024) | Pages of 16 KB; VNDK deprecated; Virtual A/B version 3 [@intro-15] | [22](#ch-bionic) |
| 16 (2025) | Generic Bootloader; windows on a desktop; minor SDK versions [@intro-16] | [17](#ch-boot) |
| 17 (2026) | Kernel 6.18; ION removed from the contract; memory limits per application and the daemon `mmd`; software-defined vehicle [@intro-17] | [32](#ch-memory) |

: What each version changed for platform developers {#tbl-intro-changes}

Two trends explain the whole table. The first one is *separation*: every few years, a part of the
system that was compiled together becomes a module with a frozen interface, so that it can be updated
alone. [Chapter 2](#sec-arch-separations) shows the three separations on the device. The second one is *distrust*:
encryption, verified boot, SELinux, then virtual machines each remove one thing that the rest of the
system had to believe.

## What AOSP contains, and what it does not {#sec-intro-border}

AOSP builds a complete system. The device of this book runs only software compiled from it: a
launcher, the settings, a telephone, a browser engine, 153 packages in all. One can put it in a
product tomorrow. Four families of things are nevertheless missing, and they represent most of the
work and of the cost of a product.

| Missing | Where it comes from | Consequence without it |
|:--------------------------|:-----------------------------------|:------------------------------------------|
| [Drivers and firmware]{.idx key="AOSP!what is missing"}: GPU, modem, Wi-Fi, camera, DSP | The board support package (BSP) of the processor vendor | A generic screen, or none; AOSP contains reference HALs and those of virtual devices |
| Bootloader and trusted environment | Processor vendor; Trusty and a generic bootloader exist in AOSP | No verified boot, no hardware keys |
| [Google Mobile Services]{.idx} (GMS) | Google, under a separate license, for certified devices | No Play Store, Maps, or push messages (FCM); location without network assistance; no Play Integrity |
| Codecs, DRM, certifications | Patent holders, Widevine, operators, authorities | Some media refused; no sale in some countries or networks |

: What is not in AOSP {#tbl-intro-missing}

The absence of [GMS]{.idx key="Google Mobile Services"} is the one that surprises the most. Many applications of the market call
the libraries of Google Play services: on a device without them, they start and then fail, or refuse
to start. For a dedicated device (a terminal, a machine, a kiosk), whose applications are known in
advance, this is not a difficulty. For a device that must run "any Android application", it decides
the project: read [chapter 3](#sec-eco-compatibility) before the first line of code.

You can look at the border on a running device: nothing that belongs to the GMS is there.

```console
$ adb shell pm list packages | wc -l
153
$ adb shell pm list packages | grep -E "gms|vending"
$
```

## Who makes what {#sec-intro-chain}

![Who provides which part of a product](figures/ch01-chain.pdf){#fig-intro-chain width=78%}

[Figure](#fig-intro-chain) shows the path of the software. The Android project imports a long-term Linux kernel and
several hundred libraries, adds its own code, and publishes a tag. The processor vendor ports this
tag to its reference board and delivers the result, often on top of a chosen version that it will
support for a limited time. The device manufacturer joins the two, adds its product, signs
everything with *its* keys, and is responsible for the updates.

Three terms return in all the documents of Android. The [OEM]{.idx} (*original equipment
manufacturer*) sells the device under its name. The [ODM]{.idx} (*original design manufacturer*)
designs it and often builds it. The [SoC vendor]{.idx} makes the processor (*system on a chip*).
Partitions, HALs, and SELinux rules are divided between them, and so are the delays: a security fix
crosses the whole chain before it arrives on a device. That is why the life of a product is mostly
decided by the BSP that it is based on, more than by Android itself.

An embedded product changes this picture on one point: the same team is often the OEM, the ODM, and
the author of the only application. It may modify everything. The advice of this book is to modify
as little as possible outside of its own partition (`/product`, `/vendor`, or `/odm`), because every
change in `/system` must be merged again twice a year.

::: {.history title="From the 2014 course"}
In 2014, an embedded Android was the port of a community (Rowboat for the BeagleBone, Linaro for
others) on Android 2.3 to 4.4: a few patches to the kernel, a directory in `device/`, and a rebuild
of everything. A manufacturer who wanted the next version started again. The compatibility between the
framework and the hardware code of an older version did not exist before Android 8. Today a test of
this compatibility is part of the certification.
:::

## Following the book on a device {#sec-intro-device}

Everything that this book prints was run on [Cuttlefish]{.idx}, a virtual device of AOSP: the build
`CP4A.261205.010` of Android 17 QPR2, for a phone with an x86_64 processor, in the variant
`userdebug`, which allows root. [Chapter 14](#ch-running) installs it in a few minutes on a Linux
machine with KVM, without compiling anything. The commands that need root are marked by `su root` or run through
`cvd.sh sh`. Cuttlefish has real partitions, a real verified boot, an SELinux policy in
enforcing mode, and AIDL HALs, so that almost every mechanism of the book can be observed on it. It has no real modem, no
camera sensor, no secure element, and no manufacturer key: the text says so where it matters.

The first commands to try on any device give its identity:

```console
$ adb shell uname -r
6.18.32-android17-5-g7db742ad9d16-ab16041044
$ adb shell getprop ro.product.name
aosp_cf_x86_64_only_phone
$ adb shell getprop ro.product.cpu.abilist
x86_64,arm64-v8a
$ adb shell getprop ro.build.fingerprint
```

The kernel says that it is a Generic Kernel Image: version 6.18.32 of Linux, branch `android17`,
generation 5 of its module interface. The list of ABIs has a surprise: this x86_64 system also runs programs
for ARM, through a [binary translator]{.idx key="native bridge"} that ART calls for the native
libraries of applications.

::: exercises
1. On your own telephone or on Cuttlefish, read `ro.build.version.sdk_full`, `ro.vendor.api_level`,
   and `ro.board.first_api_level` or `ro.product.first_api_level`. Which version did the device launch
   with? What does a vendor API level older than the version of Android tell you?
2. `adb shell getprop ro.build.version.known_codenames` prints a list. Which version is
   `Sv2`? Which entry is Android 17? Why is a code name useless to compare two versions?
3. An application must call a method that appeared in 36.1. Write the test in Java. What happens if
   it tests `SDK_INT >= 36` instead?
4. Count the repositories of each top-level directory in the manifest of a release
   (`repo manifest -r`, or the file `manifest_*.xml` of a build on ci.android.com). Which share is
   external code?
5. You receive a document that says: "copy your HAL to `/system/lib/hw` after
   `adb remount`, and add your card reader to `/system/etc/vold.fstab`". Which versions can it
   describe? Give two reasons from [the table of changes](#tbl-intro-changes).
6. A customer asks for a tablet that shows their web page, and "the Play Store, in case". List what
   the second half of the sentence adds to the project.
:::
