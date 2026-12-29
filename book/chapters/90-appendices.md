```{=latex}
\appendix
```

# From the 2014 Slides to This Book {#app-slides}

The course of 2014 has 626 slides. This table says where each subject is now, and what has changed since then.

Slides | Subject in 2014 | Now | What changed
---|-------|----|--------
1–12 | title, schedule, training plan, BeagleBone board | preface | the labs run on Cuttlefish with Android 17, no board is necessary
11–12 | BeagleBone board, pins and layout | [chapter 60](#ch-porting) | how to choose a board in 2026: support of the SoC vendor, kernel branch, GPU; the labs use a virtual device
13–21 | features, user experience, history, releases until 4.4 | [chapter 1](#ch-intro) | 24 more API levels, quarterly releases, what each version changed for the system
22–27 | market, screen sizes, Open Handset Alliance | [chapter 1](#ch-intro), [chapter 3](#ch-ecosystem) | figures of 2026; the source is published twice a year and developed inside Google
28–34 | licenses, brand, Google applications, stores, Oracle against Google | [chapter 3](#ch-ecosystem), [chapter 66](#ch-roms) | decision of the Supreme Court in 2021, OpenJDK, SBOM, developer verification
33 | alternative application stores | [chapter 66](#ch-roms) | signatures, F-Droid format, developer verification, registered stores; the store of Amazon left Android phones in 2025
34–40 | dispute between Oracle and Google, compatibility documents and tests, tools | [chapter 48](#ch-security) | the Supreme Court decided in 2021; the CDD now contains a long chapter of security requirements
35–37 | requirements, CDD, CTS | [chapter 3](#ch-ecosystem) | VTS, GTS, Mainline, and the obligations of the European Union
38–45 | tools, from `javac` to DEX, debugging | [chapter 4](#ch-apps), [chapter 5](#ch-app-formats), [chapter 61](#ch-debugging), [chapter 62](#ch-tracing) | D8 and R8, APK signatures v2 to v4, Perfetto in place of DDMS and Traceview
40–42 | SDK tools, `apkbuilder`, `dx`, from `javac` to DEX | [chapter 5](#ch-app-formats) | `aapt2`, D8 and R8, `apksigner`, App Bundles, splits
46–61, 67–68 | concepts, components, intents, life cycle, manifest, RPC, resources | [chapter 4](#ch-apps), [chapter 2](#ch-arch) | background limits, foreground service types, explicit intents, state restored after a kill
55–61 | remote calls: SysV IPC, sockets, Binder and AIDL, with an example of a service | [chapter 24](#ch-binder), [chapter 25](#ch-aidl) | driver in C or Rust, binderfs, four languages, versions, NDK library, RPC on sockets
62–66 | framework, storage, permissions, native development | [chapter 4](#ch-apps), [chapter 48](#ch-security) | permissions at run time, scoped storage, NDK with CMake
64–65 | data storage; security by UID, GID, and permissions; decisions by certificates and prompts | [chapter 48](#ch-security) | SELinux, seccomp, a MCS category for each application, permissions at run time, roles, app-ops
69–73 | architecture of a system, "what is Android?" | [chapter 2](#ch-arch) | the layers of the running device, measured
74–85 | system startup, from the bootloader to the launcher | [chapter 17](#ch-boot), [chapter 20](#ch-bootcomplete) | verified boot, two stages, slots, modules, phases, storage by user
87 | androidisms: wakelocks, low memory handler, Binder, ashmem, RAM console, logger | [chapter 56](#ch-kernel), [chapter 23](#ch-daemons) | `lmkd`, `memfd`, pstore, and `logd` replace the patches; Binder is in the mainline kernel
87–90 | androidisms: wakelocks, low memory handler, Binder, ashmem; hardware support, native user space | [chapter 57](#ch-android-kernel) | the difference with Linux is measured on the sources; most mechanisms are in Linux or replaced; vendor hooks, DMA-BUF heaps, PSI, BPF
88 | hardware support through `libgps.so`, `liblights.so`, `libaudio.so`, and sockets | [chapter 26](#ch-hal) | one process for each HAL, AIDL interfaces
88 | hardware support by subsystem: Bluetooth, GPS, Wi-Fi, lights, sensors | [chapter 44](#sec-net-wifi), [chapter 46](#ch-sensors) | every program or library of the table is replaced: a module of its own for Bluetooth and Wi-Fi, an AIDL HAL in its own process for the others
89–90 | native user space: directories, Bionic, toolbox, daemons | [chapter 22](#ch-bionic), [chapter 23](#ch-daemons) | runtime APEX, namespaces, toybox, about ninety services
90 | daemons of the native user space | [chapter 44](#ch-connectivity), [chapter 45](#ch-telephony), [chapter 47](#ch-storage) | `rild` is no longer a part of the platform; `netd` keeps the routes and the DNS marks, BPF does the rest
91–92 | Dalvik, DEX files | [chapter 27](#ch-art), [chapter 28](#ch-dex) | ART since Android 5.0; interpreter, JIT, and profiles; history and formats in their own chapter
93 | JNI | [chapter 27](#ch-art) | `@FastNative`, `@CriticalNative`, CheckJNI, no hidden interfaces
94–96, 261–266 | list of the services, `getSystemService()`, logcat and dumpsys on the system server | [chapter 30](#ch-system-server) | about two hundred services; `system_server` in a separate log buffer; Watchdog
97–98, 268–269 | activity manager, start of an application from the launcher | [chapter 31](#ch-am), [chapter 29](#ch-zygote) | tasks belong to another service; the start is a transaction; an example prints the real times
99–100 | Binder, `/proc/binder` | [chapter 24](#ch-binder) | `/dev/binderfs/binder_logs`, separate contexts, freezing, notifications
101, 287–288 | HAL: `gps.h`, `lights.h`, `sensors.h`, `ril.h` | [chapter 26](#ch-hal) | HIDL, then AIDL; VINTF manifests; the old form remains only in a few libraries
102 | the applications of AOSP | [chapter 38](#ch-customizing), [chapter 33](#ch-packages) | many have become modules, or have only a minimal version in AOSP
103 | contents of the part on AOSP | [chapter 9](#ch-source) to [chapter 14](#ch-running) | six chapters, with Soong, release configurations, dynamic partitions, and Verified Boot
104 | proxies for the shell, git, and apt | [chapter 9](#sec-source-download) | HTTPS only; the `git://` protocol is no longer served
105–106 | directories of the course and environment variables | [chapter 9](#ch-source), [chapter 10](#sec-build-lunch) | no `JAVA_HOME`: the JDK and the compilers are in the tree
107–108 | the repo tool and its commands | [chapter 9](#sec-source-download) | partial clones, superproject, trunk branches; Python 3
109 | installation of the Java SDK 6 or 7 | [chapter 10](#ch-build) | not necessary: prebuilt OpenJDK in `prebuilts/jdk`
110 | adb and fastboot from a package archive | [chapter 15](#ch-adb) | packages of the distributions, platform-tools, or the tree
111 | git information in the prompt | not kept | personal configuration, without relation to Android
112 | packages required on Ubuntu 12.04 | [chapter 9](#ch-source) | short list of packages; 400 GB of disk and 64 GB of memory
113 | mirror of the source | [chapter 9](#sec-source-download) | mirror by manifest, or `--reference`; partial clones make it less necessary
114–116 | manifest, `repo init`, `repo sync` | [chapter 9](#sec-source-manifest) | 1089 projects; publication twice a year; `android-latest-release`
117, 126 | ccache and its monitoring | [chapter 10](#sec-build-speed) | not in the tree any more; still possible with `CCACHE_EXEC`; remote execution
118–120 | directories of the tree, Java and open-source packages | [chapter 9](#sec-source-layout) | `packages/modules`, `system/`, Rust crates; `dalvik/` nearly empty, replaced by `art/`
122–124 | `envsetup.sh`, `lunch`, `make`, `emulator` | [chapter 10](#sec-build-lunch), [chapter 14](#sec-running-cuttlefish) | three parts in the name, `m`, Cuttlefish
125, 139 | results of the build, output images | [chapter 13](#sec-images-list) | `init_boot`, `vendor_boot`, `super`, `vbmeta`; EROFS instead of YAFFS2 and ext4
127–128 | targets of make | [chapter 10](#sec-build-outputs) | `m nothing`, `m dist`, `m sync`, targets for each module and image
129–134 | `godir`, `cgrep`, `jgrep`, `mmm` | [chapter 9](#sec-source-work), [chapter 10](#sec-build-outputs) | the same functions, with `gomod`, `outmod`, `refreshmod`, and the code search on the web
135 | faster builds: processor, memory, SSD, ccache | [chapter 10](#sec-build-speed) | Siso, remote cache, smaller builds, measures with `build.trace.gz`
138 | architecture of the build system: one non-recursive make | [chapter 10](#sec-build-stages) | Soong, Kati for the products only, Ninja or Siso
140–141 | interaction with the target, fastboot | [chapter 15](#ch-adb) | fastboot in the bootloader and in the recovery, slots, logical partitions, `flashall` guided by `fastboot-info.txt`
142–145 | adb, `ADBHOST`, `adb tcpip`, `/proc/config.gz` | [chapter 15](#ch-adb) | `ADBHOST` is gone; `adb connect`, pairing with TLS, mDNS, `exec-out`, incremental installation; the reference cards of `refcards/`
146–149 | generation of an SDK and an NDK, toolchains, uClibc | [chapter 16](#ch-sdk) | stubs from metalava and from `.map.txt` files; the NDK has its own manifest and `checkbuild.py`; no other C library is necessary
150–154 | CTS: launch and content | [chapter 64](#ch-testing) | Tradefed, modules, `atest`, VTS, CTS on GSI
150–154 | Compatibility Test Suite 4.x, `cts_host`, plans, areas | [chapter 64](#ch-testing) | CTS 17 with Trade Federation: 1,246 modules, filters, retry, waivers; VTS, STS, tests of the product, a night of tests
155–162 | adding a device: `AndroidProducts.mk`, `BoardConfig.mk`, `vendorsetup.sh`, `build.prop` | [chapter 12](#ch-products) | `COMMON_LUNCH_CHOICES`, inheritance checked, release configuration, partitions; checked with the real product configuration
163–166 | adding an application, `Android.mk` | [chapter 11](#sec-bp-java) | `android_app` in `Android.bp`, `system_ext`, privileged permissions
167 | overlay of resources at build time | [chapter 12](#sec-products-overlays) | runtime resource overlays, `overlayable`, themes
168–171 | adding a native tool, a daemon, a library | [chapter 11](#sec-bp-native) | `cc_binary`, `rust_binary`, variants for partitions, tests, SELinux domain
172–185 | kernel image in the tree (only this part) | [chapter 13](#sec-images-boot) | GKI in `boot.img`, modules in `vendor_boot` and `*_dlkm`; the rest is in [chapter 56](#ch-kernel)
172–185 | selecting, configuring, compiling, installing a kernel | [chapter 56](#ch-kernel) | common kernels and GKI, modules of the vendor, frozen interface, Kleaf and DDK, configuration fragments
186–196 | an embedded Linux file system beside Android | [chapter 2](#ch-arch), [chapter 67](#ch-choosing) | containers and virtual machines instead of `/lib` and `/system` side by side
186–204 | root file system by hand, workspace, glibc, uClibc | [chapter 58](#ch-linux-basics) | history: the comparison of the two user spaces remains; Yocto and Buildroot do the work
197–212 | glibc, uClibc, BusyBox and their configuration | [chapter 22](#ch-bionic), [chapter 23](#ch-daemons) | replaced here by a comparison of Bionic, glibc, and musl measured on the device, and of toybox with BusyBox
205–206 | kernel modules, device files | [chapter 56](#ch-kernel), [chapter 58](#ch-linux-basics) | `system_dlkm` and `vendor_dlkm`, `ueventd` in place of `mknod`
207–217 | BusyBox, distributions, crosstool-ng | [chapter 58](#ch-linux-basics) | toybox; Clang and the NDK in place of a toolchain made at home
213–217 | building a cross-compiler, `crosstool-ng`, Buildroot | [chapter 16](#ch-sdk) | the compiler is a prebuilt Clang, and the NDK for programs outside of the tree
218–222 | layout of the root directory, `/system`, `/data` | [chapter 13](#sec-images-list) | partitions `product`, `system_ext`, `odm`, `/apex`; no `/cache`; users in `/data/user`
223–224 | architecture and file systems, templates of the build | [chapter 11](#ch-androidbp), [chapter 13](#ch-images) | the partition is a property of the module
223–228 | architecture and file systems, default owners, `adb`, shell | [chapter 48](#ch-security), [chapter 49](#ch-selinux) | the owners are in `config.fs`; each file has a label too; the user of `adb` has a domain, `shell`
225–227 | adb: use, network, Wi-Fi | [chapter 14](#sec-running-adb), [chapter 15](#ch-adb) | wireless debugging with TLS and pairing; protocol explained with two programs
228–231 | command line, toolbox, BusyBox | [chapter 23](#ch-daemons) | toybox and mksh
232–235 | init, configuration files, global properties | [chapter 19](#ch-initrc), [chapter 12](#sec-products-props) | `.rc` files beside each program, typed properties
232–233 | `init`, tasks and process | [chapter 18](#ch-init) | separate stages, SELinux, namespaces, subcontexts
234, 378 | `init.rc`, commands, services | [chapter 19](#ch-initrc) | imports by partition, on-demand services, capabilities, restart rules
235–236 | global properties | [chapter 19](#ch-initrc) | labels, one file by context, `/data/property/persistent_properties`
237–238 | `ueventd` and `ueventd.rc` | [chapter 19](#ch-initrc) | the same program as `init`, parallel coldboot, module loading
239, 247, 353–354 | boot logo and boot animation | [chapter 20](#ch-bootcomplete), [chapter 38](#ch-customizing) | the logo belongs to the bootloader; the format of the animation is the same
240–242 | Bionic, `/system/lib`, `BUILD_TINY_ANDROID` | [chapter 22](#ch-bionic) | the smallest system is now Microdroid
243, 260 | the chapters on the framework | Part V | the same order: start, commands, daemons, services, HALs
243–246 | kickstarting the framework, zygote, system services | [chapter 29](#ch-zygote), [chapter 30](#ch-system-server) | native zygote, application zygote, process pool; services in the modules
244–246, 249 | start of the framework, persistent applications, home | [chapter 20](#ch-bootcomplete) | Direct Boot, fallback home, restrictions on `BOOT_COMPLETED`
248 | optimization of DEX files | [chapter 27](#ch-art), [chapter 28](#ch-dex) | `dexopt` has disappeared: verification, profiles, `dex2oat`
248 | DEX optimization at the first boot | [chapter 27](#ch-art) | compiled during the build, then by `artd` with profiles when the device is idle
249 | start of the applications | [chapter 31](#ch-am) | stopped state, limits in the background
250–251 | utilities: `service`, `dumpsys`, `am`, `pm`, `svc`, `rawbu` | [chapter 23](#ch-daemons) | scripts around `cmd`; `rawbu` has disappeared
250–251 | `am`, `pm`, `dalvikvm`, `dexdump` | [chapter 31](#ch-am), [chapter 33](#ch-packages), [chapter 28](#ch-dex) | tables of the commands; `pm` is the package manager, and not the power manager as on the slide
252–259 | `servicemanager`, `installd`, `vold`, `netd`, `rild`, `keystore` | [chapter 23](#ch-daemons) | Binder instead of text sockets, own users, capabilities, `keystore2` in Rust
255 | vold: mounts and formats volumes | [chapter 47](#sec-storage-vold) | also the encryption keys, the checkpoints, FUSE, and the maintenance of f2fs
256 | netd | [chapter 44](#sec-net-kernel) | configured by `ConnectivityService`; firewall and counters are BPF programs of the Connectivity module
257 | rild and the Radio Interface Layer | [chapter 45](#sec-tel-hal) | socket, then HIDL, then a set of AIDL interfaces; a modem simulator to try them
259 | `keystore`, a store of key-value pairs for the network | [chapter 51](#ch-keys) | Keystore 2 in Rust, KeyMint in the TEE, attestation; Verified Boot and encryption are mandatory
264 | logcat of the system server, with TelephonyRegistry | [chapter 45](#sec-tel-debug) | the radio has its own log buffer, and `TelephonyRegistry` its dump
267, 270 | inside the services, package manager | [chapter 33](#ch-packages) | sessions, separate permission service, binary XML
268–270 | activity and package managers | [chapter 31](#ch-am), [chapter 33](#ch-packages), listed in [chapter 36](#ch-catalog) | tasks under the window manager, permissions with roles, Binder in every step
271, 316, 333–336 | window manager, walkthrough of the display of an activity | [chapter 34](#ch-windows) | one tree of containers, layers owned by `SurfaceControl`, animations by SystemUI
272, 351 | notification manager, toasts | [chapter 36](#ch-catalog) | permission, channels, assistant and listeners
273, 367 | power manager, wake locks, alarms | [chapter 35](#ch-power) | suspend service, Doze, standby buckets, exact alarms with a permission
274–278 | network, storage, location, status bar, backup | [chapter 36](#ch-catalog), [chapter 44](#ch-connectivity) | modules, `vold` by Binder, restricted API
274 | NetworkManagementService, its socket to netd | [chapter 44](#sec-net-kernel) | Binder interface `INetd`; the service lost nearly all its functions
278 | list of the services, end | [chapter 41](#sec-audio-service), [chapter 46](#ch-sensors) | audio, sensors, location and USB services with their present role
278–284 | backup manager; a system service of our own | [chapter 49](#ch-selinux) | the service also needs a domain, labels, and a line in `service_contexts`; without them it does not start
279–286, 293–298 | adding a system service, its manager, and its application | [chapter 37](#ch-new-service) | a class loaded by a resource without a patch, SELinux labels, permission, shared library instead of a modified SDK
287–288 | hardware abstraction layer | [chapter 26](#ch-hal) | AIDL services instead of `hw_module_t`
288 | HAL headers: gps.h, lights.h, sensors.h, ril.h | [chapter 46](#ch-sensors), [chapter 45](#sec-tel-hal) | AIDL interfaces in `hardware/interfaces`
289–292, 299–305 | customization: boot screen, status bar, APN, bookmarks, themes | [chapter 38](#ch-customizing) | runtime overlays, configuration files, carrier configuration; Browser and Email have left AOSP
299 | removal of the signal icon in the status bar | [chapter 45](#sec-tel-product) | not necessary: a product without telephony does not declare the feature
306–315, 353–355 | tour of the user interface, start of the system | [chapter 34](#ch-windows), [chapter 20](#ch-bootcomplete) | SystemUI, launcher, and transitions; SurfaceFlinger still starts the animation
308 | not covered: Stagefright, camera, DRM | [chapter 42](#ch-media), [chapter 43](#ch-camera) | now two chapters, with programs for each subject
317–332, 337–345, 581–600 | display hardware, composer, SurfaceFlinger, OpenGL | [chapter 40](#ch-graphics) | DRM/KMS, composer3, fences, BLAST, Vulkan and ANGLE; `egl.cfg` and `libagl` have disappeared
334–335 | walkthrough of the start of an activity | [chapter 31](#ch-am) | `ClientTransaction`, `ActivityTaskManagerService`; the window part is in [chapter 34](#ch-windows)
346 | input layer | [chapter 34](#ch-windows) | still `evdev` and no HAL, but a longer chain, with classification and a policy in Rust
347–352, 366, 368–370 | launcher, status bar, wallpaper, widgets, input methods, accounts, administrators | [chapter 34](#ch-windows), [chapter 36](#ch-catalog) | Launcher3, SystemUI in Compose, device owner instead of device administrator
356–372 | languages, special applications: persistent, sync, backup, input methods, `coreApp` | [chapter 4](#ch-apps), [chapter 6](#ch-languages), [chapter 8](#ch-kotlin) | Kotlin is the first language, `JobScheduler` replaces most of the special forms
356–359, 371 | running code, components, core applications | [chapter 4](#ch-apps), [chapter 39](#ch-system-apps) | `coreApp` still exists, `persistent` is for the platform only
357 | programming languages: Java, C, web pages in WebKit, C# with Mono, "any language with a Linux compiler" | [languages](#ch-languages), [cross-platform frameworks](#ch-cross-platform) | Kotlin and Rust, .NET without Mono, WebView based on Chromium, official Python and Swift, frameworks with their own renderer
361–363, 371 | foreground services, persistent and core applications | [chapter 31](#ch-am) | types and time limits of the foreground services; `coreApp` has almost no effect
373–377, 379 | writing native utilities, daemons, and libraries, `Runtime.exec()`, `app_process`, Korn shell | [chapter 23](#ch-daemons), [chapter 11](#ch-androidbp) | `Android.bp`, a SELinux domain required, no execution from the data directory of an application
375–376 | utilities in Java with `app_process`, ways to write a service | [chapter 27](#ch-art), [chapter 37](#ch-new-service) | complete example with AIDL, build without the platform
380–382 | JNI library in an application, JAR from Eclipse, SDK add-on | [chapter 5](#ch-app-formats) | libraries mapped from the APK, AAR and Maven, `java_sdk_library`, static shared libraries
382 | SDK add-ons | [chapter 16](#ch-sdk) | the format still works and the example installs one; stubs in a Maven repository replace it
383–396 | host and target, Eclipse and the AOSP sources | [chapter 61](#ch-debugging) | Android Studio for Platform; the class path by hand is history
389 | getting AOSP "from Google or otherwise" | [chapter 9](#ch-source), [chapter 66](#ch-roms) | several manifests on one server, publication twice a year, mirrors
397–403 | schedtop, procrank, dumpsys, logcat, `am`, `pm` | [chapter 61](#ch-debugging), [chapter 63](#ch-performance) | which tools still exist; bugreport analyzed with a program
404–417 | DDMS, gdbserver and gdb, JTAG | [chapter 61](#ch-debugging) | JDWP with `jdb`, `lldb-server`, tombstones, minidebuginfo; debugging of threads works
418–425 | logging, ftrace, systrace, atrace | [chapter 62](#ch-tracing) | Perfetto and SQL, simpleperf, heapprofd, BPF; systrace is removed
426–427 | benchmarks, summary of the tools | [chapter 63](#ch-performance) | a method with intervals; which programs of the list still exist; cost of the elementary operations, measured
428 | strace, debuggerd, tombstones, ANR traces | [chapter 61](#ch-debugging) | tombstone read line by line, GWP-ASan, MTE, pstore after a panic
429–430 | limits of AOSP | [chapter 3](#ch-ecosystem), [chapter 67](#ch-choosing) | costs of a fork measured by the merges, comparison tables with sources
431–444 | forks (CyanogenMod, Replicant, MIUI), ports (PlayBook, BlueStacks, Alien Dalvik), mods, melds | [chapter 65](#ch-variants), [chapter 66](#ch-roms), [chapter 67](#ch-choosing) | LineageOS follows CyanogenMod, Waydroid and virtual machines replace the ports; a glibc program is run on Android
432–436 | forks: CyanogenMod, Replicant, MIUI | [chapter 66](#ch-roms), [chapter 65](#ch-variants) | LineageOS, GrapheneOS, CalyxOS, /e/OS; Replicant has made no release since 2022
443–444, 448–451 | modifications, headless Android, TinyAndroid | [chapter 38](#ch-customizing), [chapter 66](#ch-roms) | `BUILD_TINY_ANDROID` has disappeared, `core_no_zygote.mk`, null display of the composer
445–447 | headless Android, `BUILD_TINY_ANDROID`, "why don't you just use embedded Linux?" | [chapter 65](#ch-variants), [chapter 67](#ch-choosing) | three meanings of headless, native products in the tree, measured memory, containers and hypervisors
453–473 | MTD, mtd-utils, NAND, CFI flash | [chapter 59](#ch-flash) | raw flash in one section: the GKI has no MTD; eMMC and UFS instead
474–476 | disks, swap | [chapter 59](#ch-flash), [chapter 57](#ch-android-kernel) | dynamic partitions; swap in compressed memory (zram)
477–496 | choice of a file system, CRAMFS, ROMFS, SquashFS, UBIFS, JFFS2, RAM disks, tmpfs | [chapter 59](#ch-flash) | ten images measured; EROFS for the system, f2fs for the data
497–500 | live updates: `rsync`, packages, `netflash` | [chapter 53](#ch-updates), [chapter 54](#ch-ota), [chapter 55](#ch-apex) | complete images in a second slot, or a snapshot; signed, tested by the bootloader, with an automatic way back; modules between two versions
497–500 | live updates: rsync, packages, netflash | [chapter 59](#ch-flash) | snapshots, APEX modules, Virtual A/B
501–531 | kernel: history, sources, processes, memory, interrupts, locks | [chapter 58](#ch-linux-basics) | reduced to what a driver needs: contexts, locks, the device model
532–535 | start of the kernel on a PowerPC board | [chapter 60](#ch-porting) | U-Boot, `boot` image v4, first stage of `init`
536–538 | kernel failure, panic handler | [chapter 61](#ch-debugging) | pstore, boot reason, DropBox: a real panic on the virtual device
539–563 | drivers: character, block, network, MTD, framebuffer; time, memory, interrupts, `printk` | [chapter 58](#ch-linux-basics) | a complete driver for Linux 6.18 with its test; table of the removed functions; use a subsystem first
564–580 | quick introduction to Java | [appendix E](#app-java) | generics, lambdas, records, threads and locks of the platform, Kotlin; the list of the packages of Java SE is dropped
585–587 | Ethernet: state tracker, manager, service | [chapter 44](#sec-net-ethernet) | written by the vendors in 2014; today `EthernetService` in the Tethering module, configured by an overlay
588, 613–619 | Bluetooth: BlueZ, then Bluedroid | [chapter 44](#sec-net-bluetooth) | the stack is a module, partly in Rust, in one process
589, 612 | Wi-Fi: state machines and wpa_supplicant | [chapter 44](#sec-net-wifi) | the service is a module; HALs for the chip, the supplicant and the access point
590–592 | camera: camera2 model, pipeline, camera service | [chapter 43](#ch-camera) | the model of 2014 is the only one left; `cameraserver` and the HAL are two processes
593–596 | media: libmedia, Stagefright, OpenMAX | [chapter 42](#ch-media) | OMX is gone; Codec2, extractors and codecs in sandboxed processes
597–601 | audio: AudioFlinger, effects, HAL, TinyALSA | [chapter 41](#ch-audio) | `audioserver`, AAudio, an AIDL HAL with a state machine, policy in the HAL configuration
603–610 | diagrams of the DEX format | [chapter 28](#ch-dex) | drawn again from the source, versions 035 to 041, and the files `.vdex`, `.odex`, `.art`, `.prof`, `.dm`, `.sdm`
610 | MediaCrypto and the DRM plug-in | [chapter 42](#sec-media-drm) | the plug-ins are HAL services; ClearKey as a complete example
620–621 | NFC: dispatch of a tag, libraries | [chapter 44](#sec-net-others) | the service is an updatable module
622–626 | resources, books | [useful links](#app-links), [bibliography](#bibliography-page) | all the links were checked in December 2026

: The original slides and this book {#tbl-slides}

## The prerequisites of Android development {.unnumbered}

The second set has 111 slides, most of them a single diagram.

Slides | Subject in 2014 | Now | What changed
---|-------|----|--------
1–5 | architecture: layers, processes, components | [chapter 2](#ch-arch) | Treble separates the vendor from the system; more programs are modules
6–13, 16 | Dalvik, JAR and DEX, from Java to DEX | [chapter 27](#ch-art), [chapter 28](#ch-dex) | ART, D8 and R8; the comparison of the formats is made byte by byte
8, 43 | two services drawn with all their processes: location, a log service in Java and C | [chapter 2](#ch-arch), [chapter 25](#ch-aidl), [chapter 37](#ch-new-service) | the HAL is in its own process; `/dev/log` has disappeared
14, 34–36 | contents of an APK, build, signature | [chapter 5](#ch-app-formats), [chapter 4](#sec-apps-package) | `aapt2`, signatures v2 to v4, a debug certificate valid for 30 years
17–19 | history and versions until 4.4 | [chapter 1](#ch-intro) | 18 more API levels, minor versions of the SDK
20–27 | distribution of versions, sizes and names of the screens | [section on screens](#sec-apps-screens) | window size classes; only the graphics figures are still public
28 | distribution of OpenGL ES | [section on the devices in use](#sec-apps-dashboards) | OpenGL ES 3.2 nearly everywhere, and Vulkan
29 | Eclipse project | [chapter 4](#ch-apps), [chapter 5](#ch-app-formats) | Gradle or Soong; Eclipse ADT ended in 2015
30–33 | manifest, its elements, permissions | [elements of the manifest](#sec-apps-manifest-elements), [chapter 48](#ch-security) | `<queries>`, `<profileable>`, permissions at run time, `exported` required
37 | development for Android and for iOS | [the same path on an iPhone](#sec-apps-ios) | Swift; ART compiles on the device
38–42 | Java and C, NDK, JNI | [chapter 16](#ch-sdk), [chapter 27](#ch-art), [chapter 5](#ch-app-formats) | CMake, 64 bits, pages of 16 KB, libraries mapped from the APK
44–49 | boot, compared with Linux; order of the processes | [comparison](#sec-boot-compared), [chapter 17](#ch-boot), [chapter 20](#ch-bootcomplete) | verified boot, two stages, ramdisks, slots
50–54 | life of an activity, saved state | [callbacks](#sec-apps-callbacks), [chapter 31](#ch-am) | the state is saved after `onStop()`
55–57 | life of a service | [started, bound, or both](#sec-apps-service-life), [chapter 31](#sec-am-services) | limits in the background, types of foreground services
58–63 | Binder: driver, service manager, proxy and stub | [chapter 24](#ch-binder), [chapter 25](#ch-aidl) | driver in Rust or C, stable AIDL, servers in four languages
64–70 | intents, results, authenticator | [intents](#sec-apps-intents), [results](#sec-apps-result), [authenticator](#sec-apps-authenticator) | Activity Result API, explicit intents for services, visibility of packages
71–74 | MediaCrypto and Widevine; comparison of the administration functions of six systems | [chapter 42](#sec-media-drm), [chapter 36](#ch-catalog), [chapter 48](#ch-security) | DRM plug-ins are HAL services; encryption, remote lock, and policies are now part of Android (device owner, work profile)
75–77 | media: Stagefright, OpenMAX, AudioFlinger | [chapter 42](#ch-media), [chapter 41](#ch-audio) | Codec2, processes without privileges
78–80 | camera: buffers, processing of the image | [chapter 43](#ch-camera) | HAL with requests and results, physical cameras
81–84 | accelerometer: the axes | [axes](#sec-sensors-axes), [chapter 46](#ch-sensors) | the same axes; events by shared memory
85–90 | RIL, `rild`, IMS | [chapter 45](#ch-telephony) | AIDL interfaces of the radio; voice on IMS only, in 4G and 5G
91–94 | Wi-Fi, Wi-Fi Direct | [chapter 44](#sec-net-wifi), [Wi-Fi Direct](#sec-net-p2p) | module, AIDL HALs, address of the group owner chosen at run time
95–101 | NFC: libraries, dispatch of a tag | [chapter 44](#sec-net-others), [dispatch](#sec-net-nfc-dispatch) | module, reader mode, confirmation of Web addresses
102–110 | Bluetooth: BlueZ, Bluedroid, profiles | [chapter 44](#sec-net-bluetooth), [profiles](#sec-net-bt-profiles) | one process, partly in Rust; LE Audio
111 | questions | | the exercises have [solutions](#app-solutions)

: The slides of the prerequisites and this book {#tbl-slides-prerequisites}

# Commands by Task {#app-commands}

All these commands were executed on the version described in this book. `#` marks those that need root (a `userdebug` build). The reference cards in `refcards/` contain more
options for each tool.

## Know the device {.unnumbered}

Question | Command
-----|----------
Which build? | `getprop ro.build.fingerprint`, `getprop ro.build.version.security_patch`
Which partitions, which slot? | `# lpdump`, `# dmctl list devices`, `# bootctl get-current-slot`
Which kernel, which modules? | `uname -a`, `lsmod`, `# zcat /proc/config.gz`
Which features does the device declare? | `pm list features`, `pm list libraries`
Which modules (APEX), which versions? | `pm list packages --apex-only --show-versioncode`
Screen size and density | `wm size`, `wm density` (the same with a value to change them, `reset` to undo)
Is SELinux enforcing? | `getenforce`
State of Verified Boot | `getprop ro.boot.verifiedbootstate`, `getprop ro.boot.flash.locked`

: Know the device {#tbl-cmd-device}

## Packages and applications {.unnumbered}

Question | Command
-----|----------
Which packages, where, which UID? | `pm list packages -f -U`, `pm path PACKAGE`
Everything about one package | `dumpsys package PACKAGE`
Who answers to an intent? | `cmd package resolve-activity --brief -a ACTION -c CATEGORY`
Start, stop, clear | `am start -W -n PACKAGE/.ACTIVITY`, `am force-stop PACKAGE`, `pm clear PACKAGE`
Send a broadcast, start a service | `am broadcast -a ACTION -p PACKAGE`, `am start-foreground-service -n ...`
Grant a permission, change an app-op | `pm grant PACKAGE PERMISSION`, `cmd appops set PACKAGE OP allow`
How was the code compiled? | `pm art dump PACKAGE`, `pm compile -m speed -f PACKAGE`
Overlays | `cmd overlay list`, `cmd overlay enable PACKAGE`
Who has a role? | `cmd role get-role-holders android.app.role.HOME`
Content of a provider | `content query --uri content://settings/global`

: Packages and applications {#tbl-cmd-packages}

## Processes and memory {.unnumbered}

Question | Command
-----|----------
Processes with their SELinux domain | `ps -AZ`, threads: `ps -AT`
Why is this process alive, or killed? | `dumpsys activity processes`, `dumpsys activity oom`, `dumpsys activity exit-info PACKAGE`
Tasks and activities on the screen | `dumpsys activity activities`, `am stack list`
Services, broadcasts | `dumpsys activity services PACKAGE`, `dumpsys activity broadcasts`
Memory of an application, of the system | `dumpsys meminfo PACKAGE`, `dumpsys meminfo`, `# showmap PID`
Memory pressure | `cat /proc/pressure/memory`, `dumpsys procstats --hours 1`
Stack traces of a native process | `# debuggerd -b PID`
Processor | `top -b -n 1 -m 10`, `# simpleperf record -p PID --duration 10`

: Processes and memory {#tbl-cmd-processes}

## Services and HALs {.unnumbered}

Question | Command
-----|----------
Which Binder services? | `service list`, `dumpsys -l`
Which one offers shell commands? | `cmd -l`, then `cmd NAME help`
Which process provides a service? | `dumpsys --pid NAME`
Which HALs does the device declare? | `# lshal`, `dumpsys android.hardware.power.IPower/default`
Services of `init` | `getprop \| grep init.svc`, `# setprop ctl.restart NAME`

: Services and HALs {#tbl-cmd-services}

## Subsystems {.unnumbered}

Subject | Command
-----|----------
Windows, input | `dumpsys window windows`, `dumpsys window displays`, `dumpsys input`, `input tap X Y`
Graphics | `dumpsys SurfaceFlinger --list`, `dumpsys gfxinfo PACKAGE`, `screencap -p FILE`, `screenrecord FILE`
Power | `dumpsys power`, `dumpsys batterystats --charged`, `dumpsys deviceidle`, `dumpsys thermalservice`
Alarms, jobs | `dumpsys alarm`, `dumpsys jobscheduler PACKAGE`, `cmd jobscheduler run -f PACKAGE ID`
Audio, camera, media | `dumpsys media.audio_flinger`, `dumpsys media.audio_policy`, `dumpsys media.camera`
Network | `dumpsys connectivity`, `dumpsys netstats`, `cmd wifi status`, `ip rule`
Telephony | `dumpsys telephony.registry`, `cmd phone help`
Sensors, location, USB | `dumpsys sensorservice`, `dumpsys location`, `dumpsys usb`
Storage | `sm list-volumes all`, `dumpsys mount`, `df -h`
Settings, flags | `settings list global`, `device_config list NAMESPACE`

: Subsystems {#tbl-cmd-subsystems}

## Logs, traces, updates {.unnumbered}

Subject | Command
-----|----------
Logs | `logcat -b all -d`, `logcat -b crash`, `logcat -s TAG`, `logcat -L` (before the last restart)
Denials of SELinux | `logcat -b events -d \| grep avc`, `# dmesg \| grep avc`
Everything for a colleague | `adb bugreport FILE.zip`
Crashes and other incidents | `dumpsys dropbox --print TAG`, `# ls /data/tombstones /data/anr`
System trace | `perfetto -o /data/misc/perfetto-traces/t -t 10s sched gfx view binder_driver`
Update | `# snapshotctl dump`, `# update_engine_client --status`
Restart | `reboot`, `reboot bootloader`, `reboot recovery`, `reboot fastboot`, `stop; start` (framework only, `#`)

: Logs, traces, updates {#tbl-cmd-logs}

# Identifiers, Files, and Properties {#app-tables}

## User identifiers {#sec-app-uids}

The names are fixed in `system/core/libcutils/include/private/android_filesystem_config.h`, because no file `/etc/passwd` exists.

UID or GID | Name | Used by
--:|:-----|----------
0 | `root` | `init`, `ueventd`, `vold`, `zygote`, a few daemons
1000 | `system` | `system_server`, applications of the platform
1001 | `radio` | telephony
1002 | `bluetooth` | Bluetooth
1010 | `wifi` | Wi-Fi HAL and `wpa_supplicant`
1013, 1046 | `media`, `mediacodec` | media servers, codecs
1017 | `keystore` | `keystore2`
1023 | `media_rw` | the files of the shared storage
1036 | `logd` | logs
1041, 1047 | `audioserver`, `cameraserver` | audio, camera
1053 | `webview_zygote` | parent of the renderers of WebView
1058 | `tombstoned` | reports of native crashes
1069 | `lmkd` | low memory killer
1073 | `network_stack` | network stack module
1081 | `virtualizationservice` | virtual machines
1082 | `artd` | compilation of applications
2000 | `shell` | `adb shell`
2900–2999, 5000–5999 | `oem_NNNN` | free for the manufacturer
3003 | `inet` | group: may open Internet sockets
3009 | `readproc` | group: sees the processes of others in `/proc`
9997 | `everybody` | group shared by all applications of a user
10000–19999 | `u0_a0`... | one for each application
20000–29999 | `u0_a0_cache`, SDK sandbox | group of the caches; processes of the SDK sandbox
50000–59999 | `all_a0`... | group shared by the copies of an application among users
90000–99999 | `u0_i0`... | isolated processes

: User and group identifiers {#tbl-app-uids}

The complete identifier contains the user: `UID = user * 100000 + application`. `u10_a57` is the application 10057 of the user 10, that is, 1010057.

## Priorities of processes {#sec-app-adj}

`oom_score_adj` | Name | Content
--:|:----------|----------
-1000 | `NATIVE_ADJ` | native daemons, never killed
-900 | `SYSTEM_ADJ` | `system_server`
-800 | `PERSISTENT_PROC_ADJ` | persistent applications: SystemUI, phone
-700 | `PERSISTENT_SERVICE_ADJ` | bound by a persistent process
0 | `FOREGROUND_APP_ADJ` | in front of the user
50 | `PERCEPTIBLE_RECENT_FOREGROUND_APP_ADJ` | just left, with a foreground service
100 | `VISIBLE_APP_ADJ` | visible, but not in front
200, 225, 250 | `PERCEPTIBLE_*_ADJ` | music, foreground service, input method
300 | `BACKUP_APP_ADJ` | being backed up
400 | `HEAVY_WEIGHT_APP_ADJ` | large application in the background
500 | `SERVICE_ADJ` | with a started service
600 | `HOME_APP_ADJ` | launcher
700 | `PREVIOUS_APP_ADJ` | the previous application
800 | `SERVICE_B_ADJ` | old services
900–999 | `CACHED_APP_*_ADJ` | nothing useful: first victims

: Values of `oom_score_adj` (`ProcessList.java`) {#tbl-app-adj}

## Where is it? {#sec-app-files}

Subject | Path
-----|----------
Scripts of `init` | `/{system,system_ext,vendor,odm,product}/etc/init/*.rc`, `/apex/*/etc/*.rc`
Properties of the build | `/*/build.prop`, `/*/etc/build.prop`; persistent: `/data/property/persistent_properties`
SELinux policy | `/system/etc/selinux`, `/vendor/etc/selinux`, `/odm/etc/selinux/precompiled_sepolicy`
Declared HALs | `/{vendor,odm}/etc/vintf/manifest*`, `/system/etc/vintf`, `/apex/*/etc/vintf`
Permissions and features | `/*/etc/permissions/*.xml`, `/*/etc/sysconfig/*.xml`
Applications of the image | `/{system,system_ext,product,vendor}/{app,priv-app}`, overlays: `/*/overlay`
Installed applications | `/data/app/~~*/PACKAGE-*/`, list: `/data/system/packages.xml`
Data of an application | `/data/user/N/PACKAGE`, before the unlock: `/data/user_de/N/PACKAGE`
Compiled code | beside the APK in `oat/`, `/data/dalvik-cache`, `/data/misc/apexdata/com.android.art`
Profiles of ART | `/data/misc/profiles/cur/N/PACKAGE`, `/data/misc/profiles/ref/PACKAGE`
Settings | `/data/system/users/N/settings_{global,secure,system}.xml`
Accounts, users | `/data/system_ce/N/accounts_ce.db`, `/data/system/users`
Keys | `/data/misc/keystore/persistent.sqlite`, `/metadata/vold`
Crashes, ANR, incidents | `/data/tombstones`, `/data/anr`, `/data/system/dropbox`
Traces, boot chart | `/data/misc/perfetto-traces`, `/data/bootchart`
Network usage, Wi-Fi | `/data/misc/apexdata/com.android.tethering/netstats`, `/data/misc/apexdata/com.android.wifi`
Update packages, modules | `/data/ota_package`, `/data/apex/active`
Previous kernel messages | `/sys/fs/pstore/console-ramoops-0`

: Where to find what {#tbl-app-files}

## Useful properties {#sec-app-props}

Property | Meaning
-----|----------
`ro.build.fingerprint`, `ro.build.type`, `ro.debuggable` | identity and type of the build
`ro.build.version.sdk`, `ro.build.version.security_patch` | API level, security patch
`ro.product.first_api_level`, `ro.board.api_level`, `ro.vendor.api_level` | levels that decide the rules of compatibility
`ro.treble.enabled`, `ro.apex.updatable`, `ro.virtual_ab.enabled` | architecture of the device
`ro.boot.slot_suffix`, `ro.boot.verifiedbootstate`, `ro.boot.bootreason` | given by the bootloader
`sys.boot_completed`, `sys.user.0.ce_available` | end of the boot, user unlocked
`init.svc.NAME`, `init.svc_debug_pid.NAME` | state and process of a service
`dalvik.vm.heapgrowthlimit`, `dalvik.vm.heapsize` | limits of the Java heap
`persist.sys.locale`, `persist.sys.timezone` | language and time zone
`persist.sys.usb.config`, `sys.usb.state` | functions of the USB port
`log.tag.TAG` | level of the messages of a tag
`persist.logd.size` | size of the logs, on debuggable automotive and desktop devices only
`debug.hwui.profile`, `debug.sf.showupdates` | graphics
`ro.control_privapp_permissions` | `enforce`, `log`, or `disable`
`ro.adb.secure`, `service.adb.root`, `service.adb.tcp.port` | adb

: Properties that are often consulted {#tbl-app-props}

## Network ports {#sec-app-ports}

Port | Used by
--:|----------
5037 | `adb` server, on the development machine
5554–5585 | console (even) and `adb` (odd) of the emulators
5555 | `adbd` over TCP, after `adb tcpip 5555`
5554 | `fastbootd` over TCP
6520, 6521... | `adb` of the first, second... Cuttlefish device
8443 | web page of Cuttlefish
9001 | Perfetto user interface, trace processor

: Ports of the tools {#tbl-app-ports}

# Tools of the Examples {#app-scripts}

Each of these programs exists in Python and in Bash, with the same options and the same output; the test of the example compares the two.

Tool, in `examples/` | What it does
-----|----------
`02-journey/owners.py` | which partition owns the programs that run on an Android device
`03-notice/notice.py` | which licenses are cited for the files of a partition of Android
`04-apk/apk.py` | look inside an APK, byte by byte, without the SDK
`04-screen/screen.py` | what a screen is for an application: size in dp, directory of the images, size class
`04b-apk-inspect/apkmap.py` | what ../04-apk leaves out of an APK: the map of the file, the signing block, resources
`05-manifest/manifest.py` | read a repo manifest, and fetch one directory of AOSP without repo
`06-incremental/minisoong.py` | the stages of an incremental build of Android, in one page
`09-images/aimg.py` | look inside the images of Android without any tool of Android
`10-adb-protocol/adbproto.py` | Open a TCP connection to HOST:PORT; return a file object for both directions
`10-adb-protocol/fbproto.py` | A connection to a device in fastboot mode
`10c-ndkstub/mapstub.py` | make the source of a stub library from a .map.txt, as the NDK is made
`10c-sdk/sdkindex.py` | list what the repository of the Android SDK offers, with its license
`11-boot-timeline/boot_timeline.py` | the timeline of the last boot, from what Android records by itself
`11-misc/misc.py` | decode the partition "misc", the mailbox between Android and the bootloader
`13-init-rc/initrc.py` | read a tree of init scripts in the order of init, and answer questions
`14-server-timing/server_timing.py` | where does system_server spend its time during the boot?
`15-bootchart/bootchart.py` | read the files that init writes in /data/bootchart, and summarize the boot
`16-bionic/elfalign.py` | can these ELF files run on a kernel with 16 KB pages?
`21-dex/artfile.py` | artfile.py FILE... - tell what a file of ART is, and print its header
`21-dex/dexread.py` | read the tables of a DEX file, without any library
`22-cow/cow.py` | cow.py [-n LINES] - what the children of the zygote still share with it
`22-zygote-client/zygotectl.py` | speak the protocol of the zygote socket (ZygoteConnection.java) by hand
`23-lock-chain/lockchain.py` | lockchain.py [FILE] - who blocks whom in a dump of the threads of ART
`24-exit-info/exitinfo.py` | exitinfo.py [-l] [FILE] - why did the processes of the applications end?
`25-procmem/procmem.py` | procmem.py [-n COUNT] FILE - who uses the memory? FILE is the output of collect.sh
`26-abx/abxread.py` | abxread.py FILE - print an Android binary XML file (ABX) as text
`29-service-map/svcmap.py` | who provides the services of a device? Reads the files of collect.sh
`30-system-service/classpath.py` | read or extend a class path fragment of Android (/system/etc/classpaths/*.pb)
`31-bootanimation/bootanim.py` | pack or check a boot animation (bootanim.sh is the same tool in bash)
`31b-updater/make-release.py` | describe an OTA package for the updater: print release.json
`32-framestats/framestats.py` | where does the time of a frame go?
`41-sepolicy/who.py` | ask questions to the SELinux policy of a device
`41b-confine/secstate.py` | report the security state of a running Android device
`42-attestation/attest.py` | read a chain of attestation certificates: who signed it, and what it certifies
`42-avb/vbmeta-digest.py` | the digest that a bootloader gives to Android, computed from the images
`44-ota/ota-audit.py` | is everything that an update needs enabled?
`44-payload/payload.py` | read, check and apply the payload of an A/B update, without any library
`45-gki-module/kmi.py` | compare the symbols that kernel modules need with those that a kernel offers
`45-kernel-config/kconfig_check.py` | compare the configuration of a kernel with the requirements of Android
`45b-android-kernel/ack_diff.py` | what Android changed in one directory of Linux
`48-bringup/bootstop.py` | where did the start of Android stop, and which process prevents it from going on?
`48-bringup/hals.py` | which HALs does the running device declare, and are they really there?
`49-crash/tombstone.py` | the useful lines of a tombstone, with functions and line numbers
`49-triage/triage.py` | what happened on this device? A one-page answer from a bugreport or a log
`50-flame/flame.py` | draw a flame graph (SVG) from the samples of simpleperf
`50-perfetto/startup.py` | explain the first application start of a Perfetto trace
`51-cold-start/stats.py` | median, dispersion and confidence interval of measurements, and a comparison
`52-cts/report.py` | decide whether a report of the CTS, or of another suite of Tradefed, is good
`52-cts/zipget.py` | list or extract some files of a zip archive that stays on its server
`53b-repos/repos.py` | list, count, and compare the git repositories of Android

: Tools of the examples {#tbl-app-scripts}

