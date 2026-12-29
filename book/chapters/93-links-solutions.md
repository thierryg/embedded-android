# Useful Links {#app-links}

All the addresses were checked in December 2026. The [bibliography](#bibliography-page) contains those that the text cites.

## The most important ones {.unnumbered}

When you want to | Open | Why this one
-----------------|------|-------------
read how the platform works | [Android Open Source Project](https://source.android.com/) | The official documentation; its pages carry the date of their last change
find a function or a file | [Android Code Search](https://cs.android.com) | The whole tree with cross references, history, and branches
read a file at a precise tag | [Repositories of AOSP](https://android.googlesource.com/) | Every repository, every tag, and archives of a single directory
download a system without a build | [Android CI](https://ci.android.com) | Images, symbols, tools, and manifests of the public builds
run Android without a board | [Cuttlefish](https://source.android.com/docs/devices/cuttlefish) | The virtual device of this book
write an `Android.bp` | [Soong module reference](https://ci.android.com/builds/latest/branches/aosp-build-tools/targets/linux/view/soong_build.html) | Every module type and property, generated from the source
write an `.rc` file | [The init language](https://android.googlesource.com/platform/system/core/+/refs/heads/main/init/README.md) | The reference, in the same repository as the program
define an interface of a HAL | [Stable AIDL](https://source.android.com/docs/core/architecture/aidl/stable-aidl) | Versions, frozen interfaces, and the rules of compatibility
know what a product must do | [Compatibility Definition Document](https://source.android.com/docs/compatibility/cdd) | The requirements behind the CTS and the license of the Google applications
understand a denial of SELinux | [SELinux for Android](https://source.android.com/docs/security/features/selinux) | Labels, policy of a device, and `neverallow` rules
choose or update a kernel | [Android common kernels](https://source.android.com/docs/core/architecture/kernel/android-common) | Branches, dates of the end of support, and compatibility
prepare an update | [A/B updates](https://source.android.com/docs/core/ota/ab) | What the bootloader, the partitions, and the server must provide
sign a product | [Signing builds for release](https://source.android.com/docs/core/ota/sign_builds) | The list of the keys, and how to replace the test keys
follow the vulnerabilities | [Android Security Bulletins](https://source.android.com/docs/security/bulletin) | The patches to integrate, with their identifiers
find why a device is slow | [Perfetto](https://perfetto.dev/docs/) | Traces of the kernel, the framework, and the applications in one view
write an application | [Android developers](https://developer.android.com/) | Reference of the API, with the level of each function
write native code | [Bionic documentation](https://android.googlesource.com/platform/bionic/+/refs/heads/main/docs/status.md) | What the C library offers at each API level
use adb in a script | [Manual of adb](https://android.googlesource.com/platform/packages/modules/adb/+/refs/heads/main/docs/user/adb.1.md) | Every command and variable, more complete than the help text

: The first address for each question {#tbl-essential-links}

## Platform, ecosystem, applications {.unnumbered}

Site | Content
-----|----------
[Android Open Source Project](https://source.android.com/) | Documentation of the platform: architecture, porting, security, tests
[Build numbers](https://source.android.com/docs/setup/reference/build-numbers) | Code names, API levels, tags, and branches of each release
[Android Security Bulletins](https://source.android.com/docs/security/bulletin) | Monthly list of the vulnerabilities and of their patches
[Compatibility Definition Document](https://source.android.com/docs/compatibility/cdd) | Requirements for each version and each type of device
[Android common kernels](https://source.android.com/docs/core/architecture/kernel/android-common) | Branches, support dates, and compatibility with the platform versions
[Android Automotive](https://source.android.com/docs/automotive) | Vehicle HAL, car services, power policy, software-defined vehicle
[Android developers](https://developer.android.com/) | API reference, guides, and behavior changes of each version
[Distribution dashboard](https://developer.android.com/about/dashboards) | The versions of OpenGL ES and Vulkan on the devices in use
[Window size classes](https://developer.android.com/develop/ui/views/layout/use-window-size-classes) | The limits in dp, and how to choose a layout
[Android Developers Blog](https://android-developers.googleblog.com/) | Announcements of versions and of policies
[Kotlin](https://kotlinlang.org/docs/home.html) | Language reference, coroutines, compiler options
[Kotlin and Java interoperability](https://developer.android.com/kotlin/interop) | How to write each language so that the other can call it
[Cyber Resilience Act](https://eur-lex.europa.eu/eli/reg/2024/2847/oj) | The text of the regulation (EU) 2024/2847
[Waydroid](https://docs.waydro.id/) | Installation, kernel requirements, and images of the container
[Yocto Project](https://docs.yoctoproject.org/) | Manuals and support dates of the versions
[Buildroot](https://buildroot.org/) | Manual and LTS policy
[Zephyr](https://docs.zephyrproject.org/) | Documentation of the RTOS and of its release process

## Sources, build, images {.unnumbered}

Site | Content
-----|----------
[Android Code Search](https://cs.android.com) | Search in the whole tree with cross references; the first tool to open
[AOSP requirements](https://source.android.com/docs/setup/start/requirements) | Disk, memory, and operating system for a complete build
[Repo command reference](https://source.android.com/docs/setup/reference/repo) | The commands of repo, with their options
[Android CI](https://ci.android.com) | Images, tools, symbols, and manifests of the public builds
[Soong README](https://android.googlesource.com/platform/build/soong/+/refs/heads/main/README.md) | The language and the concepts of `Android.bp`
[Soong module reference](https://ci.android.com/builds/latest/branches/aosp-build-tools/targets/linux/view/soong_build.html) | All the module types and their properties, generated from the source
[Select statements](https://android.googlesource.com/platform/build/soong/+/refs/heads/main/docs/selects.md) | Conditions in `Android.bp`
[Create a new device](https://source.android.com/docs/setup/create/new-device) | The official page on products and boards
[Boot image header](https://source.android.com/docs/core/architecture/bootloader/boot-image-header) | The format of all versions of the boot images
[Dynamic partitions](https://source.android.com/docs/core/ota/dynamic_partitions) | Sizes, groups, and variables of `super`
[AVB](https://android.googlesource.com/platform/external/avb/+/refs/heads/main/README.md) | Format of `vbmeta`, manual of `avbtool`
[Cuttlefish](https://source.android.com/docs/devices/cuttlefish) | Installation and options of the virtual device
[Cuttlefish host tools](https://github.com/google/android-cuttlefish) | Source of the Debian packages, and the list of the options
[Android Flash Tool](https://flash.android.com) | Flash a public build from a browser
[adb internals](https://android.googlesource.com/platform/packages/modules/adb/+/refs/heads/main/docs/dev/README.md) | Documents of the developers of adb: protocol, services, pairing
[fastboot protocol](https://android.googlesource.com/platform/system/core/+/refs/heads/main/fastboot/README.md) | Commands, variables, USB, TCP, and UDP

## Boot {.unnumbered}

Site | Content
-----|----------
[Bootloader documentation](https://source.android.com/docs/core/architecture/bootloader) | Partitions, bootconfig, boot reasons, unlocking
[Generic Bootloader](https://source.android.com/docs/core/architecture/bootloader/generic-bootloader) | The common bootloader that runs above UEFI
[Android in U-Boot](https://docs.u-boot.org/en/latest/android/index.html) | Fastboot, AVB, A/B, and boot images in U-Boot
[The init language](https://android.googlesource.com/platform/system/core/+/refs/heads/main/init/README.md) | The reference of the `.rc` files, always up to date
[Format of the boot animation](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/cmds/bootanimation/FORMAT.md) | `desc.txt`, parts, colors, clock
[Optimize boot times](https://source.android.com/docs/core/perf/boot-times) | Levers and measured gains
[bootanalyze](https://android.googlesource.com/platform/system/extras/+/refs/heads/main/boottime_tools/bootanalyze/README.md) | Statistics on repeated boots
[Boot tracing with Perfetto](https://perfetto.dev/docs/case-studies/android-boot-tracing) | A trace that starts with the system
[Direct Boot](https://developer.android.com/privacy-and-security/direct-boot) | What an application may do before the first unlock
[Privileged permission allowlist](https://source.android.com/docs/core/permissions/perms-allowlist) | The XML files, and how to generate them
[Signature permission allowlist](https://source.android.com/docs/core/permissions/signature-permission-allowlist) | The newer rule for applications signed with the platform key
[SystemUpdaterSample](https://android.googlesource.com/platform/bootable/recovery/+/refs/heads/main/updater_sample/) | The demonstration updater of AOSP
[PackageInstaller](https://developer.android.com/reference/android/content/pm/PackageInstaller) | Sessions, and the errors that they return

## Native layer: Bionic, Binder, HALs {.unnumbered}

Site | Content
-----|----------
[Bionic documentation](https://android.googlesource.com/platform/bionic/+/refs/heads/main/docs/status.md) | Functions by API level, and what is missing; the other files of `docs/` cover fdsan, MTE, and the allocator
[Format of ld.config.txt](https://android.googlesource.com/platform/bionic/+/refs/heads/main/linker/ld.config.format.md) | The sections and namespaces of the linker
[Linker namespaces](https://source.android.com/docs/core/architecture/vndk/linker-namespace) | The view of each process on the libraries of the system and the vendor
[16 KB page sizes](https://developer.android.com/guide/practices/page-sizes) | What an application must change, and how to test it
[Scudo](https://llvm.org/docs/ScudoHardenedAllocator.html) | Design and options of the allocator
[toybox](https://landley.net/toybox/) | The commands of the Android shell
[MirBSD Korn Shell](http://www.mirbsd.org/mksh.htm) | The manual of `/system/bin/sh`
[Compression of logd](https://android.googlesource.com/platform/system/logging/+/refs/heads/main/logd/README.compression.md) | Why the message `chatty` disappeared
[Binder overview](https://source.android.com/docs/core/architecture/ipc/binder-overview) | The first page of the official documentation of Binder
[Binder threading](https://source.android.com/docs/core/architecture/ipc/binder-threading) | Threads, priorities, and nested calls
[binderfs](https://docs.kernel.org/admin-guide/binderfs.html) | Mount options and creation of devices
[The Rust Binder driver](https://lwn.net/Articles/953116/) | The proposal of the driver, with its reasons and measurements
[OpenBinder](http://www.angryredplanet.com/~hackbod/openbinder/docs/html/index.html) | The ancestor of Binder, by its authors
[AIDL language](https://source.android.com/docs/core/architecture/aidl/aidl-language) | Reference of the types and the annotations
[Stable AIDL](https://source.android.com/docs/core/architecture/aidl/stable-aidl) | Versions, frozen interfaces, and the build
[AIDL for HALs](https://source.android.com/docs/core/architecture/aidl/aidl-hals) | The rules of an interface between system and vendor
[AIDL fuzzing](https://source.android.com/docs/core/architecture/aidl/aidl-fuzzing) | How to test a service with random transactions
[VINTF](https://source.android.com/docs/core/architecture/vintf) | Manifests, matrices, and compatibility
[HAL overview](https://source.android.com/docs/core/architecture/hal) | Types of HALs, with the examples of AOSP
[VTS](https://source.android.com/docs/core/tests/vts) | The tests of the vendor interface

## Runtime and framework {.unnumbered}

Site | Content
-----|----------
[ART and Dalvik](https://source.android.com/docs/core/runtime) | Formats, bytecode, configuration, collectors, JIT compiler
[Dalvik executable format](https://source.android.com/docs/core/runtime/dex-format) | Every field of a DEX file, with its versions
[ART Service](https://source.android.com/docs/core/runtime/configure/art-service) | Reasons, filters, commands, and files of the compilation on the device
[D8 and R8](https://r8.googlesource.com/r8) | Source and documentation of the compiler to DEX and of the shrinker
[Baseline profiles](https://developer.android.com/topic/performance/baselineprofiles/overview) | How to make a profile and measure its effect
[JNI tips](https://developer.android.com/training/articles/perf-jni) | Rules for native methods, references, and threads
[Processes and application life cycle](https://developer.android.com/guide/components/activities/process-lifecycle) | Importance of a process, seen by an application
[ANRs](https://developer.android.com/topic/performance/vitals/anr) | Causes of the ANR, and how to read a trace
[Low memory killer daemon](https://source.android.com/docs/core/perf/lmkd) | Properties of `lmkd`
[Android (Go edition)](https://developer.android.com/guide/topics/androidgo) | Advice for applications on devices with little memory
[Memory budgets](https://source.android.com/docs/core/perf/system-memory-budgets) | Budgets for system processes and native daemons in Android 17
[Memory limiter](https://source.android.com/docs/core/perf/memory-limiter) | Limits of memory of the applications in Android 17
[Memory management daemon](https://source.android.com/docs/core/perf/mmd) | Configuration of zram with `mmd`
[Pressure stall information](https://docs.kernel.org/accounting/psi.html) | The measure of the kernel that wakes `lmkd`

## Windows, power, graphics {.unnumbered}

Site | Content
-----|----------
[Runtime resource overlays](https://source.android.com/docs/core/runtime/rros) | Static and mutable overlays, priorities, overlayable resources
[Dedicated devices](https://developer.android.com/work/dpc/dedicated-devices) | Kiosks with public API only: device owner, lock task mode, updates
[Device management](https://source.android.com/docs/devices/admin) | What a product must do for owners, profiles, and provisioning
[Input](https://source.android.com/docs/core/interaction/input) | Key layout, key character map, and device configuration files
[Multi-display](https://source.android.com/docs/core/display/multi_display) | Several screens: activities, input, keyboard, decoration
[Graphics](https://source.android.com/docs/core/graphics) | BufferQueue, SurfaceFlinger, composer HAL, VSYNC, refresh rates
[FrameTimeline](https://perfetto.dev/docs/data-sources/frametimeline) | Meaning of the classes of janky frames in a trace
[drm_hwcomposer](https://gitlab.freedesktop.org/drm-hwcomposer/drm-hwcomposer) | The composer HAL for DRM/KMS drivers: issues and merge requests
[Mesa on Android](https://docs.mesa3d.org/android.html) | Building the free GPU drivers for Android
[Kernel Mode Setting](https://docs.kernel.org/gpu/drm-kms.html) | Connectors, CRTC, planes, atomic commit
[Power management](https://source.android.com/docs/core/power) | Doze, app standby, measurement, performance hints
[Android Dynamic Performance Framework](https://developer.android.com/games/optimize/adpf) | Thermal headroom and hint sessions

## Audio, media, camera, connectivity, storage {.unnumbered}

Site | Content
-----|----------
[Audio in the platform documentation](https://source.android.com/docs/core/audio) | Porting guide: HAL, policy, latency, effects
[AAudio guide](https://developer.android.com/ndk/guides/audio/aaudio/aaudio) | The NDK interface for low latency
[Media](https://source.android.com/docs/core/media) | Codecs, extractors, sandbox, DRM for the implementer
[Camera](https://source.android.com/docs/core/camera) | The model of the camera HAL and its test suites
[Connectivity](https://source.android.com/docs/core/connect) | Wi-Fi, Bluetooth, NFC, telephony, network
[Wi-Fi Direct](https://developer.android.com/develop/connectivity/wifi/wifi-direct) | Discovery, group owner, and permissions, from the application
[NFC basics](https://developer.android.com/develop/connectivity/nfc/nfc) | NDEF records, order of the intents, filters, rules for Web addresses
[Carrier configuration](https://source.android.com/docs/core/connect/carrier) | Keys of an operator, and where they come from
[Sensors](https://source.android.com/docs/core/interaction/sensors) | Types, reporting modes, batching, multi-HAL
[Context hub](https://source.android.com/docs/core/interaction/contexthub) | Programs on a small processor with CHRE
[Android Open Accessory](https://source.android.com/docs/core/interaction/accessories/protocol) | The protocol of docks and accessories
[USB gadget with configfs](https://docs.kernel.org/usb/gadget_configfs.html) | The directories and files that make a USB device
[Industrial I/O](https://docs.kernel.org/driver-api/iio/index.html) | The kernel subsystem of the sensor chips
[Storage](https://source.android.com/docs/core/storage) | Volumes, scoped storage, adoptable storage, FUSE passthrough
[Data and file storage](https://developer.android.com/training/data-storage) | The rules of shared storage, from the application
[eBPF traffic monitor](https://source.android.com/docs/core/data/ebpf-traffic-monitor) | Counters and rules of the network in the kernel

## Security, keys, virtualization, updates {.unnumbered}

Site | Content
-----|----------
[Security documentation of AOSP](https://source.android.com/docs/security/overview/app-security) | Entry point: applications, system, kernel
[SELinux Notebook](https://github.com/SELinuxProject/selinux-notebook) | The language of the policy, statement by statement, by the authors of SELinux
[SELinux for Android](https://source.android.com/docs/security/features/selinux) | Labels, `neverallow` rules, and policy of a new device
[A/B updates](https://source.android.com/docs/core/ota/ab) | Slots, life of an update, and what the bootloader must do
[Virtual A/B](https://source.android.com/docs/core/ota/virtual_ab) | Snapshots, compression, and patches needed in the kernel
[OTA packages](https://source.android.com/docs/core/ota/tools) | `ota_from_target_files`, full and incremental packages
[RAUC](https://rauc.readthedocs.io/en/latest/) | Slots and signed bundles for a Linux system, to compare with Android
[APEX](https://source.android.com/docs/core/ota/apex) | Format, signature, and life of a module
[Modular system components](https://source.android.com/docs/core/ota/modular-system) | One page for each Mainline module
[Signing builds for release](https://source.android.com/docs/core/ota/sign_builds) | Creation of the keys, `sign_target_files_apks`, rotation
[Verification of an attestation](https://developer.android.com/privacy-and-security/security-key-attestation) | Roots, revocation list, and format of the extension
[keyattestation](https://github.com/android/keyattestation) | Kotlin library for the server that verifies the chain
[File-based encryption](https://source.android.com/docs/security/features/encryption/file-based) | Options of the `fstab` and of the kernel
[Android Virtualization Framework](https://source.android.com/docs/core/virtualization) | pKVM, Microdroid, and the security model
[Documents of the module Virtualization](https://android.googlesource.com/platform/packages/modules/Virtualization/+/refs/heads/main/docs/getting_started.md) | How to run a machine, attest it, and assign a device
[OP-TEE](https://trustedfirmware.org/projects/op-tee/) | An open source TEE for ARM processors, to study the other side

## Kernel security {.unnumbered}

Site | Content
-----|----------
[Linux Security Modules](https://docs.kernel.org/admin-guide/LSM/index.html) | The administrator's guide of each module of the kernel
[Landlock](https://docs.kernel.org/userspace-api/landlock.html) | Sandbox for unprivileged programs: rights, versions, examples in C
[Control Group v2](https://docs.kernel.org/admin-guide/cgroup-v2.html) | Reference of the files of each controller
[Cgroup abstraction layer](https://source.android.com/docs/core/perf/cgroups) | cgroups.json, task_profiles.json, and libprocessgroup
[Kernel Self-Protection Project](https://kspp.github.io/Recommended_Settings) | Recommended options and sysctls, with reasons
[kernel-hardening-checker](https://github.com/a13xp0p0v/kernel-hardening-checker) | Compares a configuration with several sets of recommendations
[SE Android (NDSS 2013)](https://www.ndss-symposium.org/wp-content/uploads/2017/09/02_4.pdf) | The article that brought SELinux to Android
[AppArmor](https://gitlab.com/apparmor/apparmor/-/wikis/home) | Wiki of the project: language of the profiles, tools
[Minijail](https://google.github.io/minijail/) | Tool and library to confine a program
[Sandboxing in ChromeOS](https://www.chromium.org/chromium-os/developer-library/guides/development/sandboxing/) | A practical method, also valid for Android daemons
[grsecurity](https://grsecurity.net/features) | Features of the commercial patches, compared with mainline
[LKRG](https://lkrg.org/) | Module that checks the integrity of the kernel at run time
[Kernel control flow integrity](https://source.android.com/docs/security/test/kcfi) | How to find the bad casts of a vendor module

## Kernel, porting, debugging, performance, tests {.unnumbered}

Site | Content
-----|----------
[Source of the common kernel](https://android.googlesource.com/kernel/common) | All branches; any directory of a commit can be downloaded as an archive
[Kleaf](https://android.googlesource.com/kernel/build/+/refs/heads/main/kleaf/docs/kleaf.md) | Build of the kernel and of modules with Bazel
[Elixir, cross reference of Linux](https://elixir.bootlin.com/linux/latest/source) | Search a function in any version of Linux
[LWN, Android articles](https://lwn.net/Kernel/Index/#Android) | History of the discussions between Android and the kernel developers
[Perfetto](https://perfetto.dev/docs/) | Documentation of the traces, of the SQL tables and of the data sources
[Perfetto UI](https://ui.perfetto.dev) | Opens a trace in the browser; the file stays on your computer
[simpleperf](https://android.googlesource.com/platform/system/extras/+/refs/heads/main/simpleperf/doc/README.md) | Manual of the profiler, with the scripts for reports
[Android Studio for Platform](https://developer.android.com/studio/platform) | IDE for the source tree of the platform
[Benchmark of Jetpack](https://developer.android.com/topic/performance/benchmarking/benchmarking-overview) | Macrobenchmark and Microbenchmark
[Google Benchmark](https://github.com/google/benchmark) | Library for measurements of native functions
[CTS downloads](https://source.android.com/docs/compatibility/cts/downloads) | Archives of the compatibility tests, by version and architecture
[Trade Federation](https://source.android.com/docs/core/tests/tradefed) | Architecture and options of the test harness
[Mobly](https://github.com/google/mobly) | Tests with several devices, in Python
[Issue tracker of Android](https://issuetracker.google.com/issues?q=componentid:190923) | Known errors, also those of the CTS

## Application formats and libraries {.unnumbered}

Site | Content
-----|----------
[Signature schemes of an APK](https://source.android.com/docs/security/features/apksigning) | v1 to v4, with the formats
[apksigner](https://developer.android.com/tools/apksigner) | Sign, verify, change the key
[aapt2](https://developer.android.com/tools/aapt2) | Compile, link, and dump resources
[bundletool](https://github.com/google/bundletool) | The tool and its source
[Format of the App Bundle](https://developer.android.com/guide/app-bundle/app-bundle-format) | Modules, metadata, splits
[apksig](https://android.googlesource.com/platform/tools/apksig/+/refs/heads/main) | The library behind `apksigner`
[ResourceTypes.h](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/libs/androidfw/include/androidfw/ResourceTypes.h) | The definition of binary XML and `resources.arsc`
[Publish an Android library](https://developer.android.com/build/publish-library) | Gradle, variants, Maven
[Google Maven repository](https://maven.google.com/web/index.html) | Versions of the libraries androidx
[Prefab](https://google.github.io/prefab/) | Native packages in an AAR

## Languages and cross-platform frameworks {.unnumbered}

Site | Content
-----|----------
[Using Python on Android](https://docs.python.org/3/using/android.html) | The official packages, and the tools above them
[Chaquopy](https://chaquo.com/chaquopy/) | Python in an Android project built with Gradle
[Rust targets for Android](https://doc.rust-lang.org/nightly/rustc/platform-support/android.html) | Supported targets, NDK policy, maintainers
[Rust in AOSP](https://source.android.com/docs/setup/build/rust/building-rust-modules/overview) | Modules of Soong, patterns, tests
[Swift for Android](https://www.swift.org/documentation/articles/swift-sdk-for-android-getting-started.html) | Installation and first program
[Go on mobile systems](https://go.dev/wiki/Mobile) | `gomobile bind` and `gomobile build`
[Free Pascal and Lazarus](https://www.lazarus-ide.org/) | Releases, forum; LAMW is a separate project
[LAMW](https://github.com/jmpessoa/lazandroidmodulewizard) | Android applications with Lazarus
[QuickJS-ng](https://github.com/quickjs-ng/quickjs) | The JavaScript interpreter of the example
[Flutter architecture](https://docs.flutter.dev/resources/architectural-overview) | Layers, embedder, rendering
[Impeller](https://docs.flutter.dev/perf/impeller) | State by platform, options
[Flutter releases](https://docs.flutter.dev/release/archive) | Every version, with the version of Dart
[React Native architecture](https://reactnative.dev/architecture/landing-page) | JSI, Fabric, threads
[React Native releases](https://reactnative.dev/releases/overview) | Calendar and support of each version
[.NET MAUI support policy](https://dotnet.microsoft.com/en-us/platform/support/policy/maui) | End of support of each version
[Kotlin Multiplatform](https://kotlinlang.org/docs/multiplatform/kmp-overview.html) | Targets, stability, Compose
[Qt for Android](https://doc.qt.io/qt-6/android.html) | Supported versions, Qt Quick in a view
[Trusted Web Activities](https://developer.chrome.com/docs/android/trusted-web-activity) | Conditions, fallback, Bubblewrap
[Embedded Flutter](https://docs.flutter.dev/embedded) | The interface for a custom embedder

## adb, fastboot, SDK, NDK {.unnumbered}

Site | Content
-----|----------
[Platform tools](https://developer.android.com/tools/releases/platform-tools) | Download and release notes of adb and fastboot
[Manual of adb](https://android.googlesource.com/platform/packages/modules/adb/+/refs/heads/main/docs/user/adb.1.md) | Every command and environment variable, in the source
[Documents of adb for developers](https://android.googlesource.com/platform/packages/modules/adb/+/refs/heads/main/docs/dev/) | Protocol, services, shell, sync, Wi-Fi, delayed acknowledgment
[Lock and unlock the bootloader](https://source.android.com/docs/core/architecture/bootloader/locking_unlocking) | What a device must do for each `flashing` command
[fastbootd](https://source.android.com/docs/core/architecture/bootloader/fastbootd) | Logical partitions in the user space fastboot
[Build the NDK](https://android.googlesource.com/platform/ndk/+/mirror-goog-main-ndk/docs/Building.md) | Manifest, prerequisites, and commands of the build of the NDK
[Guide for maintainers of build systems](https://android.googlesource.com/platform/ndk/+/mirror-goog-main-ndk/docs/BuildSystemMaintainers.md) | How to call the toolchain of the NDK without its CMake file
[Native APIs](https://developer.android.com/ndk/guides/stable_apis) | Public libraries of the NDK and their level
[SDK command-line tools](https://developer.android.com/tools) | sdkmanager, avdmanager, apkanalyzer, and the others
[Versions of the platform](https://developer.android.com/tools/releases/platforms) | Content of each platform package of the SDK
[metalava](https://android.googlesource.com/platform/tools/metalava/) | Source, format of the signature files, rules of compatibility
[Releases of GKI](https://source.android.com/docs/core/architecture/kernel/gki-release-builds) | Certified boot images and kernels, for each branch

## Repositories, ROMs, vendor files, stores {.unnumbered}

Site | Content
-----|----------
[List of the repositories of AOSP](https://android.googlesource.com/) | All the public repositories; add `?format=TEXT` or `?format=JSON` for a script
[Build kernels](https://source.android.com/docs/setup/build/building-kernels) | Manifests and branches of the common kernel
[CodeLinaro](https://git.codelinaro.org/clo/la) | Android sources of Qualcomm
[NXP i.MX Android](https://github.com/nxp-imx/imx-manifest) | Manifests of the i.MX releases
[Sony Open Devices](https://opendevices.sony.net/) | AOSP on Xperia phones: guides and binary files
[Fairphone source code](https://code.fairphone.com/) | Kernels, build instructions, and binary files of the Fairphone
[raspberry-vanilla](https://github.com/raspberry-vanilla/android_local_manifest) | AOSP for the Raspberry Pi 4 and 5
[LineageOS wiki](https://wiki.lineageos.org/) | Devices, build instructions, extraction of vendor files
[TheMuppets](https://github.com/TheMuppets/manifests) | Manifests of the vendor files used by LineageOS. Not free software
[GrapheneOS](https://grapheneos.org/) | Features, requirements, build instructions
[F-Droid documentation](https://f-droid.org/docs/) | Format of a repository, reproducible builds, your own repository
[IzzyOnDroid](https://apt.izzysoft.de/fdroid/) | F-Droid repository with the packages of the developers
[Android developer verification](https://developer.android.com/developer-verification) | Official rules and dates
[GSI releases](https://developer.android.com/topic/generic-system-image/releases) | Generic system images of each release

# Solutions of the Exercises {#app-solutions}

Several answers depend on the device; these are those of the virtual device used in this book.

```{=latex}
\addtocontents{toc}{\protect\setcounter{tocdepth}{0}}
```

## What Android Is {.unnumbered}

1. On the Cuttlefish device of this book: `37.2`, `202604`, no board value, and `37`. The device was launched with Android 17. A vendor API level older than the version of Android means that the vendor partition was kept while the system was updated: the freedom given by Treble, within the limits of the compatibility matrices.
2. `Sv2` is Android 12L, API level 32. `CinnamonBun` is Android 17. The names do not sort (`Baklava` comes after `VanillaIceCream`), they have no place for a minor version, and `CANARY` or `DEV` are not versions at all. Compare numbers.
3. `if (Build.VERSION.SDK_INT_FULL >= Build.VERSION_CODES_FULL.BAKLAVA_1)`. With `SDK_INT >= 36`, the test is true on a device with 36.0, where the method does not exist: the call throws `NoSuchMethodError`, and only on these devices. On a device older than 36, test `SDK_INT` first, because the field `SDK_INT_FULL` does not exist either.
4. In our manifest of Android 17 QPR2: 1,089 projects, 549 of them (50 %) in `external/`. Then `packages/` 163, `system/` 88, `prebuilts/` 79. Half of your platform comes from other projects, each with its own license and its own vulnerabilities.
5. A version between 4.0 and 4.2. `/system/etc/vold.fstab` was replaced by the `fstab` of the device in 4.3. HAL libraries of a manufacturer leave `/system` with Android 8; since then they belong to `/vendor`. Verified boot also forbids a permanent copy after `adb remount` on a product.
6. The Play Store is not in AOSP. It requires a license from Google, a device that passes the CDD, CTS, and GTS, the package of Google applications, a certified build for each update, and deadlines for the security patches. A page in full screen requires none of this. Ask what "in case" means: often, the possibility to install one more application, which your own update service gives.

## The Architecture of Android {.unnumbered}

1. Process 2 is `kthreadd`: its children are kernel threads (251 here). `init` has 92 children, the daemons and the HALs. `zygote64` has 55: `system_server`, the applications, and the WebView zygote. Names such as `android.hardware.boot-service.default` look like packages, but are native programs started by `init`: the name of a HAL service follows its interface.
2. `surfaceflinger`, `cameraserver`, `com.android.phone`, and `/apex/com.google.cf.light/bin/hw/android.hardware.light-service.cuttlefish`: a native daemon, another one, an application, and a HAL. A Binder name says nothing about the type of the process that answers.
3. Those whose path begins with `/apex`, for example `/apex/com.android.adbd/bin/adbd`, from the module `com.android.adbd`. In `apex-info-list.xml`, `modulePath` tells whether it comes from `/system/apex` or from an update in `/data/apex/active`.
4. The injected event has the device -1 and the flag of an injected event; the touch of the example has the identifier of the virtual touch screen. `input` calls the input manager of `system_server`, so the kernel driver, `/dev/input`, `EventHub`, and `InputReader` are skipped. Only the dispatcher and what follows it are tested.
5. `zygote64` is waiting for its child `system_server`: when it dies, zygote kills itself, and all applications die with it. `init` starts zygote again, and executes its `onrestart` lines: `audioserver`, `cameraserver`, `media`, `netd`, `wificond`, and `media.tuner` if it runs. The kernel, `servicemanager`, `surfaceflinger`, `logd`, `vold`, and the HALs keep their pid.
6. As root and as `shell`: 3, because `netd` treats the low UIDs as system users. With the UID of an ordinary application, 0. The bits are in `system/netd/include/Fwmark.h`, their values in `Permission.h` beside it: 3 is `PERMISSION_SYSTEM`.
7. The separation between system and vendor. The next image of the system replaces `/system` and the library disappears; before this, the verification of the partition already refuses the modified image, and the linker does not give this library to the vendor processes. Ask for a process in `/vendor` with an AIDL interface.

## Licenses, Releases, and Obligations {.unnumbered}

1. `v4l-utils`, with the programs `v4l2-compliance` and `v4l2-ctl`. They test video drivers, so a `user` product does not need them: remove them from the packages of the product, and the obligation goes with them.
2. The module `license` in the `Android.bp` of the project has a list `license_kinds`, with names such as `SPDX-license-identifier-Apache-2.0`, and `license_text` that points to the file. The modules refer to it with `default_applicable_licenses`.
3. The build ID follows the table of [chapter 3](#ch-ecosystem): the first letter gives the version, the second one the branch, then the date with the year, the month, and the day. The patch level is often several months later than this date: the branch was created once, and the corrections were merged into it.
4. The names have the form `refs/tags/android-security-16.0.0_rN`; take the greatest `N`. Compare the two manifests project by project: `repo diffmanifests OLD.xml NEW.xml`, then `git log` in the projects that differ.
5. Android 15 was published in 2024: with about three and a half years of bulletins, it ends in 2028, two years before the end of your sales. The kernel `android14-6.1` ends in July 2029. Questions: to which version of Android will you bring this BSP, and when? Who merges the corrections between the end of your support and 2030, plus the support period that the law requires? Do we receive the source of the kernel modules and of the HALs?
6. No obligation: without the mark and the applications of Google, no suite is required. VTS is still worth the time, because it verifies the HALs and the kernel that you wrote; the CTS modules of the functions that you kept (Bionic, network, security) find regressions at each update. The CTS tests of the display and of the camera have no meaning here.
7. The clock starts when you know of the exploitation. Within 24 hours, an early warning to the authority; within 72 hours, a notification with the products concerned, the nature of the attack, and the measures; within 14 days after a correction is available, the final report. The users must be informed too. Before the clock starts you need the SBOM, the list of the versions in the field, a person in charge with an account on the platform for the reports, and an update channel that works.

## Applications Seen from the System {.unnumbered}

1. After `am kill`, 7: the event of the provider contains `restored=7`. The system stopped the process to take its memory, but the activity still exists for the user, and its `Bundle` waits in `system_server`. After `am force-stop`, 0: the task was destroyed, as if the user had closed it. What must survive belongs in a file.
2. A `SecurityException`, thrown in your process. The test is done in the process of the provider, before `query()`; Binder writes the exception in the reply and it is thrown again on your side. If your application cannot see the package at all, the provider is simply not found: declare it in `<queries>`.
3. `com.android.launcher3/.uioverrides.QuickstepLauncher`, and `com.android.settings/.FallbackHome` with the priority -1000: it is shown between the start and the first unlocking, when the launcher cannot run yet.
4. `android.permission.RECEIVE_BOOT_COMPLETED`, granted at the installation. After `am force-stop` the package is in the *stopped* state: it receives no broadcast until the user, or another application, starts one of its components explicitly. The same state is that of an application just installed and never opened.
5. The images in PNG (6,243 in `framework-res.apk`), some data files, and `resources.arsc`. PNG and similar formats are already compressed. `resources.arsc` is stored and aligned so that all processes map it in memory and share its pages; the installation of an application for Android 11 or later requires it.
6. The installation fails: the digest of the APK does not match the signature (`INSTALL_PARSE_FAILED_NO_CERTIFICATES`). On the device, `base.apk` belongs to `system` with the SELinux type `apk_data_file`, so no application can write it, and the content is encrypted on the disk. There is no permanent check of each page on this device: `lsattr` shows `E` (encrypted) and not `V`; the installer enables fs-verity only for an APK that comes with its signature file `.idsig`. A process with the rights of the system could therefore modify it; only read-only partitions are protected by verified boot.
7. A foreground service of an application: possible, but the user can stop it and its type limits it. A periodic job: no, the constraints and Doze create holes. A persistent system application, or better a native daemon started by `init` that records, with an application that only displays: the recording does not depend on the memory pressure nor on the framework. Choose the daemon if you build the image; the foreground service if you do not.
8. At 160 dpi, 1 dp is one pixel: 1024 x 600 dp, *expanded* width and *medium* height, images `mdpi`. At 213 dpi, 769 x 451 dp: *medium* width and *compact* height, images `hdpi`, reduced, unless the application has `tvdpi`. The physical density of the
   panel is about 170 dpi, so 160 respects the sizes intended by the designer; 213 makes everything larger, which can be right for a machine used with gloves.

## Application Formats and Shareable Libraries {.unnumbered}

1. The sum of the headers above the length of the names, plus the lines `(gap)`, is the price of the alignment; it is some kilobytes per native library. The tool prints `BAD` for a library that is compressed, badly placed, or whose segments are aligned on 4 KB.
2. Both are refused with `INSTALL_FAILED_INVALID_APK: Failed to extract native libraries, res=-2`, because the manifest says `extractNativeLibs="false"`: the library must be stored and aligned on a page. Without this attribute both succeed, since the package manager then copies the library into the directory `lib/` of the application.
3. The table grows by 124 bytes: a type chunk of 108 bytes for the configuration `br`, and the text in the pool. The encoding becomes sparse if the minimum level is 32 or more, and if fewer than 60% of the entries of the type have a value in this configuration: here one of two. The chunk then has 104 bytes; the gain is real only for types with many entries.
4. `app-jar`, `app-aar`, and `app-dynamic` contain their own copy; `app-static` names version 1; `app-service` calls through AIDL, and the service is compiled again. They work. `app-uses`, `app-optional`, and `app-fallback` on a system with the new library fail with `NoSuchMethodError`: the type of the parameters is a part of the name of a method for the runtime. Keep `hello(String)` next to the new method.
5. `Loaders.describe()` prints the file of the system: the shared libraries are searched before the files of the application. The application can still use its own copy if the copy has another package name (R8 can rename it), or through a loader of its own whose parent does not know the library.
6. The file must be signed, and the signature verified with a key in the application, after the last write and before the load; it must be read-only and in the private directory; an old version with a known defect must be refused, hence a version number inside what is signed. The package manager does all this, and shows the update to the user. Google Play also forbids it.
7. No update of this application is possible any more: its certificate must match, and the platform key does not replace it. A system update can add a privileged component that saves the data, removes the old package, installs a new one signed with another key, and restores the data. With a second key created in advance, and approved by the first one in a lineage kept in a safe place, the second key could have signed the update.
8. For the calculation, the verifier replaces the offset of the central directory, in the end record, by the offset at which the signing block begins. This is the value that the field had before the block was inserted.

## Programming Languages for Android Applications {.unnumbered}

1. With `speed`, the first time of Java and Kotlin approaches the best one: the machine code exists before the first call. Clojure gains less, since its first time is the initialization of its library. The lines of native code do not change. Without the JIT and without compilation, Java stays in the interpreter and becomes comparable to Lua.
2. Zig and D take the second way: one exported function and an ELF library of a few KB to some hundred KB, according to the runtime that is linked. Ruby or Perl would take the third one, with an interpreter of several MB. Check the alignment of the segments before the first test.
3. The order moves. Go, Java, and C# allocate quickly and pay later, in the collector; C depends on the allocator; the interpreters come closer to the others, because the work is done by their library, written in C.
4. The `LOAD` lines of the Python library show `0x4000`. With the script of Free Pascal they show `0x1000`, and `dlopen()` fails on a device with pages of 16 KB.
5. The answer depends on your tree. The useful part is the second question: parsers, network daemons, and HALs that receive buffers from applications are the first candidates for Rust.
6. In a process named `...:sandboxed_process0:...`, with an isolated user identifier (`u0_i...`) and the label `isolated_app`: it has access neither to the files of the application nor to most services. `evaluateJavascript()` sends the text to it and returns the result as JSON.
7. The compiler of AIDL has back ends for Java, C++, NDK, and Rust only. A Go program can call the functions of `libbinder_ndk` through cgo, with the classes written by hand, or stay behind a small C++ or Rust daemon that offers the interface and speaks to it by a socket. In both cases it must be compiled outside Soong, and imported with `cc_prebuilt_binary`.

## Cross-Platform Frameworks: Flutter and the Others {.unnumbered}

1. `gen_snapshot` stops with "Missing table selector metadata! Probably gen_kernel was run in non-AOT mode or without TFA." The analysis of the whole program (*type flow analysis*) is not only an optimization: it calculates which methods each call can reach, and the machine code relies on these tables. Without the widgets of Material, `libapp.so` falls from 3.3 to 2.1 MB: the rest is the framework itself.
2. The line "Using the Impeller rendering backend" disappears, and so do the threads `IplrVkFenceWait` and `IplrVkResMgr`: Skia draws. The size of the package does not change, because the engine contains both renderers.
3. Dart is executed on the main thread, between the vsync callback and the creation of the scene; `1.raster` works next, and queues the buffer of the `SurfaceView`. `RenderThread` has nothing to do.
4. `BatteryManager.getIntProperty(BATTERY_PROPERTY_CAPACITY)` in the handler. For the stream, `EventChannel`: its handler registers a receiver of `ACTION_BATTERY_CHANGED` in `onListen()`, and removes it in `onCancel()`.
5. The creation of the WebView throws an exception, and the application stops. A product must guarantee a WebView provider in the image (`config_webview_packages.xml`), keep it up to date, and show a message in the application instead of a crash.
6. `libflutter.so` and `libapp.so`: Flutter. `libreactnative.so` and `libhermesvm.so`: React Native. `libcoreclr.so` or `libmonosgen-2.0.so`: .NET. `libil2cpp.so` and `libunity.so`: Unity. `libQt6Core_arm64-v8a.so`: Qt. `libgodot_android.so`: Godot. `assets/public/` or `assets/www/`: Capacitor or Cordova.
7. Which version of the framework, and is it still maintained? Are the libraries aligned on 16 KB? Which security notices apply to it since its release? Who rebuilds it, and in how many days? Which plugins need Google services? What are the memory and the first frame on our board? Is the source code of the application delivered, with its build instructions?

## Kotlin in Android {.unnumbered}

1. The mask is 2: bit 1 says that the parameter `port` is missing. The call gives 0 for `port`, a value that nobody reads, 0 for `retry = false`, then the mask 2 and `null`.
2. `f-oW5UthA(Millis)`: an `int` has no value for `null`, so the object is kept. The name is still mangled, because the parameter is a value class.
3. After 3 seconds. `runBlocking` has one thread, and `sleep` blocks it: the other child cannot even fail during this time. The demonstration takes 3,340 ms instead of 266. Cancellation is cooperative: only a suspension point can observe it.
4. The program never ends. After the timeout, `delay` throws at once at each turn, the exception is ignored, and the loop burns the processor. Catch `CancellationException` only to clean up, then throw it again.
5. In our build, `Settings.apk` contains 33,574 classes, of which 5,879 are in `androidx.compose`; SystemUI has 40,305 and 4,995. Each application contains its own copy of the library: it is not in the boot class path.
6. `executor.execute { ... }` in `dispatch()`. The executor must run one task at a time in the order of arrival: a single thread or a serial executor. With a pool of threads, two continuations of different coroutines can cross each other.
7. The standard library: in the boot class path it would hide the one of each application, so it is linked statically and renamed with jarjar. The size: the shrinker removes what is not used (`services/proguard_permission.flags`). The assertions on parameters: disabled by compiler flags. The API: no Kotlin type (`Function1`, `Unit`, `suspend`) in a public signature, because Java programs call it.

## Getting the Source {.unnumbered}

1. `./manifest.py find FILE frameworks/native/cmds/servicemanager/main.cpp` gives the project `platform/frameworks/native` and the commit `593e3052380a...`. The address of the archive of one directory is `https://android.googlesource.com/platform/frameworks/native/+archive/COMMIT/cmds/servicemanager.tar.gz`.
2. The manifest of a build contains the exact commit of each project, and that of the branch contains names of branches or tags: the text of `revision` always differs. Resolve the name of the branch first, with `git ls-remote URL REF` or the superproject, then compare commits. Projects that are only on one side are the first thing to print.
3. No: `grep -o '<project [^>]*' manifest.xml | grep -o ' name="[^"]*"' | sort | uniq -d` prints nothing. If a repository had two paths, repo would keep one object store in `.repo/project-objects/NAME.git` and two working trees.
4. 27 lines `<remove-project name="..."/>` in `.repo/local_manifests/opal.xml`. The other way is `repo init -g default,-trusty`, then `repo sync`.
5. At the clone (commits and trees), then during `git log -p`: each patch needs two versions of a file, so git asks for the missing blobs, by groups. Without `-p` it does not contact the server.
6. `ro.build.fingerprint`, `ro.build.id` (CP4A.261205.010), `ro.build.version.incremental` (the number of the CI build, 17174557 here), and the security patch level. The page of the build numbers gives the tag for a build identifier; for a CI build, the manifest can be downloaded with the number.

## The Build System {.unnumbered}

1. The header that nobody includes changes nothing: no step, unless a `glob` covers it, in which case the analysis runs and finds the same graph. The header included by `greet.h` is not known until the first build that uses it; after that, the `.d` files name it, and each change compiles all the files that include `greet.h`.
2. The change of the body of a function in the library. With `restat`, the table of contents of the library is unchanged and the program is not linked again. Without it, Ninja supposes that each step that ran changed its output.
3. In the build of this book: 442, 200, and 94. `zcat verbose.log.gz | grep -c rustc_wrapper` counts lines that contain the name, so check that a line is one step.
4. As root, `aflags list --plain | grep bluetooth.flags | grep ' disabled'` prints 149 lines. They are declared in the `.aconfig` files of `packages/modules/Bluetooth/flags`. To enable one, add a `flag_value` in the directory of the release, `build/release/aconfig/cp4a/com.android.bluetooth.flags/`, or in your own release configuration.
5. A comparison by content, as `restat` does for generated files. ccache does it: it compares the *preprocessed* source, where comments have disappeared. For C++ headers the build has no equivalent of the table of contents of a library: no tool says that the interface did not change, so the date of the file decides. The preprocessor must also run for each file, which is not free, and a new line in a comment moves the line numbers of the debug information.
6. A generated `Android.bp` file or a `glob` whose directory changes at each build; an environment variable that changes (its name is printed); a product configuration that depends on the date or on `BUILD_NUMBER`. The reason is in the messages of `soong_ui`, in `out/soong.log`, and in the output of `ninja -d explain`.
7. `m services.core services && adb root && adb remount && adb sync system && adb shell stop && adb shell start`. For libbinder: `m libbinder && adb sync system && adb reboot`. The first is loaded by `system_server` only; the second by nearly all the processes, including `init` services started before the framework.

## Describing Modules: Android.bp {.unnumbered}

1. `"opald" depends on undefined module "libopa". Or did you mean ["libopal"]?`, with the file and the line of `opald`.
2. `OpalSettings`: "depends on //...:opal-colors which is not visible to this module", with the line to add to `visibility`.
3. `Android.bp`: a `cc_binary` with `system_ext_specific: true`. The makefile of the product: `PRODUCT_PACKAGES_DEBUG += opal-bench`. The variant of the build is a decision of the product, not of the module.
4. `vendor_available: true` instead of `soc_specific: true`. Two shared variants: `/system/lib64/libopal.so` and `/vendor/lib64/libopal.so`.
5. `/vendor/etc/vintf/manifest/*.xml` and `/vendor/etc/init/*.rc`. Search the name of the file in `out/target/product/NAME/module-info.json`, whose field `installed` lists the paths of each module, or in the code search with `f:Android.bp`.
6. The tool translates the types and the lists. By hand: `LOCAL_MODULE_TAGS` and `LOCAL_PRELINK_MODULE` disappear; copied headers become `export_include_dirs`. An `ifeq` on the processor becomes `arch`, on the product `select()`, and on something that the device knows at run time a property.
7. *Rename*: simple and visible, and each user must change. *Namespaces* (`soong_namespace` and `PRODUCT_SOONG_NAMESPACES`): no change of the code, but the two versions can never be in one product, and an error shows the wrong file. *One common module*: the right solution if the code is really the same; the differences go to a configuration file or a `select()`. It needs an owner.

## Products and Devices {.unnumbered}

1. The list of the inherited makefiles is before the new value: `PRODUCT_LOCALES` is a list, whose first element is the default language. At the end of the file, `en_US` stays first. With `:=` and before the first `inherit-product`, `fr_FR` is first, and the inherited languages follow.
2. `PRODUCT_PACKAGES` has 567 words for `user` and 568 for `userdebug` and `eng`. `PRODUCT_PACKAGES_DEBUG` and `PRODUCT_PACKAGES_ENG` are identical for all variants; only their use differs: `main.mk` installs them or not.
3. `aosp_opal_kids.mk` (inherits `aosp_opal.mk`, other `PRODUCT_NAME` and `PRODUCT_MODEL`, the new packages); a line in `AndroidProducts.mk`; an overlay file `config.xml` that enables the theme; and a module with `overrides: ["App"]` to remove the application, since a makefile cannot take a name out of an inherited list. No file of the device changes.
4. Yes. The policy `signature` accepts an overlay that is signed with the same key as its target, and our two packages have the same test key. With another key, or in a product with real keys, it would be refused.
5. Usually `/vendor/overlay`, `/product/overlay`, and `/apex`, with the prefix of the vendor in their name.
6. 3.4 × 1.06^5 = 4.55 GiB. Add the metadata, 1 MiB for each partition of alignment, and a margin for the snapshots of an update, for example 5.5 GiB. If it is too small, the snapshots go to `/data`, then a day comes when the new system itself does not fit: features must be removed, because the partition table cannot change in the field.
7. "found ELF prebuilt in PRODUCT_COPY_FILES, use cc_prebuilt_binary / cc_prebuilt_library_shared instead". The module gives the build the dependencies, the architecture, the alignment on 16 KB, and the symbols.

## Images and Partitions {.unnumbered}

1. Version 4 since Android 12. A GKI for Arm64 is an `Image`, often compressed (`Image.gz` or `Image.lz4`), and the text `Linux version 6.18...` is visible after decompression. `extract-ikconfig` prints the configuration when the kernel has `CONFIG_IKCONFIG`.
2. The old data stays in these blocks. It is not a problem for the file system, which does not use them, nor for dm-verity, whose tree covers a fixed content (the build writes zeros as "fill", not as "don't care", when they are part of the image). It is one for confidentiality: old data can be read. That is why a wipe is a separate operation.
3. 286392 / 128 = 2238 blocks, then 18, then 1: three levels and 2257 blocks, or 9,244,672 bytes, the value *Tree Size* of `avbtool info_image`. The error correction adds 9,347,072 bytes.
4. For each block, calculate SHA-256 of the salt and the block, and compare it with 32 bytes of the last level, which begins after the 1 + 18 blocks of the upper levels. All the blocks of `system` take 3.5 s in Python on the machine of the book; `odm` is immediate.
5. `lib/modules/modules.load` lists 19 modules. `virtio_pci` (with its two parts `_modern_dev` and `_legacy_dev`) and `virtio_blk` give the disk. They cannot be in `/vendor_dlkm`, because this partition is inside `super`, on this disk.
6. `Partition vendor_a is part of group small which does not have enough space free (4194304 requested, 0 used out of 1048576)`.
7. `3a ff 26 ed` is the magic number of the sparse format: the file was copied with its chunks. Use `fastboot flash super super.img`, or `simg2img super.img raw.img`, then `dd` with the raw image.

## Running and Talking to Android {.unnumbered}

1. `r=host-serial:SERIAL:features; printf '%04x%s' ${#r} "$r" | nc -q 1 localhost 5037` gives a list separated by commas. Without `shell_v2`, no exit status and mixed outputs; without `sendrecv_v2_zstd`, files sent without compression; without `delayed_ack`, one message in flight for each stream.
2. Send `LIST` with the length and the path, then read replies: `DENT` is followed by four words (mode, size, date, length of the name) and the name, until `DONE`, which is followed by the same four words.
3. Each small file costs several messages and waits for a reply: one round trip or more for each file. `tar` puts all the files in one stream, whose messages are full.
4. The library was not installed in the staging directory (`m MODULE` for another variant or product, or `ANDROID_PRODUCT_OUT` of another terminal), or it has the same size and date. `adb sync -l` lists what would be copied; `md5sum` on both sides decides.
5. 1.1 GB / 256 MB: five. If the image is not sparse, `fastboot` cuts it itself into sparse images, each of which begins with a "don't care" chunk that skips what was already written.
6. `vbmeta` still contains the root of the hash tree of the old partition. Flash the `vbmeta.img` of the same build, or, on an unlocked device in development, `fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img`.
7. GPT and bootloaders by the ROM of the SoC, common image, test system, calibration and serial number, attestation keys, final test, then the operations without return: rollback counters, RPMB key, fuses, lock. After the factory, an update signed by you must be possible, and a repair by the recovery; a complete flash only for your workshop, with a procedure that needs your key.
8. `repack.sh`, `adb reboot fastboot`, `fastboot flash init_boot new.img`, `fastboot reboot`. `sha256sum /dev/block/by-name/init_boot_a`, as root, compared with the file; a property added to `system/etc/ramdisk/build.prop` is another proof. To return, flash the original, or start the device again with `--noresume`.

## Using adb, fastboot, and the Android Tools of Linux {.unnumbered}

1. The outer loop stops after its first line. `adb shell` sends its standard input to the device, so it reads the rest of the list, which was for `while read`. `</dev/null` or `adb shell -n` gives it an empty input. The test `each` still passes when it is called alone: the fault appears only inside a loop.
2. 1, then 0 and 0. The shell protocol carries the status in a packet of type `kIdExit`, which `read_and_dump_protocol()` returns. The old protocol of `-x` and the service `exec:` are only a stream of bytes: at its end, adb knows nothing more.
3. On the device of this book, `adb pull` copies 373 files as the user of the workstation, with the date of today and without the symbolic link; it skips 6 files that the user `shell` may not read, among them parts of the SELinux policy. The archive has the 379 files, their owners, their modes, and the date of the image, 2009-01-01. `adb pull -a` keeps the date and the mode, not the owner.
4. The essential lines are below. Save the output of `getvar all` once and make a false `fastboot` that prints it: then the four refusals (product, lock, missing partition, image that is too large) can be tested without a device. Add the slot to the name of the partition before you look for its size, compare the size of the unpacked image and not of the sparse one, and check everything before the first write.

        all=$(timeout 30 fastboot getvar all 2>&1 | sed 's/^(bootloader) *//')
        var() { sed -n "s/^$1: *//p" <<<"$all" | head -1; }
        [ "$(var product)" = "$product" ] && [ "$(var unlocked)" = yes ] || exit 1
        size=$(var "partition-size:$name$slot")
        [ "$(stat -c %s "$file")" -le $((size)) ] || exit 1

5. On Cuttlefish, 1000 exchanges take 33 s, 41 ms each, while `adb push` of 100 MB reaches 258 MB/s. The connection is fast but each small message waits. 40 ms is also the time for which TCP in Linux may hold back an acknowledgment, which is a first place to look. A protocol with many short questions and answers is slow through a forwarded port; send several requests at a time. Over USB the exchange is shorter, but the rule is the same.
6. `CNXN` in both directions, then `OPEN` with the name of the service, `OKAY`, `WRTE` and `OKAY` in each direction, and `CLSE`. On Cuttlefish there is no `STLS` and no `AUTH`, because the device does not require a key.
7. In the upper layer of the overlay: `/mnt/scratch/overlay/system/upper/etc/`, on the logical partition `scratch`. `mount | grep overlay` shows it, and the original file is still in the lower layer. `adb enable-verity` and a reboot remove the overlay and restore the checks.
8. There is no single answer, but the page must begin with what the user sees, not with the name of a mode; it must say which action erases the data; and somebody who did not write it must try it on a device with a damaged `boot`, `system`, then `vbmeta`.

## SDK, NDK, and Public Components {.unnumbered}

1. `mksdk.sh build` stops with the difference `method public static String getBoard();`; `update-api` writes it in `api/current.txt`, and the build succeeds. To add a method is compatible. To rename one is to remove it: `error: Binary breaking change: Removed method org.example.opal.OpalInfo.getSdkVersion() [RemovedMethod]`. Keep the old method, mark it `@Deprecated`, and let it call the new one.
2. From the shell, `SurfaceFlinger` and `getDeclaredInstances()` answer, and `vold` is `null`. From an application, `SurfaceFlinger` also answers: the method is in the list `unsupported`, and SELinux lets the applications find this service. `vold` is `null`, with `avc: denied { find } ... name=vold scontext=u:r:untrusted_app`: SELinux, for the name of the service. `getDeclaredInstances()` throws `NoSuchMethodError`, with `hiddenapi: Accessing hidden method ... api=blocked`: ART, for the method. The class loads in all cases, because the extended `android.jar` is only used by the compiler.
3. In the stub of level 36, `llvm-nm -D` shows one more symbol, with the version `LIBOPAL_36`. The client that uses it does not link with the stub of level 35: `ld.lld: error: undefined symbol`. Linked with the stub of 36 and started on a device with the old library, it stops before `main()`: `CANNOT LINK EXECUTABLE ... cannot locate symbol`. The stub moves the error to the workstation of the partner.
4. Take the undefined symbols of the library and look for the first directory `sysroot/usr/lib/TRIPLE/LEVEL` of the NDK whose stubs contain them all. The library of Flutter of our example needs 24, that of Python 24 (`preadv`, `lockf`), and a small JNI library 23. A program that uses the predicted presentation times of `AChoreographer` needs 33. The program may need more: `dlsym()` leaves no trace in the table.
5. In December 2026: platform 37.2, 68 MB; build tools 37.0.0, 66 MB; platform tools, 10 MB; command-line tools, 172 MB; emulator, 350 MB; image without Google services, 1,122 MB; NDK r30, 739 MB. That is 2.5 GB to download, and more on the disk. The system images are in other indexes: `--index sys-img/android/sys-img2-4.xml`.
6. The last release was `android17-6.18-2026-12`, build 17326263. The certified images are for arm64, but the same build also has the target `kernel_x86_64`, whose `System.map` can be compared with the virtual device: 199,091 names in common, 3,660 only on the device, 6,927 only in the release. The branch is the same, the device has an older revision, and the optimizer creates names such as `NAME.cold`. A module depends only on the list of exported symbols, which does not change in a release branch.
7. For Java: the stubs, not the library, with the signature file and the list of changes. For C: the header, the stub library or the `.map.txt` file, and one stub for each level that you support. For both: a documentation, a license for each file, a number of level that the program can read, and a rule about the removal of functions. The tests: metalava `--check-compatibility:api:released`, a comparison of the ABI (`abidiff`, `header-abi-diff`), and the old client programs, not rebuilt, on each new image.
8. Look for the difference between "use" and "redistribute". Apache 2.0 and BSD allow the redistribution with the text of the license and the notices; GPL and LGPL demand the source; the license of the SDK forbids it, except for the parts under an open source license; proprietary files of a device belong to the contract with their supplier, and those that you found on a server or in a factory image have no license for you at all.

## The Complete Boot Sequence {.unnumbered}

1. After a reset, the largest differences are between `post-fs-data` and `zygote-start` (creation of the keys, format of `/data`, first activation of the APEXes) and in the package manager (first scan of all the packages, `odrefresh`). The kernel and the first stage do not move.
2. The command is `boot-recovery`. The field `recovery` is empty, or contains `recovery` and one argument by line.
3. If you mark the current slot as unbootable, the bootloader starts the other slot at the next start; if that one is not bootable either, the device stays in fastboot. Mark it as active again before you restart.
4. The parameters of the vendor come from the `vendor_boot` image (`BOARD_BOOTCONFIG`); those that change from one device or one boot to the next (serial number, slot, state of Verified Boot, reason) come from the bootloader; those compiled into the kernel (`CONFIG_CMDLINE`) appear at the beginning or at the end of `/proc/cmdline`, according to the configuration.
5. A failure may be a freeze or a power cut, after which no program can write anything. What was recorded before the attempt is certain.
6. Six seconds. `dm-verity` replaces it: each block is verified when it is read, with a hash tree whose root only is signed.
7. In the order in which they disappear: `console-ramoops` in pstore (overwritten by the next crash, lost if the power is cut); the persistent log, if it is enabled (rotation); the stack traces in `/data/anr` and `dropbox` (limited number). Collect `bugreport` first: it contains all three.

## init, the First Process {.unnumbered}

1. The table of a linear target gives the first sector inside `super`: `0 N linear MAJ:MIN START`. Multiply `START` by 512 for the offset in bytes. `lpdump` shows the same value for the extents of the partition.
2. Search for `init first stage started`, `init second stage started`, and the line of SELinux between them. On most devices, the first stage is the longest of the three, because it waits for the storage driver.
3. `init` ignores `precompiled_sepolicy` and compiles the policy from the CIL files at the beginning of the boot, which takes a few hundred milliseconds more on a fast device, and more on a slow one.
4. `vold` belongs to the bootstrap namespace: it only sees the APEXes that are activated early. `system_server` sees all of them.
5. The first line is `init: Reboot start, reason: ...`. `Stopping N services by sending SIGTERM`, then `SIGKILL`: the second number is that of the services that did not obey. The time is that of the line `So far shutdown sequence took`.
6. The initial file system (`rootfs`) cannot be unmounted. Without the deletion, its content would remain in memory until the next restart.
7. The order would no longer be predictable, whereas hundreds of actions rely on it (create a directory, then change its owner); and two commands could modify the same mount table or the same property. Parallelism belongs in the services.

## Services, Properties, and Devices {.unnumbered}

1. The answer depends on the device. Typical reasons: mounting (`vold`), network configuration (`netd`), access to all processes (`lmkd` keeps only capabilities). Several daemons start as root and drop their rights after they have opened a file.
2. Look for `exec`, `exec_start`, `wait_for_prop`, `wait`, `mount_all`, `load_exports`, and `restorecon_recursive`. Everything that does not prepare `/data`, the keys, or the APEXes is a candidate.
3. Service with `disabled` and `oneshot`; action `on property:sys.boot_completed=1` that starts it. Rules: a domain with `init_daemon_domain()`; the right to read `sysfs_batteryinfo` or to call the health HAL; `set_prop()` on a property type of your own.
4. Those that are set again and again with a counter or a boolean: `sys.usb.state`, `wlan.driver.status`, `init.svc.*`, `cache_key.*`. The last family tells applications that a value in their cache is no longer valid.
5. The value and the serial number, whose low bit is 1 during the write; the length, in the high byte of the serial number. In the header, the global serial number, on which `__system_property_wait_any()` waits.
6. `running`, then `restarting`, with one start every 5 seconds: `init` waits until 5 seconds have passed since the previous start. If the service is `critical`, the device restarts when it has exited more than four times in four minutes.
7. Useful: restart a function that has failed by setting the same value again (USB configuration). Dangerous: an action that sets its own property loops forever, and an action that mounts or formats something is executed twice.
8. For `/dev/bus/usb/001/002`: `/dev/bus/usb/* 0660 root usb`. For `/dev/block/loop0`, no line corresponds: `ueventd` applies its default, mode 0600 and owner root.

## From the Zygote to the Home Screen {.unnumbered}

1. Usually `boot_progress_pms_ready` to `boot_progress_ams_ready`, and the time until `enable_screen`, because they depend on the work of many threads. Airplane mode mostly changes what happens after `sys.boot_completed`.
2. `M` or `A` in the last column but one answers the second question. Only a step on the main thread is certain to delay the boot.
3. `sys.boot_completed=1` and `LOCKED_BOOT_COMPLETED` are there, `BOOT_COMPLETED` is not. The persistent applications and those with `directBootAware` components run. `ls /data/data` shows encrypted names: the keys are not installed.
4. With `c`, the animation ends only after the current part is over: up to 5 seconds more. With `p`, it stops at once.
5. The milestones from `boot_progress_start` on are repeated, but not those of the kernel and of `init`. The HALs, `vold`, `logd`, and `servicemanager` have not restarted. The counter has increased by one.
6. Declare one receiver with two actions and `directBootAware="true"`, and log `SystemClock.elapsedRealtime()`. Without a screen lock, expect the two dates on each side of `sys.boot_completed`.
7. Obtain the service from phase 500 on, but not its answer: the telephony application is not running yet. Register a listener (`TelephonyCallback`) at phase 600 or 1000, and treat the absence of an answer as "not in a call, unknown".

## Boot Time, Boot Modes, and Boot Repair {.unnumbered}

1. Disk: `iowait` is high and `idle` is low. One thread: `idle` is close to `(N-1)/N`. Processors: `user` + `sys` close to 100%.
2. `adb shell su root dmesg | grep 'took [0-9]*ms'`. On the path: everything executed by `init` itself between `early-init` and `zygote-start`. The actions triggered by a property after `boot` are not on it.
3. For a standard deviation *s*, the uncertainty of the mean of *n* boots is about *2s*/sqrt(*n*) with 95% confidence. With *s* = 200 ms, at least 32 boots of each version are needed to prove a difference of 100 ms (the variances of the two series are added).
4. `exec_start` delays all the milestones that follow by 3 seconds; `start` changes nothing, unless another action waits for the service.
5. No Zygote, no `system_server`, no `/data` mounted; `/` is a ramdisk, and `ro.bootmode` is `recovery` or empty, according to the bootloader.
6. `system_gsi` appears (from `/data`), and `userdata` is replaced by `userdata_gsi`. `vendor` has not moved.
7. Among others: the APEXes updated in `/data/apex`, the applications installed by the user, the keys and settings of `keystore2` and of the lock screen, the compiled files in `/data/dalvik-cache` and `/data/misc/apexdata`.
8. For example: `fastboot getvar all` (slot, tries, state); `fastboot oem dmesg` or the serial console, if they exist; `fastboot --set-active=other` and restart, to know whether the old version works; start the recovery and read `/sys/fs/pstore`; flash the complete set of the last known good version. In each case, write down what the answer excludes.

## Bionic: the C Library and the Linker {.unnumbered}

1. *"No such file or directory"* is about the interpreter `/lib64/ld-linux-x86-64.so.2`, which Android does not have. Copy this file and `libc.so.6` of the PC next to the program, then start the interpreter yourself: `./ld-linux-x86-64.so.2 --library-path . ./hello`. This works on our device, because the kernel interface is the same.
2. All the libraries of `/system/lib64`, as from `/data/local/tmp`, but not `libnetd_resolv.so`. The namespace `default` of the section `[isolated]` has no path of its own, only a link to `system` with `allow_all_shared_libs = true`; it has no link to the APEX that contains `libnetd_resolv.so`.
3. `/data/local/tmp` belongs to the section `unrestricted`, where `/system/lib64` is visible. `/vendor/bin` belongs to the section `vendor`: `libgui.so` is neither in `/vendor/lib64` nor in the LLNDK. The interface to use is `libnativewindow.so`, or an AIDL service. (With `libcutils.so` or `libutils.so` the program would work, with the *copy of the vendor*.)
4. The first makes one system call, `futex(FUTEX_WAIT)`, and sleeps until the change. The loop makes ten `clock_nanosleep()` calls per second and wakes up the processor each time. In both cases the reading itself makes no system call.
5. No. `malloc(100)` returns a block with 128 usable bytes (`malloc_usable_size()`): the next header is not touched before the 29th byte. HWASan or MTE sees it earlier (they work by 16 bytes), and GWP-ASan sees it at once if it has chosen this block.
6. If a library shows 4096: compile again with the NDK r28 or later, or with `-Wl,-z,max-page-size=16384`; update the libraries of third parties; then check the alignment in the APK with `zipalign -c -P 16 -v 4`.
7. Two among these: no names of hosts and no users; it ignores the time zone, the proxy, and the VPN; its allocator has none of the protections of the system; the LGPL has obligations for a static link; a security fix of the library requires a new version of the program.

## Native Daemons and Tools {.unnumbered}

1. `vold` mounts file systems and handles the keys of the kernel. `netd` keeps `NET_ADMIN` and `NET_RAW`, and changes users. `installd` creates directories for all the users (`CHOWN`, `FOWNER`, `SETUID`). The `.rc` file of the last two limits them to a list of capabilities. `storaged` keeps only one, `DAC_READ_SEARCH`.
2. `logcat -S` gives the total since the start and what remains now. The loss has two places: `logd` removes the oldest messages when the buffer is full, and `liblog` drops messages when the socket is full. The second loss appears as an event with the tag `liblog` in the buffer `events`, with the number of messages.
3. The same messages, without the formatting. An application receives only the messages of its own UID, unless it has the permission `READ_LOGS` and the user agrees: `logd` compares the UID of each message with the one of the reader.
4. Most threads stop in `__epoll_pwait` (a loop of events), in a `futex` (a condition variable), or in `ioctl` called by `talkWithDriver` (a Binder thread). `wchan` gives the kernel function, such as `do_epoll_wait`, without the reason in the program.
5. Nowhere in the first case: `init` opens `/dev/null` for the three descriptors. With `logwrapper`, in `logcat`, with the name of the program as the tag. The option `stdio_to_kmsg` of the service sends it to the log of the kernel.
6. `pm` and `input` are scripts that call `cmd package` and `cmd input`. `svc` is a script that starts a virtual machine with `app_process`. `dumpsys` and `screencap` are native programs.
7. It would write to its own socket: at best a loop, at worst a deadlock when the buffer is full. It writes to `/dev/kmsg`, which `init` opens for it (`file /dev/kmsg w`). `logd` then reads this message from `/proc/kmsg` like the others.

## Binder in the Kernel {.unnumbered}

1. The first `BC_TRANSACTION` asks handle 0 for the service (code 3); the reply has 1 object, which becomes handle 1. `BC_ACQUIRE` takes a reference before `BC_FREE_BUFFER` returns the buffer that contained it. The code `0x5f4e5446` (`_NTF`) asks the object for the name of its interface. Without `BC_RELEASE`, the handle would leak; without `BC_FREE_BUFFER`, the memory of the buffer.
2. One: the second transaction waits in the queue of the process. For two threads, start another thread that sends `BC_ENTER_LOOPER` and reads; or, like `libbinder`, declare a maximum with `BINDER_SET_MAX_THREADS` and answer `BR_SPAWN_LOOPER` with a thread that sends `BC_REGISTER_LOOPER`.
3. The line `node` of the process ends with the list of the processes that hold a reference. With the C driver, `dumpsys --clients` gives the same list; with the Rust driver of our device, it is empty, because the tool does not understand the text.
4. The list makes 1.2 MB, the area of the receiver has 1 MB less 8 KB, and it is shared by all the transactions in progress. In the laboratory the list was shorter. Return pages (`ParceledListSlice` in the framework), or a file descriptor: shared memory or a pipe.
5. Without the flag, five lines `pending async transaction`. With the flag, one: the driver removed each time the transaction that waited, since the sender, the target, the code, and the flags are the same. (Without `SIGSTOP`, there is nothing to see: `BINDER_FREEZE` does not stop the threads, and the server empties its queue.)
6. It gets 0. `getCallingUid()` remains correct. To identify an instance, the client must give a Binder object when it registers, and the service must keep it.
7. The driver translates the objects of the buffer (handles, descriptors) and reads them again when the buffer is freed, to release the references. A process that can write there would make it release references that it does not own, or replace a value after its verification. It would also change data while another thread of the service reads it.

## AIDL: Interfaces and Services {.unnumbered}

1. The answer starts with the status (0: no exception) and the number of elements (4). Each element is a marker (1: not null), the size of the parcelable (0x1c), then its fields: channel, unit, the value as an IEEE 754 float (`41ac0000` is 21.5), the time on 8 bytes, and `ffffffff` for a null text.
2. The medians are the same. On our device the 99th percentile of a ping goes from 1 to 4 ms with one thread to 0.15 to 0.26 ms with four: with one thread, a call waits for the ones of the three other clients.
3. The codes follow the order of the methods, so that all of them move by one. `read(1)` arrives as `readAll()`, and the client cannot decode the answer: *"EX_TRANSACTION_FAILED: BAD_VALUE"*. The case of `setLabel()` is worse: it executes `subscribe()` with the wrong arguments, and nobody is told, because the call is one-way.
4. Synchronous: the thread of this subscription waits forever; `binder_logs/proc/PID` shows an outgoing transaction whose age grows. If the call came from a thread of the pool, a few stopped clients would block the service. One-way: the samples wait in the area of the client. A thousand samples of about 120 bytes still fit; a few thousand fill the half reserved for one-way calls, and `onSample()` returns an error.
5. `FAILED_TRANSACTION`, in 12 to 30% of the calls on our device: four times 300 KB do not fit in the 1 MB of the server. During this time, *every* client of this service process can receive the same error, even for a small call. The replies fill the area of the client in the same way.
6. At the end, with a default value that means "unknown": `int samplesPerSecond = 0;`. An old server sends a shorter parcelable, and the new client keeps the default. Then update and freeze a new version.
7. Take ownership (it is closed in all cases); check the type with `fstat()`: a pipe can block the thread forever, so accept only a regular file, or read it in a thread of its own; check the access mode with `fcntl(F_GETFL)`; limit the size that you read, whatever `st_size` says. The sender can still change the content and the position: use `pread()`, copy, then validate the copy.

## Hardware Abstraction Layers {.unnumbered}

1. On our device two: `boot`, which writes in raw partitions the slot to start, and `nlinterceptor`, which acts on the netlink messages of the network. All the others have a user of their own, `system`, or `nobody`. A HAL as root on a product deserves the question.
2. `IOpal.aidl` (at the end), the directory `current` of `aidl_api`, `service.cpp`, the VTS test, then the frozen version 3, the version in the manifest, and the matrix. If the method is put first, `aidl --checkapi` says that the codes of the next methods have changed: an incompatible change.
3. `sepolicy.sh` accepts it: a permission that is missing is not an error of the policy. On a device, `addService()` is refused (`avc: denied { add }`), the service exits, and `init` starts it again and again. The rule `neverallow` that protects the service from other clients disappears too.
4. With the test of the version: one test skipped, no failure. Without it: `readTemperatures()` returns `STATUS_UNKNOWN_TRANSACTION`, and `ASSERT_TRUE` reports a failure, although this HAL is correct for the level of its device.
5. `IVibrator` and `IVibratorManager` in versions 1 to 2 at the levels 7, 8, and 202404; 1 to 3 at 202504; 1 to 4 at 202604. A device keeps the matrix of the level with which it was launched.
6. The driver reports the death. `servicemanager` removes the name; `cameraserver` receives `binderDied()`, removes the cameras of this provider, and closes their clients; the application receives `onDisconnected()` or `onError()` of `CameraDevice.StateCallback`. `init` receives `SIGCHLD`, and starts the service again. The HAL registers, `servicemanager` tells `cameraserver`, which had asked for a notification, and the cameras are available again. The application must open its camera itself.
7. Lost: the separation (a change of the kernel driver breaks the system image), the tests (VTS), the replacement by a simulation, and the policy: `system_server` would need access to a file of the vendor, which a `neverallow` rule can forbid. Gained: one process less and a few hundred lines. For a value that only one vendor program reads, a file is enough; between system and vendor, use a HAL.

## The Android Runtime {.unnumbered}

1. Seven methods belong to other classes: `PrintStream.println(Object)`, `Object.<init>`, `String.length` and four methods of `StringBuilder`. The table is sorted by class, then by name, and `Ljava/io/PrintStream;` is the first class: the index of `println` is 0.
2. The six parts have 6.1, 6.2, 6.1, 6.2, 5.8 and 14.2 MB. All have the same 344,833 strings: since the version 041 the parts of a container share their tables, and the shared data is stored at the end of the last part.
3. After the use, the runtime has written `/data/misc/profiles/cur/0/PKG/primary.prof`. After the command, the state goes from `verify` to `speed-profile`, the `.odex` is larger and an `.art` file appears; the profile is now in `/data/misc/profiles/ref/PKG/`. For the Dialer: 123 KB of `.odex` with `verify`, 734 KB with the profile, plus an app image of 186 KB. `pm compile --reset PKG` goes back, `pm art clear-app-profiles PKG` removes the profiles. If the profile is empty, the state stays `verify`: the application has not run long enough.
4. `kill -3 $(pidof com.android.systemui)` as root, then read the newest file of `/data/anr`. In our trace: `Zygote loaded classes=20514 post zygote classes=19886`, and `globals=959 (plus 93 weak)`. The pauses are the lines `(Paused)` of the collectors. Delete the file afterward.
5. It depends on the reference. The reference of an *argument* is an address in the stack of the call: at the next call, the old value designates the new argument, and the program silently works on the wrong object, with or without CheckJNI. A reference returned by `NewStringUTF()` is an entry of a table that was emptied at the return: without CheckJNI our test read lengths of 0 and 9 for a string of four characters; with `-Xcheck:jni` the runtime aborts. A silent error is the worse of the two: use `NewGlobalRef()`.
6. The service is `batteryproperties`. Get its binder with `ServiceManager.getService()`, convert it with `IBatteryPropertiesRegistrar.Stub.asInterface()`, then call `getProperty(4, value)` with an object `BatteryProperty`; 4 is `BATTERY_PROPERTY_CAPACITY`. `value.getLong()` gives the same percentage as `dumpsys battery`.
7. The machine code contains assumptions about the boot class path (inlined methods, offsets of fields), and the file `.odex` has its checksums. A module that changes a library of the boot class path makes this code invalid: the runtime ignores it, and the application is interpreted, then compiled by the JIT. First mechanism: `odrefresh` compiles again, at the boot, the boot image and the code of `system_server`. Second: the ART Service compiles SystemUI and the launcher at the boot with the reason `boot-after-mainline-update`, but with the filter `verify` by default, then all the applications with `bg-dexopt` when the device is idle. For this product, set `pm.dexopt.boot-after-mainline-update` to `speed-profile` or `speed`, and measure the cost at the boot.

## The Java Stack over Time: File Formats and Performance {.unnumbered}

1. In the Calendar application: the section `code`, 189 KB for 2,141 methods, then the strings (105 KB) and the debug information (20 KB). R8 removes the unused methods and shortens the names, so `code` and `string_data` become smaller. The debug information holds the line numbers, for the stack traces: without `-g`, `javac` writes none.
2. The strings are sorted by their content, and the position in the table is the index. A string that goes to the end takes the last index, and the strings after its old place lose one. All instructions `const-string` that name them change too, so two DEX files with one different text can differ in many places.
3. The CRC-32 of `classes.dex` in the ZIP directory of the APK is the checksum in the VDEX. With `verify` the sections are the same, but the `.odex` contains no compiled method: 279 KB against 70 MB for the Settings application.
4. `artfile.py boot.art` gives the address 70000000 and 14 components: the files of the main boot image follow each other. `boot-framework-adservices.art` is a *boot image extension*, made separately: it needs the range 70000000-72260000 and begins at its end. In a process all the addresses are moved by the same random distance, 0x4d4000 in our `zygote64`.
5. `profman` prints the methods under `startup methods` only: `S` means "used during the start", `H` "hot", `P` "after the start". They are still compiled: `ProfileCompilationInfo::IsMethodForCompilation()` accepts the hot methods, and the startup methods if the device is not in the low memory mode. On a Go device, the letter would make the difference.
6. Very little: in our five passes, the medians moved in both directions, within the noise. The loops make hundreds of thousands of iterations, so the counter reaches 65,535 almost at once; the first round is long because the compilation itself takes time. The option matters for methods that are called some thousands of times.
7. In the `.vdex`, the checksums of the DEX files and of the class loader context; they are the same if the APK is. In the OAT header of the `.odex`: the version of the format, the instruction set and its features, and the key `bootclasspath-checksums`, which changes with the build. ART then uses the VDEX if it can, and ignores the machine code.

## The Zygote {.unnumbered}

1. For Contacts, Clock and Messaging, the RSS is 170, 200 and 196 to 213 MB, and the PSS 11, 35 and 37 to 51 MB. The difference is the memory that came with the fork and the files that everybody maps. The sum for all the children of `zygote64` grew by 36 MB in a first run and by 103 MB in a second one: the other programs of the device move at the same time, so repeat the measure before you give a number. The PSS of the older processes falls a little at each start, because the shared pages are divided by one more process.
2. In our log, 18 to 45 ms for the applications, and 530 ms once on a busy machine. `am_proc_start` is written when the zygote has answered with the pid, so the `fork()` is before the interval. It contains the specialization, the start of the runtime threads and `ActivityThread.main()` until `attachApplication()`. It contains neither the loading of the APK, nor `Application.onCreate()`, nor the first image: these come after the bind.
3. In the namespace of `zygote64`, `/storage` is empty of volumes: `/storage/emulated` does not exist. An application has a mount of `/storage` of its user, with the FUSE file system of the media provider. The argument is `--mount-external-default` (or another mode), with the UID, which gives the user, and `--target-sdk-version` for the older rules. The shell has the namespace of `init`, where `vold` makes the mounts of the user 0.
4. The PSS of each instance contains its share of the 20 MB: 20 divided by the number of processes that map the pages, counting the application zygote. The private memory does not change. If a service writes in the array, each page that it writes becomes private: 4 KB for one byte. 
5. The rule accepts it: `system_server` has the UID 1000, and `minChildUid()` returns `SYSTEM_UID`, so 1000 is the smallest UID that it may ask for. With 0, `applyUidSecurityPolicy()` throws `ZygoteSecurityException`, "System UID may not launch process with UID < 1000". Only a caller that is root, or a device in factory test mode, may do it.
6. The first `fork()` fails: `FileDescriptorInfo::CreateFromFd()` in `core/jni/fd_utils.cpp` finds a character device that is not on the list and aborts the zygote with "Not allowlisted". `init` starts the zygote again, which fails again: the device does not boot. Open the file in the application, or after the specialization.
7. To install a filter, a process needs `CAP_SYS_ADMIN` or the attribute *no new privileges*. The zygote uses the capability, and `setresuid()` takes it away, so the filter must come before. The second filter allows only the UIDs of the isolated range of this application: installed before, it would forbid the `setresuid()` to the UID of the application zygote itself.

## The System Server {.unnumbered}

1. `system_server` answers for most of them, with the same number: the Binder threads belong to the process, and not to a service. In our test, 28 of 28 for `activity`, `package`, `window` and `battery`; `SurfaceFlinger` and `phone` are other processes, with 5 and 16.
2. Not on a watch: `TextServicesManager`, `VpnManagerService`, `SearchManagerService`, `TwilightService`, `GameManagerService`. Only on a watch: `WearPowerService`. To remove a service without a patch, look for its condition: a feature (`PackageManager.FEATURE_...`), a resource such as `config_enableWallpaperService`, a property `config.disable_...`. If there is none, a patch is necessary, and the applications that call the service must accept `null`.
3. Usually none: `279 threads, 0 blocked` on our device. The threads wait for messages or for Binder calls, and hold no lock. During an installation, some threads wait for the lock of the package manager for a short time; a chain in two traces taken some seconds apart is a problem, a chain in one is not.
4. Two Binder services, `battery` and `batteryproperties`, and the local service `BatteryManagerInternal`. It acts on one phase, `PHASE_ACTIVITY_MANAGER_READY`, when a dialog can be displayed. The health HAL calls it on a Binder thread, the state is protected by `mLock`, and the broadcasts are sent by its handler, on the thread that created the service.
5. As root: `p=$(dumpsys --pid secure_element); kill -STOP $p; ./minidumpsys -t 2 secure_element; kill -CONT $p`. The program returns after two seconds: `secure_element did not finish in 2000 ms`. Choose a small service, and do not forget `SIGCONT`: other processes wait for it too.
6. The service that calls the HAL holds its lock for 70 seconds; `ActivityManager` waits for it with its own lock, and soon each application that starts, stops or receives something waits too. The screen no longer reacts. After 60 seconds, the Watchdog kills `system_server`; the dropbox has `system_server_pre_watchdog` and `system_server_watchdog`, with a chain that ends in `BinderProxy.transactNative`. Corrections: read the values under the lock, release it, then call the HAL; or make the interface `oneway` with a callback. A time limit in the service is a complement.
7. The new process would find a world that belongs to the old one: applications that hold references to dead services, tokens, windows. The code of the framework supposes that it starts before every application. To kill the zygote kills all applications with it, and gives a clean and tested path, the same as at the boot.

## Activities, Processes, and the Activity Manager {.unnumbered}

1. The same: cached, or *previous* for a short time. The launcher draws the widget from a description, the `RemoteViews`; the process of the application is not needed after the update. It becomes a receiver, value 0, during each `onUpdate()`. A widget with a list is different: its `RemoteViewsService` is bound while the list is read.
2. Do not open the activity first: `cmd deviceidle tempwhitelist org.example.states`, then `am start-service -n 'org.example.states/.Life$Work'`. The value is 500, in the state `SVC`. The method that must not run is `Screen.onCreate()`: a process that has shown an interface goes to the cached list, even with a started service.
3. The limit is 10 seconds for a broadcast in the foreground queue and 60 seconds for the others, and the multiplier of the virtual device is 3. With `-f 0x10000000` (`FLAG_RECEIVER_FOREGROUND`), the event `am_anr` came 30 seconds after our command. Without it the limit is 180 seconds, so a receiver blocked for 100 seconds ends normally. `dumpsys activity exit-info` says `reason=6 (ANR)`, `bg anr: Broadcast of Intent`.
4. One second more for `TotalTime`, although the activity does not use the provider: all providers of a process are created before `Application.onCreate()`. Libraries that initialize themselves with a provider do the same to every start of your application. `androidx.startup` groups them, and lets you remove some.
5. In our test, `content call` thawed the process, which answered with the same pid: the activity manager unfreezes a process before it gives its provider to a client. The process is killed, with the reason `FREEZER`, when a transaction arrives by a reference that somebody already has, because the activity manager does not see it.
6. `dumpsys activity exit-info PKG` gives the reason: crash, ANR, low memory, stopped by the user, excessive use. Then `dumpsys dropbox --print` for Java crashes and Watchdog; `/data/tombstones` for native crashes; `/data/anr` for blocked threads; `dumpsys meminfo` and `/proc/pressure/memory` if the reason is the memory. If nothing is there, check `getprop ro.boot.bootreason` and `sys.system_server.start_count`: perhaps the device, and not the application, has restarted.
7. Persistent: always present, value -800, never frozen, so 100 ms is easy; it must be in the image, and its memory is never given back. Foreground service with the type `connectedDevice`: possible for an application of a store, with a notification; it is started again after a kill, with a delay. Native daemon: independent of the framework, ready before it, survives its restart; no Android API. For a bus that also matters during the boot, the daemon receives and filters, and an application displays.

## Memory: From an Allocation to a Kill {.unnumbered}

1. After the `fork()`, parent and child map the same 32 MB: each one counts one half, so 16 MB and the rest of the program. When the child writes the first half, the kernel copies these pages. They become private: the child has 16 MB of its own, plus one half of the 16 MB still shared, 24 MB in total.
2. The class *cached* grows, while *foreground* stays small. After the return to the home screen, the anonymous memory of the cached processes goes to the zram: the PSS falls and the column SWAP grows. The memory of the persistent processes does not move.
3. With `memory.max`, the kernel kills the program (`oom_kill 1`). With `memory.high`, nobody is killed: the kernel makes the program wait at each allocation. In our test without swap, a program that wanted 72 MB with a limit of 64 MB was not finished after 25 seconds, with a thousand `high` events. It is a brake, useful only if there is something to reclaim.
4. On the virtual device, the largest is `vulkan.pastel.so`, the software renderer: 22 MB of RSS and 3.6 MB of PSS, because about nine processes share it. For SystemUI alone, the gain would be the private part only, 1.3 MB. The PSS is the right column to compare processes, the private memory the right one to estimate a gain.
5. First `ro.lmk.thrashing_limit` and `ro.lmk.swap_free_low_percentage`, the size of the zram, and the number of cached processes; then ask why the player is not a foreground service, whose value is below 200. Do not lower the limit of visible applications: the camera needs its memory, and the player is a service that the user hears, so it must have the right importance.
6. The first two columns of `/sys/block/zram0/mm_stat` are the original and the compressed size. A larger zram is a bad idea when the ratio is low (pictures, encrypted data), or when the processor is already busy: `kswapd` compresses, and the system becomes slow before it kills something.
7. On a device with 4 GB, the limit is 2 GB if the application is visible, and 1 GB if not: 1.2 GB is accepted on the screen, and is over the limit as soon as the user leaves. The kernel reclaims from 90 % of the limit, then one of the processes is killed. Release the pictures in `onTrimMemory(TRIM_MEMORY_UI_HIDDEN)`, move the work to a separate process, or change `memory-limiter-config.xml` if the device has only this application.

## The Package Manager {.unnumbered}

1. The code path changes, because its random parts are new at each installation. The data directory is the same, with the same inode number, and the UID stays. An application must never store its own code path.
2. `41 42 58 00` is the magic, `10` the start of the document, `32` the start of an element, with a new interned string `ffff`, the length `0005` and the name `users`. Then come its attributes. `./abxread.py userlist.xml` prints the text.
3. `pm list packages -U | sed 's/.*uid://' | tr ',' '\n' | sort | uniq -d` prints the shared numbers; on our device 1000, 1001, 1073, 10021 and 10029. A group that starts with `android.uid.` belongs to the platform. A package can leave its group only for new installations, with `sharedUserMaxSdkVersion`.
4. Only the languages of the second installation stay: without `-p`, a session describes the complete application, and the other parts disappear. With `-p PACKAGE` the session inherits the parts already installed. A store that adds one language must use it, or it would have to send everything again.
5. In `/data/system/users/0/package-restrictions.xml`: the package is not installed for this user; the APK of the image does not change. `pm install-existing` sets the state again, with new data. A factory reset erases `/data`, so the application comes back.
6. The version 6 in `/data`, because its number is higher. It then runs with the libraries of the new system, a combination that nobody has built together. Test the update of the system on a device that has the last version of each application from the store, and make the version of the image at least as high as the one in the field.
7. A verifier: a small application of the image, no patch, and it sees every installation; it must be fast and must not fail. A policy of a device owner (`DISALLOW_INSTALL_APPS`, `DISALLOW_INSTALL_UNKNOWN_SOURCES`): made for this, but it forbids by origin, not by certificate, and the device must be provisioned with an owner. A change in the package manager: complete control, and a conflict to solve at each new version of Android. Begin with the first or the second one.

## Windows and Input {.unnumbered}

1. The path is `DefaultTaskDisplayArea`, `Task`, `ActivityRecord`, `WindowState`. In split screen, the two tasks become children of the tasks *main* and *side*, themselves children of a task `SplitRoot` that SystemUI has created: the task has a new parent and new bounds, its activity and its window keep theirs.
2. `key 148 CONTACTS`: `AppLaunchShortcutManager` associates the key codes `CONTACTS`, `CALENDAR`, `EXPLORER`, and some others with a category or a role, and starts the application that answers. If nothing changes, read `dumpsys input`: the line `KeyLayoutFile` tells which file was really used. An overlay of `res/xml/bookmarks.xml` in the framework adds the combinations of a product.
3. One contact gives `ABS_MT_TRACKING_ID`, `BTN_TOUCH`, the two positions, then `SYN_REPORT`; each step of the movement only repeats the positions that changed and `SYN_REPORT`; the end is a tracking identifier of -1 and `BTN_TOUCH` up. One iteration of the loop of `touch()` is one report.
4. With one touch, after 15 seconds on the virtual device: 5 seconds times the multiplier 3. The first event reaches the application only when the main thread is free, thus it waits without an acknowledgment. If nobody touches, there is no event, and no ANR; the application is frozen all the same. A *key* gives the second rule only if there is no focused window, which is not the case here.
5. `setFilterTouchesWhenObscured(true)` on the button, or a test of `FLAG_WINDOW_IS_OBSCURED` and `FLAG_WINDOW_IS_PARTIALLY_OBSCURED` in `onFilterTouchEventForSecurity()`; `setHideOverlayWindows(true)` on the window, with the permission `HIDE_OVERLAY_WINDOWS`. Since Android 12, a touch that crosses an untrusted overlay which is too opaque is not delivered at all.
6. The names are identical, so the configuration must use the physical port: `/vendor/etc/input-port-associations.xml` links the port of the USB path (see `location` in `dumpsys input`) to the port of the display. The user must not exchange the two cables.
7. SurfaceFlinger knows the position at the moment of the display. During an animation, a layer moves at each frame without a message to WMS; with the positions of WMS, the finger would touch a window at the place where it will be, or was. The list also arrives with the same VSYNC as the image.

## Power, Alarms, Jobs, and Time {.unnumbered}

1. On Cuttlefish some locks are always held, because the device never really suspends. The interesting information is the column of the total time: a lock with an active count of 1 and a total time near the uptime is the one that prevents the suspension. Its name begins with the PID or the name of the client.
2. The kernel lock appears in `/sys/power/wake_lock` and survives the death of the program: nobody watches its owner. Write the same name to `/sys/power/wake_unlock`. A lock taken by Binder is released when the client dies; this is why the kernel file must not be used by a daemon that can crash.
3. `BatteryController` sets the bit of the charge (`dumpsys battery set ac 1`, then a level), `ConnectivityController` the network, `DeviceIdleJobsController` Doze, `QuotaController` the quota. `dumpsys jobscheduler` prints the required and the satisfied constraints of each job in hexadecimal and in words.
4. 1: jobs of low priority. 2: all the jobs that are neither urgent nor started by the user. 3: all of them, except those of the application in front. A job requested by the user survives until level 2: its owner sees the notification and is waiting.
5. Obstacles: Doze (one maintenance window after several hours), standby buckets, quota of the jobs, limit of the exact alarms that pass through Doze (72 per hour, sufficient here), permission of the exact alarms. For an application: `setExactAndAllowWhileIdle()` programmed again at each alarm, and the exemption `<allow-in-power-save>` if the product permits it. For a system service: an alarm of `AlarmManagerService` with an own `WorkSource`, or a timer `CLOCK_BOOTTIME_ALARM` in a native daemon, and a wake lock during the sending. Group the transmission with others if the radio is a modem.
6. If the counter were read after the wait, an event that arrives between the release of the last lock and the reading would already be included in the value: the kernel would find no difference and would suspend, although nobody has processed this event. By reading first, any event after the reading makes the write fail.
7. The date of the build of the system, set by `AlarmManagerService`. The certificates that were issued after this date are refused, thus TLS too, and the date only becomes right with NITZ, NTP, or a manual value. Solutions: a real-time clock with a battery, `config_autoTimeSourcesPriority` with GNSS or an external source, a time server on the local network, or storage of the last known date and its restoration at the start.

## The Catalog of the Services {.unnumbered}

1. The differences come from the features (telephony, television, car), from the HALs of the vendor, and from the resources that `SystemServer` tests. An automotive device adds `car_service`; a television adds `tv_input` and removes telephony. Differences in the processes only (a service in another PID) usually come from a daemon that was moved to an APEX.
2. `activity`, `package`, `window`, and `display` have a client in almost each process. If one of them blocked its Binder threads, all 31 threads of `system_server` would quickly wait for the same lock; Watchdog tests that a Binder thread is free, and kills `system_server` after one minute.
3. A few hundred milliseconds: `SettingsState` groups the writes and delays them (200 ms, at most 2 s). A power cut during this time loses the last values, never the whole file, because `AtomicFile` writes a new one and renames it. A value that must survive needs its own storage, or a call to `fsync()`.
4. Zygote, `system_server`, the HALs, the native daemons, and the applications that declare `singleUser` exist once. The other applications have their own process for the second user, with a UID that begins with `u10_`, even if they were already running for user 0. `/data/user/10` has its own keys, and shows encrypted names before the first unlocking.
5. `OP_CAMERA`, with the UID and the package of the *application* that asked, received from Binder, and not those of the service: `noteOp()` before opening, `startOp()` and `finishOp()` if it lasts. `dumpsys appops` shows the access with its attribution, and the green indicator appears.
6. In `PolicyDefinition.java`, the camera is a restriction resolved by "most restrictive": it is enough that one administrator asks. The quality of the password is not a value that can be merged in the same way for all the elements; the engine takes the strictest complexity, while the old numerical API keeps one value for each administrator.
7. Useless: `print`, `wallpaper`, `appwidget`, `dreams`, `companiondevice`, `autofill`, `voiceinteraction`, `telecom` and the telephony without a modem, `backup`. Remove them with the features and the resources of [chapter 38](#ch-customizing). What breaks first is an application that does not test for `null`: Settings and SystemUI, which use all of them.

## Adding a System Service {.unnumbered}

1. `SystemServiceManager` prints `Starting org.example...`, and the timing trace `SystemServerTiming` gives the duration: a few milliseconds, against hundreds for the package manager or the activity manager. The storage read in `onStart()` would be the first thing to move to a later phase if it grew.
2. Without `system_server_service`, the policy still allows the registration only if a rule names the type: `avc: denied { add }`, `addService()` throws, and with a service started by a resource the boot stops. Without `app_api_service`, everything works for the shell and the system, but an application receives `null`, and the log contains `avc: denied { find }`.
3. Give a maximum in the parameter and cut it in the service; a Binder transaction is limited to 1 MB for the whole process, so return at most some hundreds of entries, or a `ParceledListSlice`, or a file descriptor. The history describes the user's habits: a signature permission, or the filtering of the entries by caller.
4. One file for each user in `Environment.getDataSystemDeDirectory(userId)`, a map from user to level, `onUserStarting()`, `onUserSwitching()`, `onUserStopped()`. The LED is unique: the level of the user in front applies, and `onUserSwitching()` changes it.
5. `OpalHal` receives `binderDied()`, `init` starts the HAL again, and the service asks for it again and writes the last level. The application sees one call that fails or waits a short time, and the listeners a level that does not change. If the service kept the old proxy, all calls would fail with `DeadObjectException` until the next boot.
6. `oneway` only has an effect between two processes. If the listener is in `system_server`, the call is a direct call in the same thread, with `mLock` held. If the listener takes its own lock, held by another thread that calls the service, each waits for the other. Copy the list under the lock, then call without it: `RemoteCallbackList` is made for this.
7. The class in `services.jar` or its own jar, the start by `SystemServer` or the resource, and the phases disappear; in their place come an `.rc` file, a domain and a file type for SELinux, and `AServiceManager_addService()`. The AIDL file, the label in `service_contexts`, the permission, and the manager remain. The daemon has no `Context`, no broadcast, no `UserManager`, and must ask `permission` and `package_native` by Binder for each verification.

## Customizing a Product {.unnumbered}

1. `cmd overlay list android` marks with `[x]` those that are enabled, and `dumpsys overlay` gives the path of each one. The overlays of the virtual device come from `/vendor/overlay`, those of the navigation modes and of the simulated camera holes from `/product/overlay`, like the one of the example, and the dynamic colors (`android:dynamic_0`) from a file in `/data/resource-cache`.
2. In the framework: `status_bar_height_default`, that `SystemBarUtils` reads for SystemUI and for `system_server`; thus the target is `android`. All the processes receive a configuration change, since the framework is a part of each of them.
3. The log contains `Privileged permission ... for package ... not in privileged permission allowlist`, then `system_server` stops with the list of the violations. The device is in a boot loop, but `adb` works: remount and write the line again, or replace `enforce` by `log` in the property `ro.control_privapp_permissions` of `/vendor/build.prop`. On a `user` build only another image repairs it, thus the build must do this check.
4. The archive contains uncompressed PNG files: half the size means about a quarter of the bytes. The size of `desc.txt` changes only the resolution, the image is stretched to the panel. The rate that is really displayed falls when the decoding of an image takes more than its time; the full-size images reach this limit first.
5. The notification shade gives the quick settings and the long press on a notification, which open screens of Settings; the lock task mode refuses their activities unless their package is in the list. Add `setStatusBarDisabled()`, or `DISALLOW_...` restrictions for what the tiles can do (Wi-Fi, airplane mode), and do not enable `LOCK_TASK_FEATURE_OVERVIEW`.
6. The home activity is started again at each crash, with a black screen between two; after some fast crashes, `AppErrors` marks the process as bad, and with no other home application the system shows nothing. Then `RescueParty` and `PackageWatchdog` try, step by step, to reset flags, and a restart, up to the proposal to erase the data. In the product: a second activity `HOME` with a lower priority, in another package, that erases the cache of the first one, reports the fault, and offers the maintenance access; and in the application, a check of the file at the start.
7. The memory saved is about a few hundred kilobytes to a few megabytes for each service in `system_server`; the time, some milliseconds each. The processes of applications (SystemUI, launcher, keyboard) weigh much more. The best argument for removing a service is the surface of attack, not the performance.

## Two Complete System Applications: Updater and Application Manager {.unnumbered}

1. No: `update_engine` receives the death of the Binder object of its client, removes the callback, and goes on. Its log shows the operations without interruption.
2. As soon as the metadata of the payload are read: a few kilobytes, before the first operation. The code is that of a metadata signature error, or `DOWNLOAD_PAYLOAD_VERIFICATION_ERROR` (12) if only the final signature is wrong.
3. Compute a hash of `serial number + version`, modulo 100, and compare it with `percentage`. The version in the hash changes the order of the devices at each campaign, so that the same customers are not always the first ones.
4. `ActivityTaskManager: Background activity launch blocked`, with the identifiers of the caller. The job is executed all the same: only the screen is missing.
5. Create a `Policy` and a `Map<String, App>` by hand; the classes `Plan` and `Policy` do not need Android for that, except for the JSON parser. The property: after the steps have been applied to the map, `build()` returns an empty list.
6. A hidden package is treated as uninstalled for the user, but its data and its APK stay; it does not appear in the settings. A disabled one is visible there, and the user can enable it again.
7. The manager disables or removes itself during the execution of its plan, and nothing can repair it any more. `Policy.parse()` must refuse a rule whose package is `context.getPackageName()`, and also protect a short list: the launcher, the settings, the package installer.

## Graphics: From View to Panel {.unnumbered}

1. In both cases, on the virtual device, `GPU, swap` and its consequence `wait for RenderThread` dominate: the processor computes the pixels. On a phone, there would remain the recording and the layout of the first frames, when the list creates its rows, and for the launcher the blur, which is GPU work even there.
2. With two buffers, at each VSYNC one is on the screen (`ACQUIRED`) and the other one waits for its turn: the producer finds nothing `FREE` and must wait for the release that the next frame brings. We measured 120 lost VSYNCs for 120 frames, against 0 with three. The fourth one changes nothing here, since the third was already sufficient; it costs its memory, and in a queue that the producer fills in advance, one more period of latency.
3. On Cuttlefish the composer copies the pixels with the processor and signals its fences when it has finished; the buffer is free long before you write in it. On a board, the controller reads the buffer line by line during the whole period: you would see the upper part of an image and the lower part of the next one, only sometimes, and only when the producer is fast.
4. A buffer of the size of the display, in the format of `default_composition_pixel_format`. There are two or three of them (`NUM_FRAMEBUFFER_SURFACE_BUFFERS`, 2 on our device), in the BufferQueue named `FramebufferSurface`, whose producer *and* consumer are SurfaceFlinger: `RenderEngine` fills it and the composer reads it.
5. On our device 47 layers had `nothing to draw`, 38 were `hidden by parent or layer flag`, 12 were not reachable from the root. Most of the layers are containers of WMS: they draw nothing, but they carry a position, an alpha, or an input region that their children inherit. The hidden ones belong to windows that are kept so that they can come back immediately.
6. The frames that `framestats.py` marks as late are `App Deadline Missed`, with the same identifier: `FrameTimelineVsyncId` is the *token* of the trace. The trace adds the frames that were late because of SurfaceFlinger or of the composer, that the application cannot know.
7. Three. The client target needs a plane too, so three planes remain for `DEVICE` layers, and the three others are composed in one image. They must be neighbors in the order, otherwise a layer between them would be drawn at the wrong level: the range may thus become larger.
8. Draw in a smaller buffer and let a plane enlarge it (`SurfaceHolder.setFixedSize()`, or a display mode with a lower resolution); reduce the rate (`Surface.setFrameRate(30, ...)`, `View.setRequestedFrameRate()`); avoid the second pass (one opaque full-screen layer instead of transparent ones, a `SurfaceView` instead of a `TextureView`, no blur: `ro.surface_flinger.supports_background_blur=0`), so that everything stays `DEVICE`.

## Audio {.unnumbered}

1. The dump lists the track under the thread of its output, with the usage, the session, and the UID and PID of the client. Three seconds after the last active track, the thread goes to standby: it closes the stream of the HAL, and the line `Standby` changes to `yes`.
2. The latency grows by 2.5 ms, one burst, for each burst of the buffer: 2.4, 4.9, 9.9, and 19.9 ms in our runs. Repeat each measure, and drop those marked `impossible`. Underruns appear first with 1 and 2 bursts. The callback of `-c` runs in a thread of high priority and should resist longer; on a virtual device the load of the host hides the difference, so draw your conclusion on a board.
3. The mix port `compressed_offload`, and a thread of the class `OffloadThread`. The policy chooses it only if the format, the sampling rate, and the usage match the profile, and if no effect needs the samples.
4. `pause`, a wait, then `start`. The state goes from `ACTIVE` to `PAUSED`, or through `DRAIN_PAUSED` if the stream was draining, and back to `ACTIVE`. The counter of frames stops during the pause and continues from the same value.
5. Without `wait()`, the loop reads the queue again and again until data come: the program uses a whole processor. `top -p PID` shows it, and `simpleperf stat` gives the number of cycles.
6. The usage `ALARM` alone keeps the alarm apart for the volume and the focus, but it is mixed with the video in the same output. A volume group of its own gives it a level that the video buttons do not touch: this is enough in most products. An output of its own in the HAL allows other processing, or a path that works when the rest is broken; it costs a stream, and work in the driver.
7. The volumes must survive a restart of `audioserver` and a reboot. `AudioService` keeps them in the settings, by user, and gives them again to the policy each time that `audioserver` starts.

## Media: Codecs, Containers, DRM {.unnumbered}

1. By default the encoder is in `media.swcodec` and the decoder in the vendor's Codec2 service, `android.hardware.media.c2-service-cuttlefish`. With `-d c2.android.hevc.decoder`, both are in `media.swcodec`: in `top`, the second process no longer works.
2. The codecs with `inproc` in their names (`c2.android.inproc.aac.decoder`, and the same for FLAC and MP3). They are written in a memory-safe language and run in the process of the client; the library comes from the APEX `com.android.media.swcodec`.
3. A codec may keep several frames before it gives the first result. With H.264 the program continues, slowly, because each frame waits for the whole delay. A codec that needs several inputs before its first output blocks for ever: the client waits for the output, and the codec for the input. This is why the two directions are independent in `MediaCodec`.
4. The dump gives the PID, the UID, and the resources of each client. The manager compares the priority of the processes, the one that asks must be more important than its victim, then it takes the client that holds the most.
5. The program does not fail, and the pictures are wrong. The scheme uses AES in counter mode, which hides the data but does not detect a change. A signature at another level is necessary for the integrity.
6. The MP4 extractor. Each extractor reads the first bytes (`sniff()`) and returns a confidence; the name of the file has no role.
7. No. The buffers are protected, and SurfaceFlinger replaces them by black in every capture. It would be a defect if the film appeared.

## Camera {.unnumbered}

1. The result comes after 5 to 11 ms instead of about 1 ms. The processor draws and converts the picture of the software sensor, so the time follows the number of pixels.
2. The pipeline holds 8 requests, and the reader 3 buffers: 11 results come, then the capture stops because no buffer is free.
3. The interval becomes 50 ms. The sensor cannot start a picture before the end of the exposure: see `android.sensor.frameDuration` in the result.
4. The application in the foreground has the better score, so `burst` cannot take the camera from it; in the other order, the application evicts `burst`. The event log of `dumpsys media.camera` prints both scores.
5. Change together the size of the pixel array and of the active array, the list of the stream configurations, the minimum frame duration and the stall duration of each, the largest JPEG, the physical size of the sensor, and the calibration if it is present. Then add the file to the list of the module, rebuild the APEX of the emulated camera, and install the image.
6. `android.control.aeTargetFpsRange`. With the range 15-30, the exposure algorithm may use long exposures in the evening. The range 30-30 fixes the rate and gives darker pictures.
7. Write the wanted value of `LENS_FACING` in the characteristics, in the source of the external camera provider: a patch of the vendor image to maintain, but all applications work. Or change the application so that it takes the first external camera: less code, possible only if you own the application.

## Connectivity {.unnumbered}

1. Nothing. The overlay declares `eth1` as a restricted network, and an ordinary request asks for `NOT_RESTRICTED`. During the five seconds, `dumpsys connectivity` lists the request without a network.
2. The UID of the browser grows, and 1051 too. 1051 is `AID_DNS`: the resolver marks its sockets with this UID for its own traffic. 1073 is the network stack, that tests the validation, and 1000 is the system.
3. The map `map_netd_data_saver_enabled_map` changes to true. The applications that the user allowed have the bit `HAPPY_BOX` in the map of the rules.
4. The rule `BACKGROUND` appears when the UID becomes visible: it is a list of allowed UIDs, and a UID that is absent has no network.
5. `eth0` keeps the capabilities of the Internet (12, 13, 14, 15) and DHCP. `eth1` has the same list without 12, and `ip=10.0.0.2/24` without a gateway. The request asks for the transport `ETHERNET`, and `removeCapability(NET_CAPABILITY_INTERNET)`. The application then binds its sockets to this network.
6. `android_setsocknetwork()`, with `android_getaddrinfofornetwork()` for the names. The mobile network must exist: `ConnectivityService` closes it when nothing asks for it, so a component must keep a request for this transport during the connection.
7. On the server side: open the addresses of the validation in the firewall, or answer them locally with the code 204. On the device: an overlay of the `NetworkStack` resources gives the addresses of the customer's own server.
8. The address causes `VIEW` and not `NDEF_DISCOVERED`, and Android 17 asks the user to confirm, unless your application is verified for `example.org`. In front of the reader, use `enableReaderMode()`: the tag goes to your activity without any dispatch,
   and the tags do not change. If the application is not always in front, write in the tags an Android Application Record with its package name.

## Telephony {.unnumbered}

1. The simulator and Android accept it, but the script writes in UCS-2: 100 characters are 200 octets, and the real limit of the field of user data is 140 octets, that is 70 characters in UCS-2 or 160 in the seven-bit alphabet. A real phone cuts the message into parts with a header in each, and the receiver joins them.
2. Nothing comes. The simulator sends the unsolicited lines to its first client only, and this is the radio HAL.
3. `AT+CSQ` changes first. Then the radio log has the indication of the signal strength and the line `notifySignalStrength` of the tracker, `dumpsys telephony.registry` has the new `mSignalStrength`, and the icon takes the level computed from the thresholds of the carrier configuration.
4. `TelephonyNetworkProvider`. The offer stays, because it describes what the provider could do; the evaluation refuses the request with the reason that data are disabled.
5. In the radio buffer, look for the answer of `SETUP_DATA_CALL`: its cause (an unknown APN, or a refusal of the authentication) and the decision of `DataRetryManager`. Select the first APN again.
6. Work: the HAL costs months, the daemon days or weeks. Integration: with the HAL, the signal icon, the roaming, the PIN screen, and the data accounting work; with the interface, your application must show them. Maintenance: the HAL must follow the interface versions of Android, the daemon depends on the modem only.
7. A request can last a minute, for example the search for operators: a method that waits would hold a Binder thread, and the phone process with it. And the modem speaks without being asked: an interface for its calls is necessary in all cases.

## Sensors, Location, USB, and Small Hardware {.unnumbered}

1. Both receive 100 events per second. The dump shows two or three clients, and the selected period, the shortest. The slow client counts its 1000 events twice as fast as it asked while the other one runs.
2. Accelerometer, gyroscope, and magnetometer. For a rotation vector at 50 Hz, the dump shows 20 ms for the accelerometer, 5 ms for the gyroscope, and 10 ms for the magnetometer: the filter needs a fast gyroscope.
3. The log says that the mode `DATA_INJECTION` is refused. The method accepts a new mode only if no sensor is active, and the window manager holds the accelerometer.
4. A second function `acm.usb1`, with its link in the configuration, before the connection. The host sees four interfaces, two for each port, and creates `/dev/ttyACM0` and `/dev/ttyACM1`.
5. In `/vendor/etc/ueventd.rc`, the line `/dev/ttyACM0 0660 opal opal`. `ueventd` creates the file. The platform already gives it the type `usb_serial_device`; the policy of the vendor allows this type to the domain of your daemon.
6. The private sensor is the best: the batching lets the processor sleep, and the application uses `SensorManager`. The HAL with a service costs more code and must manage its own wake-ups. USB keeps the host controller awake and the probe must be connected: it is excluded by the battery.
7. The time and the last position (are they injected?), then the download of the predicted orbits (network, address of the server), then the signal itself: antenna, cable, and sky, with the levels of the satellites in `dumpsys location`.

## Storage {.unnumbered}

1. Only the file of the shell has a row, with the owner `com.android.shell`. `InsertFile()` returns at once for the UID 0.
2. The creation falls to some tens of microseconds, because `MediaProvider` is not called. An application cannot enter `/data/media`: the directory belongs to `media_rw`, and SELinux forbids it. For the same reason, a file written there by `root` is unknown to the database until the next scan.
3. A public volume in FAT with 50% of the disk, and a private one with the rest, after the small partition of the metadata. End with `sm set-virtual-disk false`, then `sm forget` with the identifier of the private volume.
4. The installation succeeds: the command changes the state that is announced, not the free space. With a full disk, the installer calculates that the package does not fit above the margin, and refuses.
5. Add the columns 3, 5, 7 and 9 for each UID: these are the bytes written, in the foreground and in the background, without and with the charger. Divide by the duration, given by the times printed in the dump.
6. 2 KB per second are 173 MB per day and 63 GB per year: ten years do not fit. Keep a rotating window, or summaries, and send the rest. Write in the directory of the application or in `/data/misc/NAME`, append records of fixed size with a checksum to files that are closed each hour, and call `fsync()` every ten seconds or more: one `fsync()` for each record writes at least two blocks of 4 KB, that is 25 TB in ten years, near the life of such a chip.
7. `vold` mounts FAT and exFAT only, and an ext4 disk carries the user numbers of another system. Format the disk in exFAT; or, for a product that must read ext4, mount it from a daemon of the vendor in its own directory, read only, after a check of the file system, and copy the files.

## The Security Model {.unnumbered}

1. Compare the columns: what is refused to `app` and to `root` with the same message comes from SELinux (`dmesg` shows `avc: denied`); "Operation not permitted" without a trace is a missing capability; `SIGSYS` is seccomp; "Permission denied" on a file of another UID is the classic owner check. `socket(AF_VSOCK)` is refused to applications by SELinux, class `vsock_socket`.
2. `for p in /proc/[0-9]*; do grep -q "CapEff:.*1ffffffffff" $p/status && cat $p/comm; done`. On our device: `init`, `ueventd`, `update_engine`, `zygote_next`, some HALs, and the scripts of the virtual hardware. Begin with your own HAL: it is the only one that parses data from outside without being needed by the boot.
3. The appId is the same, the user is in front: `u0_a116` is 10116, `u10_a116` is 10 x 100,000 + 10,116 = 1,010,116. `ps -A -o USER,UID,NAME | grep a116` shows both processes.
4. For example `LAUNCH_DEVICE_MANAGER_SETUP`, given to the role `android.app.role.DEVICE_POLICY_MANAGEMENT`. The roles are defined in `PermissionController/res/xml/roles.xml` of the module Permission; `dumpsys role` says who holds them now.
5. Without `no_new_privs`, the kernel accepts a filter only from a process with `CAP_SYS_ADMIN`, which disappears with `setresuid()`. The flag `no_new_privs` would work later, but it also forbids the domain transitions of SELinux at `execve()`: every program started by an application would keep a wrong domain.
6. An app-op: the operation `CAMERA` is in the mode *ignored*, or the sensor privacy switch is on. `cmd appops get PACKAGE CAMERA` and `dumpsys sensor_privacy`. The permission is granted, so no exception.
7. The signature of the platform would give them everything: never. `sharedUserId` is deprecated and requires the same signature as your application. `knownSigner` is made for this case: your permission lists the digest of their certificate, and they keep their key.
8. It receives file descriptors by Binder: buffers of dma-buf and memfd that the client or the media service opened. A descriptor keeps the right that was checked at the opening; the process only needs the permission to use it (`fd use`).

## SELinux in Practice {.unnumbered}

1. `./who.sh who vendor_file system module_load` gives `dlkm_loader`, `ueventd`, and `vendor_modprobe`. The class is `system`, but the *target* is the file of the module: `vendor_file`, thus `/vendor/lib/modules` or `/vendor_dlkm`, both verified by dm-verity.
2. `readlink -f` gives `/sys/devices/platform/rtc_cmos/rtc/rtc0/time`, with the label `sysfs_rtc`. The type exists: `allow opald sysfs_rtc:dir search; allow opald sysfs_rtc:file r_file_perms;`. If the real path had the generic label `sysfs`, a new type and a line `genfscon sysfs /devices/...` would be necessary: never give the generic one.
3. The compilation: a `neverallow` of `app_neverallows.te` forbids to applications the data files of the system. If somebody removes this rule, CTS verifies the policy of the device against the original rules, and the product fails.
4. The vendor image is compiled for one version of the platform, and may meet a newer one. The versioned attribute `init_202604` contains whatever `init` became since. In the source the rule says `init`; the compiler adds the version, and the mapping file of the platform, `202604.cil`, gives the content.
5. The type of the parent directory: `shell_data_file`, `system_data_file`, or whatever `mkdir` gave with the domain `su`, not `opal_data_file`. Create the directory in the `.rc` file of the daemon (`mkdir /data/misc/opal/log 0770 opal opal`): `init` applies `file_contexts`. On test devices, `restorecon -R /data/misc/opal`.
6. The order of the questions in the chapter: is the access necessary? Is the object correctly labelled? Does a macro or an attribute exist? Most refusals of `sysfs` and of `vendor_file` stop at the second question.
7. With 28, the application is in `untrusted_app_27` (`minTargetSdkVersion=28 domain=untrusted_app_27`): the program starts, and an `audit` line may appear. With 37, in `untrusted_app`: `execute_no_trans` is refused, the message has `scontext=u:r:untrusted_app:s0:...`, and Java says "Permission denied".
8. `neverallow { domain -opald -init } opal_prop:property_service set;`, with `persist.opal.` labelled `opal_prop` in `property_contexts`. Add `allow shell opal_prop:property_service set;`: `checkpolicy` or `secilc` names both lines.

## Securing the Kernel: LSMs, Hardening, Namespaces, and Cgroups {.unnumbered}

1. `lockdown`, `yama`, `loadpin`, `smack`, `tomoyo`, `apparmor` and `ipe` are in `CONFIG_LSM` and not in the
   kernel, so they are ignored. In the laboratory, `--boot selinux,smack` starts only SELinux and
   `--boot smack,selinux` only Smack: both are exclusive, and the first one wins. The kernel of Ubuntu
   does not treat AppArmor as exclusive; mainline Linux does.
2. More mount namespaces, more groups under `apps`, more processes with a seccomp filter. The zygote
   gives each application process a namespace of its own, because the view of the storage and the
   hidden directories depend on the application. Closing the applications does not bring the numbers
   back: the processes stay, cached and then frozen.
3. With `privileges` first, the step `namespaces` is refused with `EPERM`: `unshare()` needs
   `CAP_SYS_ADMIN`, which is gone. With `seccomp` first, `landlock_create_ruleset()` is not in the list
   of the filter, and the step `landlock` is refused with `EPERM`.
4. SELinux (a `portcon` line gives a type to the port, then `name_connect`), TOMOYO (`network inet
   stream connect ADDRESS 9`), Landlock (a rule `LANDLOCK_RULE_NET_PORT`) and BPF (the program reads the
   port) can say "port 9". The network rules of AppArmor used here only name the family and the type of
   the socket, and Smack labels hosts, not ports.
5. The trace is written when the application is unfrozen: a frozen process receives its signals later.
   `SIGKILL` is the exception in cgroup version 2, and the process disappears at once.
6. `private/bpfloader.te` in `system/sepolicy`: `neverallow { domain -bpfloader } *:bpf prog_load`. The
   `neverallow` rules are compiled into `SELinuxNeverallowRulesTest`, which checks the policy of the
   device. The seccomp filter of the applications is a second barrier.
7. With a user namespace, any application becomes root inside and reaches code of the kernel written for
   administrators. The option changes the kernel, thus no GKI and no certification by Google. The
   alternatives: a virtual machine with AVF, or the program ported as a daemon with its own domain and
   limits.
8. The daemon does not answer any more, one core is fully used in the kernel, and nothing restarts it.
   `dumpsys cpuinfo` shows its CPU time as *kernel*; in `memory.events` of its group, `oom` increases and
   `oom_kill` stays at 0. Add `oom_score_adjust` with a value above -1000.

## Keys, Verified Boot, and Secure Hardware {.unnumbered}

1. An inventory is the answer, not a list of names. If the second question has no answer, or if the answer is "the password is in his laptop", stop here and organize a ceremony.
2. No: "Successfully verified" for both images, with index 1 for `boot` and 1764547200 for `vbmeta`. `avbtool` has no counter to compare with. The bootloader refuses it, if the counter of the location 1 is already higher; your release script must also compare the indexes with the previous release.
3. The structure that contains the descriptor of the modified partition. For an application of `/product`: the root of the tree of `product` changes, thus `vbmeta_system` or `vbmeta`, thus the digest. `boot` and `init_boot` do not change if their images are reproducible.
4. Refuse: signatures, unknown root, revoked, wrong challenge, software level, unlocked, not verified, wrong application or signer. Refuse after a delay: patch level older than your limit. Compare with your releases: the digest. Ignore: the date of creation, given by Android.
5. For each use, the token must prove *this* operation: the sensor puts the challenge in the signed token, so an old token has another one. With a timeout, KeyMint compares the time of the token with its own clock; the token may be used for several operations.
6. 200 MB make 200,000 calls of about one millisecond: more than three minutes, against about three seconds in the process. Generate a random AES key, encrypt the video in the process, encrypt only this key with the one of Keystore, store it beside the file, and forget it.
7. The protector of the synthetic password: a new `<id>.spblob` and `<id>.weaver`, and the password data (salt, type). In `/data/misc/vold/user_keys/ce`, nothing: the CE key is encrypted by the synthetic password, which does not change. That is why a new PIN takes no time, even with 200 GB of data.
8. Resistance to physical attacks: a fault injection in the main processor can skip the counter of Gatekeeper; the power analysis can read the keys. It keeps all the other lines, if the TEE has a counter in RPMB; without it, the restart of the device gives new tries.

## Virtual Machines: pKVM, AVF, Microdroid {.unnumbered}

1. TLS key: Keystore, since nobody must see it and KeyMint does the operation. Model: a protected machine, because it needs memory and computation, against an owner with root; no solution is perfect against a physical attack. Decoder of a film: the TEE, as the screen path must be protected by the hardware. PIN of an alarm: a slot of Weaver or a machine with a rollback-protected counter; a process of the system is enough if root is not in the model.
2. No Zygote, no classes of services: `microdroid_manager` is started by name and decides the rest. `ueventd` stops after the disks. `/data` is in memory. There is no `class_start main`, since there is no other service to start.
3. Copy the files of the instance, try twice, put the copy back, try twice again. The disk is authentic, only old. Keep the counter in the 32 bytes of the rollback-protected secret, and refuse a state on the disk whose number is lower.
4. An update with the same signer keeps the instance: the same secret, the same signatures. With another signer, DICE gives another value: the disk cannot be opened, and `microdroid_manager` refuses the instance.
5. `onStopped()` with a reason such as `STOP_REASON_CRASH` or `STOP_REASON_KILLED`. The state is the last one that was written with `fsync()`. Restart it with a delay that grows, and design the protocol so that a repeated command is harmless.
6. An application that takes control of its `virtmgr` finds only its own files and machines. A common daemon would have opened the disks of everybody.
7. The pages of the guest belong to `crosvm`, whose cgroup is under the UID of the client: on our device, `/proc/PID/cgroup` of `crosvm` gives `/apps/uid_10116/...`, the UID of AppSearch. A search touches new pages of the index; the resident size of `crosvm` grows up to the memory of the guest.

## Updates: Slots, Snapshots, and Rollback {.unnumbered}

1. On our virtual device: 29 correct items and 2 warnings. The packages are signed by the test key: a problem of the *product*, to correct with your own keys. The bootloader is unlocked: normal for this development *device*, never for a delivered one.
2. `system_dlkm_b-cow`: a first part in a hole of `super` before `system_a`, and the rest after it. `libsnapshot` fills the holes first, since a COW in `super` does not take the space of the user in `/data`.
3. After the merge: `CleanupPreviousUpdateAction` of `update_engine` calls `MarkSlotUnbootable()` for the other slot when it reads `MergeCompleted`. Slot `a` no longer has contents of its own. `fastboot set_active a` would announce as new a slot that does not exist any more; during the merge, a correct bootloader refuses this command.
4. All the tests of the first start disappear: a version whose `system_server` crashes in a loop would be "successful". The bootloader never comes back, and the checkpoint of `/data` is committed: the old version could not even read the data.
5. Version 2 converts the partition during its first start, then crashes. The bootloader returns to version 1, which finds a format that it does not know. Correct design: version 2 reads both formats and does not write; version 3, which can no longer come back before version 2, converts. Or keep the partition in two copies, with the slots.
6. In 2017 `system_b` is a physical partition of a fixed size: only an update of the partition table could make it bigger, with a high risk; thus never. Today, 200 MB of free space in `super` (or in the group `google_dynamic_partitions` of the device) plus the COW, possibly in `/data`.
7. A kernel that hangs or a watchdog that restarts gives no opportunity to write something. By counting before, each unfinished start costs one try, whatever the reason.

## The Workflow of an OTA {.unnumbered}

1. The full package has `REPLACE`, `REPLACE_XZ`/`REPLACE_BZ`, and `ZERO`: each contains its data. The incremental one has `SOURCE_COPY` for all the blocks that did not move, without data, some differences for the modified blocks, and `REPLACE` for new ones. The new `vbmeta` is always replaced.
2. Take the lines `ActionProcessor: starting` and `finished` of the log. The order must be the one of the chapter: download, verification of the hashes, post-installation; with a small package, the reading of the complete partitions for the verification is longer than the download.
3. Near the last position that `update_engine` saved: it writes `update-state-next-data-offset` in `/data/misc/update_engine/prefs` from time to time, and a restart begins at the next operation. The operations are not divisible; the snapshot has its own journal of labels, which must agree.
4. A JSON or CSV table `pre-build;url;size;headers`, one line per source version, and one line `*` for the full package. The shell reads `getprop ro.build.fingerprint`, does a `grep -F`, and takes `*` if nothing matches. The metadata in the package contain the same `pre-build`: verify the result.
5. The new Android contains both firmwares, or a firmware compatible with both versions. Write it after the slot is *successful*, never from the post-installation script; the driver asks the microcontroller for its version, and the daemon writes it again if it is not the expected one, including after a rollback. The firmware needs its own two banks.
6. `calib`: nothing in `AB_OTA_PARTITIONS`; one partition without a suffix; in the fstab without `slotselect`, read only. `dsp`: in `AB_OTA_PARTITIONS`, two partitions `dsp_a` and `dsp_b`, `slotselect`, and a descriptor in `vbmeta`.
7. The thief can sign packages that `update_engine` accepts, but their images do not pass Verified Boot, so a device installs them, fails to start, and comes back: a denial of service, not a takeover. He must also reach your server or the USB port. Close the distribution first; publish an update that contains a new certificate in `otacerts.zip`, signed by the old key; then stop using the old one, and remove it in the next version.

## APEX Modules and Mainline {.unnumbered}

1. The modules with a jar in `etc/classpaths/bootclasspath.pb`, such as `com.android.art` or `com.android.wifi`. This jar is already mapped in the Zygote and in each application: a new version is only possible with new processes, thus a restart.
2. The files are the same, with the same owners and labels. What is missing is the verification: a module of `/data` is mounted through its own `dm-verity`; the factory one, directly from `/system`, relies on the `dm-verity` of this partition. `apexd` also adds the options `nodev`, `noatime`, and `dirsync`.
3. The signature of the container (APK signature scheme v3), which covers the complete file, when the installation session is verified. To pass it: modify a block of the file system inside `apex_payload.img`, then sign the container again with its key. This is what `make-apex.sh` does for `corrupt.apex`. `apexd` reads every block through dm-verity before it accepts the session, and answers *Can't verify /dev/block/dm-18; corrupted?*
4. Before: `/dev/block/loop5`, one loop device on a file of `/system`. After: two device mapper targets, `com.android.tzdata_0.apex` (linear, directly on the blocks of `/data`) and `com.android.tzdata_0.apex.payload` (verity, on the first one), and the mount of the second. The preinstalled one is no longer mounted.
5. First a version that reads 11 and 12 and still writes 11. When all devices have it, a version that writes 12. A return from the second to the first is then possible; for the return before the first, nothing was changed.
6. The one of `/data`, as long as the version number of the preinstalled one is not *higher*. If nobody increased the number, the OTA brings a new HAL that never runs. Increase it for each release, and uninstall the test versions before you test an OTA.

## The Android Kernel {.unnumbered}

1. `readlink -f /vendor/lib/modules` gives `/vendor_dlkm/lib/modules`, and `/system/lib/modules` gives `/system_dlkm/lib/modules`. On our device `virtio_blk`, `zram` and `rust_binder` are GKI modules (`system_dlkm`), `system_heap` belongs to the vendor. Those of the first stage were loaded from the ramdisk (`modules.load`), by `init`; the others by the service that the `.rc` file of the vendor starts in `early-init`; a few by a request of another module (`modules.dep`).
2. `timer_setup()` is a macro: the module imports `timer_init_key`, `mod_timer`, `jiffies`, `_printk`, and at the end `timer_delete_sync` or `timer_shutdown_sync`. In a timer, `current` is the process that was interrupted, not a process that asked for something. The name is most often `swapper/N`: the processor was idle.
3. Three kinds of difference are normal: an option that was renamed or removed in Linux, an option of the other architecture, and an option that the emulator does not need. A real difference is a missing `y`, for example `CONFIG_BPF_SYSCALL` in an old private kernel: a daemon then fails at boot.
4. `module_layout` represents the types that every module uses (`struct module` and others). If it differs, the module and the kernel do not come from the same branch, configuration or KMI generation at all: rebuild everything. A single function that differs points to one changed type, or to a module compiled with old headers.
5. Use a reserved field: `ANDROID_KABI_USE(1, u32 value)` replaces `ANDROID_KABI_RESERVE(1)`; the size and the offsets do not change, and the tool that calculates the checksums ignores the replacement. If no reserve remains, keep the data outside of the structure: a hash table with the address of the object as key, or a bigger private structure that contains the old one, allocated only by the core.
6. Another function (`bus_find_device()`): hours, no risk. A new symbol in the list: weeks, until the next GKI build, no technical risk. Your own kernel: days, and then the maintenance of a kernel. A copy of the function: minutes, and a bug at the first change of the internal structures.
7. `cat /sys/kernel/sched_proxy_exec/enable`, and the line of the boot parameters in the kernel log. For a difference, create the inversion: a thread in the background group holds a mutex of the kernel (a `write()` in a file, for example) that a thread of the foreground needs. Measure the 99th percentile of the waiting time, not the mean, with the method of [chapter 63](#ch-performance).

## What Android Adds to Linux {.unnumbered}

1. In `fs/f2fs` the Android tree is close to Linux: small additions. In `drivers/md`, the new files are `dm-user.c`, `dm-default-key.c` and `dm-bow.c`, with `CONFIG_DM_USER`, `CONFIG_DM_DEFAULT_KEY`, `CONFIG_DM_BOW`. `dmsetup`, or `dmctl list devices` in Android, shows whether a target is used; `lsmod` whether the module is loaded.
2. The lock is written directly in the file of the kernel: `SystemSuspend` did not take it. The table lists it as a *kernel* wake source, from `/sys/class/wakeup`. `Native` is reserved for the locks taken by a call to `ISystemSuspend`.
3. `dmabuf_dump` and `/proc/PID/dmabuf_rss` attribute the buffers to the process which holds the descriptor. The PSS that `dumpsys meminfo` prints comes from `smaps`: it contains a buffer only if the process has mapped it.
4. Attach a function to `android_vh_alloc_pages_slowpath_start`, which `__alloc_pages_slowpath()` calls. It increments an `atomic_long_t`, and the function of `meminfo_proc_show` prints it. Never print or allocate in the first hook: you are in the allocator.
5. The synchronous call fails at once: the driver answers `BR_FROZEN_REPLY`, and the caller receives an error (`FROZEN_OBJECT` or a dead object). `dumpsys` prints an error for this process. An asynchronous call is stored, and delivered after the thaw. The system server thaws the application first when the call comes from a component that it manages.
6. Configuration: `schedutil` in place of `interactive`, EROFS and f2fs options, cgroup v2. New developments: the camera and video drivers that allocated in ION must use the DMA-BUF heaps, the vendor library that opened `/dev/ion` too; `sdcardfs` disappears with FUSE passthrough and needs nothing; the vendor drivers must become modules for 6.18, which is the main part of the work.
7. For example `process_mrelease()`: `lmkd` calls it from its thread that reaps. `lmkd` tries the call once at its start; on `ENOSYS` it works without the reaper, and only the speed is lost. An ioctl that is missing in Binder, on the contrary, stops `servicemanager`, and the device restarts.

## Linux Essentials for the Platform Developer {.unnumbered}

1. `/sys/bus/platform/drivers/opal`, `/sys/devices/platform/opal`, `/sys/class/misc/opal`. The uevents are `add` for the module, the driver, the device and the misc device; the last one contains `DEVNAME=opal`. `ueventd` creates `/dev/opal` when it receives it: the GKI has no `devtmpfs`.
2. Define the command with a new number and a structure of fixed size. The old client does not know the command: nothing changes. The new client on the old driver receives `ENOTTY` and must continue without the statistics. Never change an existing command.
3. The two processors must modify the queue in the same nanoseconds; the period of the timer makes it rare. A test with many readers and the shortest period helps, but the answer is a tool: KCSAN (`CONFIG_KCSAN`) reports the unsynchronized accesses, and `CONFIG_PROVE_LOCKING` the wrong locks.
4. Each sample goes to one of the processes: they share one queue. For a copy to each, `open()` allocates a queue per file, and the interrupt fills all of them: memory for each reader, and an interrupt that lasts longer with each one. IIO and `input` do it already: another reason to use a subsystem.
5. For an ADXL345 at the address 0x53, under the node of the I2C controller: `accelerometer@53 { compatible = "adi,adxl345"; reg = <0x53>; interrupt-parent = <&gpio1>; interrupts = <4 IRQ_TYPE_LEVEL_HIGH>; };`. Verify it with `make dtbs_check DT_SCHEMA_FILES=adi,adxl345.yaml`.
6. `pwm-beeper` in the subsystem `input` (`drivers/input/misc/pwm-beeper.c`): an event `EV_SND`. A node of the device tree with a `pwms` property is enough: zero lines of C in the kernel. In Android, nobody uses `EV_SND` by default: a small HAL or service writes the event.
7. The module needs another module that is not loaded (`modules.dep`), or a symbol that the image does not export because it is trimmed, or a symbol marked GPL while the license of the module is not. `kmi.py` with the `Module.symvers` of the device separates the first two; `dmesg` gives the name of the symbol in each case.

## Flash Storage and File Systems {.unnumbered}

1. The curve is the same for all: the size decreases quickly until 16 or 32 KB, then slowly; the random reads cost more with each step on a slow processor. 16 KB is often the best compromise for a processor with small cores. The answer is the measurement on your board.
2. "Compression makes slow storage faster". At 1500 MB/s the storage gives data faster than one core decompresses them, and the uncompressed image is read as fast as the others. The size of the partition remains the reason to compress.
3. On our device: without `fsync`, 0 KB are written when `dd` ends, and 4,084 KB after `sync`; with `conv=fsync`, 4,008 KB before the end. The amplification is near 1, since one `fsync()` closes 1,000 writes. With one `fsync()` for each of 100 writes of 4 KB, we measured 808 KB for 400: the data block and a node block each time, a factor of 2.
4. 40 transactions per minute are 21 million per year. If each one writes the page, the WAL and a node (12 KB at least), the total is 250 GB per year, and the data of 50 MB per day only 18 GB. The number of transactions decides, not the size: group them.
5. `/metadata` contains the key which encrypts the metadata of `/data`, the state of the snapshots, and the DSU: it must exist before `/data` can be opened. It is a few megabytes; f2fs needs many more for its segments. ext4 also works without a checkpoint of the updater.
6. A dedicated partition, read-only for everybody except the factory tool: a line in the partition table and in the `fstab`, a type in SELinux, and never in the list of what the recovery erases. Or a partition such as `persist`, which most vendors have already: a directory, a type, one rule for the HAL. `/data` and `/metadata` are erased.
7. `EXT_CSD[267]` (pre end of life) and `[268]`, `[269]` (life time estimation, types A and B). Linux makes `/sys/block/mmcblk0/device/pre_eol_info` and `life_time` of them. The health HAL reads them and returns `StorageInfo`.

## Bringing Android to a New Board {.unnumbered}

1. The audio case. Everything seems to wait, no process of Java crashes, and the log of the framework is silent. The tombstones, or `init.svc.audioserver` which changes all the time, are the second source.
2. For certification the HAL must exist in a version that the matrix of the *target level* of the device accepts. A higher version in a newer matrix is only a possibility, until you raise the level of the device.
3. The framework starts: we removed this HAL with 32 others, and the boot ended normally. The log says `Thermal AIDL service is not declared`. The VTS would refuse this vendor partition: thermal is on its list. For a HAL with a declared feature, such as the NPU, remove the file in `/vendor/etc/permissions` as well, or the system server does not start.
4. The HIDL services must become AIDL; the rules of SELinux must compile with the public policy of today; the image needs a header v4, `init_boot` and `vendor_boot`; the kernel, a supported branch with modules in `vendor_dlkm`.
5. Among the ten: which kernel branch will you deliver in three years? Which Vulkan version does the GPU binary give, and who recompiles it for a new `libc++` or 16 KB pages? Who corrects the CVE of the bootloader? Can we have the sources of the HALs? "The kernel stays in 5.15 for ever" ends the discussion for a long product: the end of support is July 2028.
6. The third form if there is no application in Java; the second if a partner delivers an APK. HALs: health, power, KeyMint and gatekeeper if the storage is encrypted with a password, the network. The state: a LED, `adb` over the network in the laboratory, and in production your own service which sends reports ([chapter 53](#ch-updates)).
7. After the build: `grep -E 'nonsecure' $OUT/installed-files*.txt && exit 1`, or an assertion in the makefile of the product, with `$(filter %nonsecure%,$(PRODUCT_PACKAGES))` and `$(error ...)` when `TARGET_BUILD_VARIANT` is `user`. The second one stops earlier, the first one also sees what a dependency brings.

## Debugging: Logs, Crashes, Debuggers {.unnumbered}

1. `SIGSEGV` with `SEGV_ACCERR`: the address is mapped, but the page of constants is not writable. `SEGV_MAPERR` would mean that nothing is mapped at this address.
2. `logcat -g` gives 256 KB for each buffer, about 1 MB of text after the compression by `logd`. `main` covered a few minutes on our device during the tests. Measure the first and the last time of the buffer, divide, and set `logcat -G`, or the property `persist.logd.size.main`, for one hour. Verify with the load of the customer.
3. One tombstone for each error that was found, and the process continues. The directory contains a limited number of files (32 by default, 100 on our device), and the older ones are replaced: a noisy program erases the evidence of the others. In production, GWP-ASan samples very few allocations, so each report is rare, and a customer does not lose the application.
4. The new average, calculated with your value of `sum`. The next measurement starts from it: a debugger changes the state of the program, and what you observe afterwards is no longer the original case.
5. In the four places: `LOG(FATAL)` or `__android_log_assert()` writes to the log, and calls `abort()` with an *abort message* that `debuggerd` copies in the tombstone. The tombstone is then added to DropBox under `SYSTEM_TOMBSTONE`. `exit-info` exists for applications only, not for a HAL.
6. What survives the ring buffers: DropBox, the tombstones and ANR files, `exit-info`, the boot reason, the statistics of the battery. `logcat` and the current state of the services are useless after a day.
7. Find the line `------ PSI memory`, read the value after `avg300=` in the line which starts with `full`, and compare. In both programs, add one case to the table of the sections, and one line to `data/bugreport.txt` for the test.

## Tracing and Profiling {.unnumbered}

1. It changes from run to run. Look at the lanes of the processors above the one of the main thread: on our device, the compiler of ART (`dex2oat`, `Jit thread pool`) and `surfaceflinger` were there.
2. The report attributes 150 ms to the wait, the time of `decode` and the 200 calls. Move `decode()` to an executor and publish the result on the main thread; replace the loop by one `getPackageInfo()` or one list. The gain is smaller than the sum: what was waiting in parallel remains.
3. `SELECT process.name, thread.name, SUM(dur) / 1e6 AS ms FROM sched JOIN thread USING (utid) LEFT JOIN process USING (upid) WHERE ts BETWEEN ... GROUP BY utid ORDER BY ms DESC LIMIT 10`. The limits come from `android_startups`.
4. The 1 MB file contains only the last seconds: the ring buffer replaced the older events. How many depends on the load of the device; compute it with `SELECT (MAX(ts) - MIN(ts)) / 1e9 FROM sched`. The 64 MB file covers the 30 seconds. The table `stats` of `trace_processor` counts the data that was overwritten.
5. `ATRACE_NAME("opal: read")` in the method. In the trace, the slice of the server is connected to the Binder transaction, and the table `android_binder_txns` gives the client process. In the code itself, `AIBinder_getCallingUid()`.
6. For a share p measured with n samples, the uncertainty (95%) is about 2 × sqrt(p(1-p)/n). With 40% and 100 samples: ±10 points. With 4,000 samples: ±1.5 points. The higher frequency costs time, and disturbs the program.
7. After 5 s both are similar. After 60 s, the first grows without a limit, the second stays at 100 blocks. One profile shows *what* is allocated; only two profiles, or the curve, show a leak.

## Performance and Benchmarks {.unnumbered}

1. For a correct method, in 5% of the cases at most, by definition of the 95% interval: once in twenty experiments. If you see it more often, the rounds are not independent.
2. Often not. In blocks, the first variant starts with cold caches, and the load of the computer changes between the blocks. We found differences between two identical variants in this way.
3. The largest defect is the wait of 150 ms in the main thread. The prediction is a median lower by 150 ms; we measured 170 ms, with an interval from 113 to 213. If you find nothing, count your rounds first.
4. The width decreases with the square root of the number. An effect of 50 ms needs an interval of about ±25 ms, half of what 54 rounds gave: four times more rounds, 216. The binomial rule gives for n = 215 the values number 93 and 123.
5. On f2fs, the writes become slower when the free sections are used, usually after 80 or 90%: the file system must clean in the foreground. On the virtual device, the disk of the computer hides a part of the effect.
6. Few of them do. Look at System UI, the camera, a game, a video application. If nothing changes, write the answer yourself: add a listener (`PowerManager.addThermalStatusListener()`).
7. Which version, at which date, and are the raw results available? How long did it run, and what was the temperature at the end? Is it the final `user` image? Is the application with another package name as fast? Which of the partial scores (GPU?) makes the difference, and does our product use it?

## Testing and Compatibility {.unnumbered}

1. `/sdcard/device-info-files` and `/sdcard/dynamic-config-files`; `package_verifier_enable` and `verifier_engprod` in the global settings; and the lock screen is disabled (`locksettings get-disabled`), which is not in the settings. `cts.sh` restores all of it.
2. The property `ro.boottime.init` and the event `sys.boot_completed` do not give the duration together. Read `boot_progress_enable_screen` in the event log, or the time of the property service, and compare with 60,000 ms. Skip the test (`GTEST_SKIP()`) if the log no longer contains the line.
3. `USELESS`: the test passes, so the exception is not necessary, expired or not. It is a problem because the day this test fails again, a waiver with a new date would hide it.
4. For `lmkd`: `cts.sh list 'Memory|AppExit'`, for example `CtsAppExitTestCases`. For the policy: the `CtsSelinux*` modules and `CtsSecurityHostTestCases`. For the Wi-Fi HAL: `CtsWifi*`, and the VTS modules `VtsHalWifi*`, which are more important here.
5. `cts.sh` ends with 0, the number of failures is 0, and the module is "NOT RUN": `report.sh` ends with 1. It is the reason for this program.
6. The answer is yours. Typical causes: the network of the laboratory, a disk that is full of logs, a job that starts while the preceding one still runs.
7. By halves. Run the first half of the modules, then the one that fails; then the half of this half: 11 runs for 1,246 modules. The results of Trade Federation contain the order of the modules, and a *system status checker* can find the state that was changed.

## Android Beyond the Phone {.unnumbered}

1. `android.software.leanback`. The feature `android.hardware.type.television` is older and deprecated.
2. For the television, files of `device/google/atv/products`. For the watch, the product file itself has a short list (`Contacts`, `Provision`, `Settings`, `StorageManager`, `SystemUI`), completed by the files of `shared/wear`.
3. Here: `UserInfo{0:Owner:4c13} running`. In headless system user mode, user 0 is the system and never has a screen; the first person is user 10, the following ones 11, 12...
4. No zygote, no ART framework, no SurfaceFlinger, no SystemUI, no launcher, no Settings. Nothing replaces `system_server` as a whole: native services, delivered as APEX packages, do the functions of the car, and `servicemanager` stays the directory.
5. From 1,674,816 to 2,477,316 kB on our device. The processes that remain are native: `servicemanager`, `gatekeeperd`, and the HALs that run with this user (composer, sensors, health, power, USB...).
6. The complete system with a display that is always present for the framework: a composer HAL with a virtual display and the connection of the HDMI cable treated as a second screen. The technician finds the ordinary Settings, and nothing in the framework is modified. If memory is less than 1 GB, or if no Android application is needed, choose the system without the framework, and give the technician a web page.

## Repositories, ROMs, Vendor Files, and Application Sources {.unnumbered}

1. `./repos.py only server.txt latest.xml | grep -c '^platform/hardware/'` prints 127. Most of them are HALs of older SoCs. For example, the branch `main` of `platform/hardware/akm` (a compass) has not changed since February 2019, and the one of `platform/hardware/qcom/sm8150/display` since July 2023.
2. 1059 repositories are common, 30 were added, and 28 were removed. `platform/external` changed the most: 18 added and 26 removed, of which 15 fonts. The additions show the direction of the work: tools for ARM64 computers, a module `Graphics`, and a module `Files`. A repository that disappears is not deleted from the server. It is only absent from the new manifest.
3. Often they are not. The manufacturer publishes the kernel of its last firmware, for example Android 15. The device tree of LineageOS is for Android 17 and may use a newer kernel branch. The vendor files are named by the first line of `proprietary-files.txt`. The differences between them are the reason for the fixups in `extract-files.py`.
4. For the Fairphone 5: `grep -vE '^#|^$' proprietary-files.txt | cut -d/ -f1,2 | sort | uniq -c` shows 511 files in `vendor/lib64`, 287 in `vendor/etc`, and 52 in `vendor/firmware`. The services in `vendor/bin/hw` name the HALs without source: Bluetooth, DRM, Gatekeeper, Keymaster, radio, display composer, and codecs.
5. `getprop ro.vendor.build.security_patch` gives the date of the last patches of the manufacturer, probably 2022 or 2023. The holes found since then in the modem, Wi-Fi, Bluetooth, and GPU remain open. The first three can be reached by radio, without any application and without any action of the user. The GPU driver can be attacked from any application, including a web page through the browser.
6. The same certificate means that F-Droid reproduced the build and distributes the signature of the developer. A different certificate means only that F-Droid signed its own build. It does not prove that the content is different, but no update is possible from one to the other.
7. The change in the APK is found by its SHA-256 in `index-v2.json`, and then by the signature of the APK. The change in the index is found by its SHA-256 in `entry.json`. To repair it, the attacker must change `entry.json`, which is inside the signed file `entry.jar`. Without the private key of the repository, this is impossible: nobody else can sign the new version.
8. These files belong to the SoC maker and to its suppliers, and nobody gave a license to the authors of the repository or to us. We cannot redistribute them in a product. They come from a phone: the calibration and the trusted applications are not for our board. We would receive no security updates, and a payment certification asks for the origin of each component. We need the BSP and the agreement of the SoC maker, or of a module maker that has one.

## Android or Embedded Linux? {.unnumbered}

1. In our runs, with 512 MB and one processor: 0.34 to 0.38 s, 48 MB used, 50 processes; with 3 GB and three processors, about 0.8 s, 91 to 96 MB, 67 processes. The processes are kernel threads, several for each processor. The memory is mostly an effect of the definition: `MemAvailable` excludes the reserve of free pages, whose size follows the memory : 34 MB here with 3 GB, 4 MB with 512 MB.
2. `ld-linux.so` and `libc.so.6` are no longer necessary. `getaddrinfo()` fails ("Temporary failure in name resolution"): there is no `/etc/resolv.conf`, and glibc does not know the resolver of `netd`. The linker had warned: in a static program this function still loads libraries at run time. Give the address, or ask a program compiled for Bionic.
3. On a generic kernel image, no: no PID namespace, no System V IPC, no device control group. On a board with its own kernel, the script `check-config.sh` of the project Moby reads the file and gives the list of what is missing.
4. The dosing belongs to a microcontroller: 10 ms is easy for an RTOS and never guaranteed by a loaded Linux. For the screen, one application in front does not justify Android by itself; the payment terminal is a separate certified device with its own protocol. Embedded Linux with a small image if the team knows Qt or the web; AOSP if the application already exists for Android, or if video and several languages of input are planned. In both cases, the machine must finish the cup when the screen restarts.
5. Typical questions: which versions of Android and Yocto have a BSP for this processor today? Which kernel, and until when? How many weeks after a bulletin are the corrections delivered? Which components exist only in binary form, for which versions? If the public documentation does not answer, the absence is an answer.
6. For most changes there is one: a resource overlay for a value or a layout, a property or a feature for a function to disable, an AIDL HAL for a new device, an application with `privapp` permissions for a service. What remains is a small number of patches: keep each in one commit with its reason, and try to propose it to AOSP.

## Java and Kotlin for C Programmers {.unnumbered}

1. A value of 40,000 or less, different at each run: 31,608 or 38,557 on a PC, 19,253 or 36,118 on the device, sometimes 40,000 by luck. `counter++` is a read, an addition, and a write. Two threads can read the same value, so an increment is lost; none is ever invented.
2. `-56 200`. The type `byte` is signed. In the second expression the byte becomes an `int` with the sign, then the mask keeps the 8 low bits.
3. On a JVM: `true`, then `false`, because `Integer.valueOf()` keeps a cache of the objects from -128 to 127. On the device: `true` and `true`, because D8 sees two identical calls `valueOf(128)` in the same method and keeps one. With values from `parseInt()`, both give `true` for 127 and `false` for 128. The lesson: compare objects with `equals()`.
4. "non-static variable this cannot be referenced from a static context". An inner class without `static` contains a hidden reference to an object of the outer class; `functions()` is static and has no such object.
5. For example `computeAndApplyLightConfigurationsLocked()` in `LightsService`: each caller is inside `synchronized (LightsService.this)`, or is itself a method whose name ends in `Locked`.
6. `return text != null ? text.length() : -1;`: one line too. If you forget the test, Java compiles, and `NullPointerException` comes at run time, for the users who have no text. Kotlin refuses to compile `text.length` when the type is `String?`.

```{=latex}
\addtocontents{toc}{\protect\setcounter{tocdepth}{2}}
```

