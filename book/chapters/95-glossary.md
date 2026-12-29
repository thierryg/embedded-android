# Glossary {- #glossary}

```{=latex}
\markboth{Glossary}{Glossary}
```

AAB (Android App Bundle)
:   Archive that a developer gives to a store, with one directory per module and resources in protocol buffers. The store makes APKs from it; a device cannot install it.

aapt2
:   Compiler and linker of the resources: it produces the binary XML files, `resources.arsc`, and the class `R`.

AAR (Android archive)
:   Library with classes, resources, a manifest, native code, and rules for R8. A build system merges it into an application.

AAudio
:   Interface of the NDK for audio streams with low latency. It can write directly in a buffer shared with the driver (MMAP).

ABL (Android Bootloader)
:   Last stage of the bootloader: it chooses the slot, verifies the images, and starts the kernel.

A/B slot
:   One of two copies of a bootable partition. The device runs from one while the other receives the update.

A/B update
:   Update written in the slot that does not run. A restart changes the slot; the old one remains available if the new one does not start.

ABX
:   Android Binary XML: the binary form of the state files of the system since Android 12. Different from the binary XML of an APK. `abx2xml` converts it to text.

Access vector cache (AVC)
:   Table of the kernel that keeps the recent answers of the SELinux policy.

ACK
:   Android Common Kernel: the kernel of an LTS version of Linux with the patches that Android needs, one branch for each Android version.

ACPI
:   Description of the hardware of a PC, given by its firmware. Embedded boards use the device tree instead.

Acquire fence
:   Fence that travels with a buffer to its consumer, signaled when the drawing is complete.

Activity
:   Component of an application that shows one screen; the system can stop it and create it again.

adb
:   Android Debug Bridge: client, server, and daemon (`adbd`) that give a shell, files, ports, and installation on a device.

adbd
:   Daemon of the device side of adb. It opens shells, files, and sockets for the workstation.

adb server
:   Process of the workstation, on port 5037, that owns the connections to all the devices and serves all the `adb` commands.

Add-on
:   Package of the Android SDK that adds a library of a manufacturer to a platform; `sdkmanager` still installs it, but a Maven repository replaces it.

adevtool
:   Tool of GrapheneOS that builds the vendor tree of a Pixel phone from its factory image.

Adoptable storage
:   Use of a removable disk as an encrypted extension of `/data`, bound to one device.

aflags
:   Command that lists and changes the feature flags of a device.

AID (Android ID)
:   Number of a user or group that the platform reserves, such as `AID_SYSTEM` = 1000; the names are in `android_filesystem_config.h`.

AIDL (Android Interface Definition Language)
:   Language that describes the interface of a Binder service. A compiler generates the client and the server parts in Java, C++, and Rust.

Alarm window
:   Interval in which the system may deliver an inexact alarm, in order to group several of them.

Alignment (APK)
:   Position of the data of a stored entry at a multiple of 4 bytes, or of a memory page for a native library, so that it can be mapped from the archive.

Allowlist of privileged permissions
:   XML files of `etc/permissions` that name, for each application in `priv-app`, the privileged permissions that it receives. A missing line prevents the device from starting.

Allowlist of signature permissions
:   Newer list, for applications outside of the image: signing with the platform key gives a signature permission of the platform only if the package is listed.

AMS
:   `ActivityManagerService`: the service that starts processes, computes their importance, delivers broadcasts and supervises services and providers.

Android.bp
:   File that declares the modules of a directory for Soong: a list of types and properties, without loops or commands.

`androidNative` targets
:   The targets of Kotlin/Native that produce an ELF library or program for Android, without ART.

ANGLE
:   Library that implements OpenGL ES on top of Vulkan.

Anonymous page
:   A page of memory that no file can replace: heap, stack. To free it, the kernel must write it to a swap, or end the process.

ANR
:   "Application Not Responding": the state declared by the system when an application does not answer to an input or a broadcast in time.

AOSP
:   Android Open Source Project: the published source of Android, without the applications of Google.

AOT
:   "Ahead of time": compilation before the execution, done by `dex2oat`.

APEX (Android Pony EXpress)
:   Archive that contains a small file system with libraries, programs, and applications; the format of the modules that are updated without a full OTA.

apexd
:   Daemon that verifies the APEX modules, mounts them under `/apex`, and activates or reverts their updates.

API level
:   Integer that identifies the version of the programming interface of Android; since 2025 it has a minor part, as in 37.2.

API surface
:   Set of the members that one category of callers may use: public, system, module-lib, system server, and test.

APK
:   Package of Android: a ZIP archive, with a signing block between the entries and the central directory.

APK signing block
:   List of pairs (identifier, value) that contains the signatures v2 and later. It is not covered by the digest of the file.

APN (access point name)
:   Name of the gateway of an operator, with the type of traffic that may use it.

AppArmor
:   Linux security module that attaches a profile to the path of a program. Used by Ubuntu and Snap.

App ID
:   The number, from 10000 to 19999, that a package receives at its first installation. The UID adds the number of the user multiplied by 100000.

App image
:   File `.art` next to the compiled code of an application: classes and strings already initialized, mapped at the start.

Application sandbox
:   One Linux user, one SELinux domain, and one data directory per application: the base of the security of Android.

App ops
:   The register of the sensitive operations of the applications: a mode for each one, and the history of the uses.

App zygote
:   A process made from the zygote for one application, which loads its data once, then forks its isolated services.

ART
:   Android Runtime: the virtual machine, the compiler, the garbage collector and the core libraries of the Java language. Delivered as an APEX module.

artd
:   Daemon of the ART module that runs `dex2oat` and manages the profiles and the compiled files, on request of the ART Service in `system_server`.

atest
:   Command of the source tree that builds, installs and runs tests by name, on a device or on the workstation.

Atom (statsd)
:   Structured event with a number and typed fields, sent to or requested by `statsd`.

ATrace
:   Functions that mark the start and the end of a section in a trace, in native code; `Trace.beginSection()` in Java.

Attestation (key)
:   Certificate signed by the secure hardware that describes a key, the application that owns it, and the state of the device.

AudioFlinger
:   Service of `audioserver` that mixes the tracks and writes the result to the audio HAL.

AVB (Android Verified Boot)
:   Format and library that let the bootloader verify all the partitions from one public key.

AVB footer
:   Last 64 bytes of a partition, which give the position of the `vbmeta` structure stored after the image.

Backend (AIDL)
:   Language and library for which the AIDL compiler generates code: `java`, `cpp`, `ndk`, or `rust`.

Background noise (measurement)
:   The part of the variation of a result that has nothing to do with what is compared.

Back stack
:   Ordered activities of a task; the Back gesture finishes the one on top.

Baseline profile
:   List of the methods and classes used at the start of an application, written by the developer and delivered in the APK. The device compiles them at the installation.

Batching
:   Delivery of sensor events in groups, kept in the memory of the sensor while the processor sleeps.

Bazel
:   Build system of Google. In Android it builds the kernel (Kleaf), not the platform.

BCB (Bootloader Control Block)
:   Message at the beginning of the partition `misc`, through which Android, the recovery, and the bootloader communicate across a restart.

Benchmark
:   Program that measures the speed of one operation, or of a set of operations, in a repeatable way.

Binary XML
:   Compiled form of the manifest and of the layouts: numbered attributes and typed values in chunks.

Binder
:   Mechanism of calls between processes of Android: a kernel driver, a library, and a protocol.

binderfs
:   File system that contains the Binder devices and allows the creation of private ones.

Binder node
:   Representation, in the driver, of an object that a process offers to others.

Bionic
:   C library, math library, and dynamic linker of Android.

BLASTBufferQueue
:   Consumer side of the buffer queue of a window, in the process of the application; it puts each buffer in a transaction for SurfaceFlinger.

Blob (security)
:   Memory that the LSM framework attaches to a kernel object, where each module keeps its label or state.

Blob (vendor)
:   Usual name of a binary vendor file whose source code is not public.

Blueprint
:   Library in Go, below Soong, that reads `Android.bp` files and writes rules for Ninja.

Boot chart
:   Recording of the use of the processors and the disk by each process during the boot.

Boot class path
:   The Java libraries that every process has: core libraries, framework, modules. The zygote loads them.

Bootconfig
:   List of parameters `key = value` appended to the ramdisk, which replaces the kernel command line for `androidboot.*`.

Boot Control HAL
:   Interface by which Android reads and changes the state of the slots in the memory of the bootloader.

Boot image
:   Container that the bootloader can read without a file system: a header, then a kernel or a ramdisk.

Boot phase
:   Step announced to all the services of `system_server`; it tells them which other services they may use.

Bootstrap library
:   Copy of Bionic in `/system`, used before the APEXes are mounted.

Bounding set
:   The capabilities that a process and its children may ever have. Empty for applications.

BPF LSM
:   Security module whose policy is made of BPF programs attached to the LSM hooks.

BPF map
:   Table in the kernel shared by BPF programs and processes; Android keeps its network counters and firewall rules in such tables.

Bridge (framework)
:   The code by which a program in another language calls the Android API: messages, generated classes, or reflection through JNI.

Broadcast queue
:   In the activity manager, the list of the broadcasts waiting for one process. Up to a limit of processes are served at the same time.

BroadcastReceiver
:   Component that receives messages sent to any interested application, such as `BOOT_COMPLETED`.

BSP
:   Board support package: kernel, boot loaders, HALs, and configuration that a supplier delivers for a processor or a board.

BTI
:   Branch target identification: arm64 instructions that mark the valid targets of an indirect jump.

BufferQueue
:   A small set of buffers that circulate between a producer and a consumer.

bugreport
:   Archive made by `dumpstate` with the logs, the state of all services, the traces, and the tombstones of a device.

Buildozer
:   The tool of the Kivy project that makes an APK from a Python program, with python-for-android.

bundletool
:   Program that builds an App Bundle, and makes from it the split APKs for all devices or for one.

Cached process
:   A process without visible component, kept in memory only to start faster the next time. The first one to be killed.

Callstack sampling
:   Method of profiling: the program is interrupted many times per second, and its stack is recorded each time.

Capability (of a network)
:   Property that a network has and that a request asks for, such as `INTERNET` or `NOT_METERED`.

Capability (root)
:   One of the 41 parts of the power of root, for example `CAP_NET_ADMIN`.

Capacitor
:   A framework that puts a web application in a WebView, with plugins for the device and an Android project that you own.

Captive portal
:   Web page that a Wi-Fi network shows before it gives access to the Internet; detected by the validation of the network.

Carrier configuration
:   Keys and values that adapt telephony to one operator.

CDD
:   Compatibility Definition Document: the written requirements that a device must meet to be compatible with Android.

CDI (Compound Device Identifier)
:   Secret that a stage of the boot receives; it depends on all the previous stages (DICE).

CDM (content decryption module)
:   Part of a DRM system that asks for the license and keeps the keys; on Android, a plug-in of the DRM HAL.

CE and DE storage
:   *Credential encrypted*: files available after the first unlock. *Device encrypted*: files available as soon as the device starts.

Certified GKI
:   Kernel image of a release branch of the Android common kernel, built and signed by Google, which a manufacturer may ship without a change.

Cgroup
:   Control group: a directory that gathers processes to count and limit what they consume.

Chained partition
:   Partition that has its own signed `vbmeta`; the main one only contains its public key and the location of its rollback index.

Chaquopy
:   A Gradle plugin that adds the CPython interpreter and Python packages to an Android application.

Character device
:   File in `/dev` that gives access to a driver as a stream of bytes, with `ioctl()` for the commands.

Charger mode
:   Minimal boot of a device that is off and receives power; only the battery animation runs.

Checkpoint (user data)
:   State of `/data` in which every change can be cancelled, during the first start after an update.

Choreographer
:   Class that runs the input, animation, and drawing callbacks of a thread at each VSYNC.

CHRE (Context Hub Runtime Environment)
:   System for small programs that run on a processor of low power and use the sensors while the main processor sleeps.

Chunk (resources)
:   Unit of the binary formats of resources: a type, the size of the header, the total size, then the content.

CIL (Common Intermediate Language)
:   Language with parentheses into which the SELinux policy is translated; the device compiles the parts of its partitions from it.

ckati (Kati)
:   Program that reads makefiles as GNU make does and writes a Ninja graph. It now only handles the product configuration and the last makefiles.

Clang target
:   Name such as `aarch64-linux-android29`, which gives the processor and the lowest API level for which the NDK compiles.

Class loader
:   Object that finds and defines classes. An application has one for its own files, and one for each shared library that it uses.

Class loader context
:   Text recorded in an `.odex` file that names the shared libraries, with their checksums, against which the code was compiled.

Client target
:   Buffer in which SurfaceFlinger composes, with the GPU, the layers that the display hardware does not take.

Codec2
:   Interface between the media framework and the codecs, which replaced OpenMAX.

Codegen (React Native)
:   The step of the build that generates the C++ and Java interfaces of a module from its typed declaration.

CodeLinaro
:   Host of the public Android and Linux sources of Qualcomm, since the end of codeaurora.org.

Coldboot
:   Replay by `ueventd` of the events of all the devices that the kernel discovered before `ueventd` started.

Cold start
:   Start of an application whose process does not exist yet. A *warm* start finds the process, a *hot* start also finds the activity.

Command-line tools
:   Package of the SDK with `sdkmanager`, `avdmanager`, `apkanalyzer`, and `lint`, written in Java and separate from Android Studio.

Compiler filter
:   Level of the work of `dex2oat`: `verify` (no machine code), `speed-profile` (the methods of the profile), `speed` (everything).

Compose Multiplatform
:   The extension of Jetpack Compose by JetBrains to iOS, desktops, and the web.

Composer HAL (HWC)
:   HAL that decides, for each frame, which layers the display controller composes, and that displays them.

Confidence interval
:   Limits between which the true value is, with a given probability, for example 95%.

Configuration (resources)
:   Set of qualifiers, such as the language, the size, or the orientation, that decides which value of a resource is used.

ConnectivityService
:   Service that knows all the networks, compares them with the requests, and programs the kernel.

Consumer rules
:   Keep rules for R8 that a library brings to the applications that use it, in the file `proguard.txt` of an AAR.

ContentProvider
:   Component that offers data to other applications through addresses of the form `content://`.

Context (SELinux)
:   Label of a process or a file: `u:r:domain:s0` or `u:object_r:type:s0`, sometimes with categories.

Context manager
:   Process that owns the Binder object number 0, normally `servicemanager`.

Control message
:   Request to start or stop a service, sent to `init` by setting a property `ctl.*`.

Copy on write
:   After `fork()`, parent and child share the pages, and the kernel copies a page only when one of them writes in it. The reason of the zygote.

CoreCLR
:   The runtime of .NET on servers and desktops; it replaced Mono for Android applications in .NET 11.

Core dump
:   Copy of the memory of a process at the moment of its crash. Android writes a tombstone instead.

Coroutine
:   In Kotlin, a computation that can be suspended and resumed later without blocking its thread; the compiler transforms it into a state machine.

COW (copy on write)
:   Partition or file that contains the differences between an old and a new image, in Virtual A/B.

CRA
:   Cyber Resilience Act, regulation (EU) 2024/2847: security obligations for products with digital elements during their life.

Cross compilation
:   Producing on one machine the code of another processor or system. Every compiler for Android does it.

crosvm
:   Virtual machine monitor written in Rust, used by Cuttlefish and by the virtual machines of Android.

CTS
:   Compatibility Test Suite: the tests of the public interface that a compatible device must pass.

CTS Verifier
:   Application with the compatibility tests that need a human being, or an instrument.

Custom ROM
:   Android distribution made by a third party for existing devices.

Cuttlefish
:   Virtual device of AOSP, which starts the same kind of images as a phone in a KVM virtual machine.

D8
:   The tool that converts `.class` files to DEX. It replaced `dx`.

Daemon
:   Process without an interface, started and watched by `init`.

Dalvik
:   The virtual machine of Android until version 4.4, replaced by ART in 5.0. Its name remains in properties and in the bytecode.

Dart
:   The language of Flutter. It runs in a virtual machine during development, and as machine code in a release.

Data call
:   Session between the modem and a gateway of the operator, which gives a network interface and an address.

Dataspace
:   Description of the colors of a buffer: primaries, transfer curve, range.

DDK (Driver Development Kit)
:   Rules of Kleaf to compile a kernel module outside of the kernel tree, against a frozen interface.

Death notification
:   Message that the driver sends to a process when the owner of a Binder object dies (`linkToDeath()`).

debuggerd, tombstoned
:   The handler that writes the state of a native program that crashes, and the daemon that stores the result.

Degoogled
:   Said of a distribution without the proprietary applications and services of Google.

Desugaring
:   Transformation, by D8, of recent constructs of the Java language into bytecode that older versions of Android accept.

Device (build system)
:   Directory with the board configuration of a hardware (`TARGET_DEVICE`); several products can share it.

Device owner
:   Application that administers the whole device, set before the first account; the base of managed products and of kiosks.

Device tree
:   Description of the hardware of a board, as a tree of nodes, that the bootloader gives to the kernel. `dtbo` is the partition with the overlays of the board.

Device type
:   Handheld, television, watch, car, or PC: a set of features, products, and requirements on the same source tree.

DEX
:   Dalvik Executable: the file format of the bytecode, with one set of tables for all the classes. From the version 041, one file can contain several logical DEX.

dex2oat
:   The compiler of ART: it verifies a DEX file and writes `.vdex`, `.odex` and `.art`.

Dexopt
:   Any preparation of a DEX file on the device. The word comes from the `dexopt` program of Dalvik.

DICE
:   *Device Identifier Composition Engine*: each stage of the boot measures the next one and derives a secret and a certificate for it.

Direct Boot
:   State of a device that has started but has not been unlocked yet; only the applications that declare it run.

Direct channel
:   Shared memory in which a sensor hub writes events, read by an application without a system call.

Discretionary access control (DAC)
:   Control in which the owner of an object decides who may use it: UID, GID, mode bits.

DMA-BUF
:   A buffer of memory allocated by the kernel, shared between devices and processes with a file descriptor. Pictures and camera images use it.

DMA-BUF heap
:   Device file from which a program allocates memory that several devices can share. Replaces ION.

DM file
:   "DEX metadata": a ZIP archive next to an APK with a profile for the installation, and sometimes a `.vdex`.

dm-verity
:   Target of the device mapper that verifies each block read with a tree of hashes, whose root is signed.

Domain (SELinux)
:   Type of a process. The policy says what a domain may do on each type of object.

Domain verification
:   Check, with a file on the web site, that an application may open the links of this site without a question.

Doze
:   State of a device that is unused: network and jobs are stopped, except in short maintenance windows.

dp (density-independent pixel)
:   Unit of length of the user interface: one pixel at 160 dots per inch. A device with the density 420 has 2.625 pixels in one dp.

DRM/KMS
:   Subsystem of the kernel for displays: *Direct Rendering Manager* and *Kernel Mode Setting*. Not to be confused with the protection of content, also called DRM.

DropBox
:   Service that keeps on the disk the texts of crashes, ANR and kernel panics, with their date.

DSU (Dynamic System Updates)
:   Mechanism that starts another system image, stored in `/data`, without replacing the installed one.

DTB, DTBO
:   Compiled device tree, and overlays that the bootloader adds to it for one board.

Dump
:   Complete content of a firmware, unpacked and often stored in a git repository.

Dynamic partition
:   Partition inside `super`, whose size can change with an update.

ELF BuildId
:   Checksum in a native binary that identifies its build. It connects a stack to the right symbols.

Embedder
:   In Flutter, the part that connects the engine to a system: surface, events, threads. The one of Android is written in Java and C++.

eMMC, UFS
:   Flash memories with a controller that hides the wear and the errors. UFS accepts several commands at once.

EROFS
:   Compressed read-only file system with fast random reads, used for the system partitions.

eUICC
:   Chip that holds several SIM profiles, loaded over the network (eSIM).

Exclusive module
:   Security module that cannot be active together with another exclusive one: SELinux, AppArmor, Smack.

Expedited job
:   Job of `JobScheduler` that starts at once and is short. It replaces the foreground service for work that cannot wait.

ext4
:   General file system of Linux, often used for `/metadata` and for small writable partitions.

Extended support
:   Updates of the framework for a device whose manufacturer no longer updates the firmware and the drivers.

Extension level
:   Version of the interfaces that the Mainline modules bring to a device without a new version of Android; tested with `SdkExtensions`.

Extent (liblp)
:   Contiguous series of sectors of `super` that belongs to a logical partition.

extract-files
:   Script of a LineageOS device tree that copies the vendor files from an image or from a device.

Extractor
:   Library that separates the tracks of a media file; it runs in a sandboxed process.

f2fs
:   File system for flash memory which writes in logs. Used for `/data`.

Fabric
:   The renderer of React Native: an immutable tree in C++, from which Android views are created and changed.

Fabricated overlay
:   Resource overlay created at run time from values, without an APK.

Factory image
:   Complete set of partition images published by a manufacturer for one build.

Fallback home
:   Empty home activity of the settings application, displayed while the real launcher cannot run yet.

fastboot
:   Protocol and tool that write the partitions of a device; the bootloader and `fastbootd` both answer to it.

fastbootd
:   Program of the recovery ramdisk that speaks the fastboot protocol from Linux and can write logical partitions.

FBE (file-based encryption)
:   Encryption of each file of `/data` with keys that depend on the user and on the lock screen.

FCM
:   Framework compatibility matrix: the list of the HAL versions that a system image accepts from a vendor image.

F-Droid
:   Repository of free software applications, compiled from their source code, and the format of such a repository.

fdsan
:   Protection of Bionic that gives an owner to each file descriptor and detects the wrong `close()`.

Feature module
:   Part of an application delivered as a split APK of its own, with code and resources, possibly after the installation.

FFI
:   *Foreign function interface*, the mechanism by which a language calls C functions directly. JNI is that of Java.

First stage
:   First execution of `init`, from the ramdisk: it loads the modules and mounts the partitions of the system.

First-stage mount
:   Mount of `system`, `vendor`, and the other verified partitions by `init`, before SELinux is loaded.

Flame graph
:   Drawing of a profile: the width of a box is the share of the samples in which the function was on the stack.

Flutter
:   A framework with its own rendering engine, in which one Dart program draws the same interface on several systems.

Foreground service
:   Service that the user can notice, with a notification; the system rarely kills its process.

FORTIFY
:   Verification, at compile time and at run time, of the sizes given to functions such as `memcpy()`.

Forwarding
:   In adb, a port or a local socket of one side connected to one of the other side: `forward` from the workstation, `reverse` from the device.

Frame timeline
:   The expected and the real dates of each frame, from the application to the panel, with the reason of the delay.

Freezer
:   Function that suspends all the threads of cached processes with cgroup v2.

Frozen interface
:   Version of an AIDL interface that can no longer change. Its description is kept with a hash.

fscrypt
:   Encryption of the contents and names of files by ext4 and f2fs, with one key per directory tree.

fstab
:   Table of the partitions to mount, with the options for verification, encryption, slots, and checkpoints.

FTL (flash translation layer)
:   Software in the controller of a flash chip that makes it look like a normal disk.

ftrace
:   Tracer of the Linux kernel. Its events are the main source of a system trace.

Fused provider
:   Location provider that chooses and combines the others for the lowest energy.

FUSE passthrough
:   Function of the kernel that sends the reads and writes of a FUSE file directly to the file below, without waking the daemon.

Fwmark
:   Number that the kernel attaches to a socket; the routing rules use it to choose the network.

Gadget
:   Name given by Linux to a system that plays the device side of a USB connection.

Gatekeeper
:   HAL that verifies the password of the lock screen in the TEE, limits the tries, and signs an authentication token.

GBL (Generic Bootloader)
:   Bootloader provided by Google as a UEFI application, common to several platforms.

Generational collection
:   Garbage collection that visits most of the time only the objects allocated recently, because most of them die young.

Gerrit
:   Review server for git: each change is discussed, tested, and approved before it is merged.

gitiles
:   Web interface of the git servers of Google. It also serves files and lists as text or JSON.

GKI (Generic Kernel Image)
:   Kernel compiled by Google, the same for all devices of an architecture. The drivers are modules of the vendor.

GMS
:   Google Mobile Services: the proprietary applications and services of Google, under a separate license.

GNSS
:   General name of the satellite positioning systems, of which GPS is one.

gomobile
:   The tool of the Go project that makes an AAR or an APK from Go packages.

GoogleTest (GTest)
:   Framework for tests in C++, used by most native tests of Android.

Gradle module metadata
:   File `.module` that describes the variants of a published library more precisely than a POM.

Gralloc
:   Historical name of the graphics memory allocator: today the allocator HAL and the mapper library.

Group owner
:   In Wi-Fi Direct, the device that plays the part of the access point and gives the addresses.

grsecurity
:   Commercial set of hardening patches for Linux, public until April 2017. It includes PaX.

GSI (generic system image)
:   System image of pure AOSP that must start on any device with a conforming vendor partition.

GTS
:   GMS Requirements Test Suite: the private tests for the devices that ship the Google applications.

GWP-ASan
:   Detection of memory errors on a small random sample of the allocations.

HAL (hardware abstraction layer)
:   Standard interface between the framework and the code of the hardware vendor.

Handle (Binder)
:   Number by which a process designates an object of another process, as with a file descriptor.

HardwareAuthToken
:   Proof, signed by the hardware, that a user authenticated at a given time. KeyMint requires it for some keys.

Hash tree
:   Tree of the hashes of the blocks of a partition. Its root is signed, and dm-verity checks each block when it is read.

Headless
:   Said of a system without a display, without the framework, or whose user 0 has no interface: the three meanings are different.

Hermes
:   The JavaScript engine of React Native. It executes bytecode compiled during the build.

Hidden API
:   Public Java member of the framework marked `@hide`: absent from the SDK, and partly refused to applications by ART.

HIDL
:   Language of the HALs from Android 8 to 12, replaced by AIDL.

Hot reload
:   Replacing the code of a running application without losing its state. It needs a virtual machine, hence a debug build.

HSUM
:   Headless system user mode: user 0 runs only the system, and each person has another user.

HWASan
:   Detection of memory errors by tagged pointers, in a special arm64 build.

HWC
:   See *Composer HAL*.

HWUI
:   Library that converts the calls of `Canvas` into commands for the GPU, in the `RenderThread` of each application.

Hybrid signature
:   Signature of an APK by two keys, one classical and one resistant to quantum computers (scheme v3.2, Android 17).

Idmap
:   Table that associates the resources of a package with the values of its overlays, created by `idmap2`.

idsig file
:   File `.idsig` with the signature v4: the tree of digests of an APK, which lets Android start it before it is complete.

IIO (Industrial I/O)
:   Subsystem of Linux for sensors and converters.

IMA, EVM
:   Integrity Measurement Architecture and Extended Verification Module: hashes and signatures of files.

Impeller
:   The renderer of Flutter, on Vulkan or OpenGL ES, whose shaders are compiled with the engine.

IMS (IP Multimedia Subsystem)
:   Calls and messages carried as data on the networks of the fourth and fifth generations.

Incremental installation
:   Installation of an application by adb that starts before the end of the transfer, with the file system IncFS and the signature v4.

init_boot
:   Partition that contains the generic ramdisk, with the first stage of `init`, since Android 13.

InputDispatcher
:   Thread of `system_server` that sends each event to the right window and watches the delay of the answer.

Insets
:   Parts of the screen that the system bars, the keyboard, or a cutout cover, given to each window.

Installation session
:   The unit of an installation: created, filled with files, then committed or abandoned as a whole.

installd
:   Daemon that creates, measures and deletes the data directories of applications for the package manager.

Intent
:   Message that asks for an action or names a component; it starts activities, services, and broadcasts.

IPE
:   Integrity Policy Enforcement: module that allows execution according to the origin of a file.

Isolate (Dart)
:   A thread of Dart with its own memory, which exchanges messages with the others.

Jank
:   A frame that is displayed later than expected, visible as an irregular movement.

JAR
:   ZIP archive of `.class` files. On a device it contains `classes.dex` instead.

JDWP
:   Protocol between a Java debugger and the virtual machine.

Jetpack
:   Libraries `androidx.*`, delivered with the applications rather than with the system.

Jetpack Compose
:   Toolkit in Kotlin that describes the interface with functions instead of XML files.

JIT
:   "Just in time": compilation, inside the process, of the methods that are executed often. The code is lost with the process, the profile stays.

JNI
:   Java Native Interface: the calls between Java code and native code.

JobScheduler
:   Service that runs the work of applications when its conditions are met: network, charge, delay.

JSI
:   *JavaScript Interface*, the C++ interface by which React Native lets JavaScript hold and call native objects.

KASAN
:   Detector of memory errors in the kernel: overflow, use after free. Its version with tags of the processor is fast enough for products.

KASLR
:   Randomization of the addresses of the kernel at each boot.

kCFI
:   Check of the type of a function before each indirect call in the kernel.

Kernel panic
:   Stop of the kernel after an error that it cannot repair. The device restarts, and pstore keeps the last messages.

Keymaster
:   Name of the HAL of the keys before KeyMint.

KeyMint
:   HAL that creates and uses keys inside the TEE or StrongBox. It replaced Keymaster in Android 12.

Keystore
:   System service `keystore2` and its API: applications use keys that they never see.

KFENCE
:   Detector of memory errors by sampling, cheap enough for production.

Kleaf
:   Layer over Bazel that builds the Android kernels.

KMI (Kernel Module Interface)
:   The functions, variables and types that the modules of a vendor may use, frozen for each branch.

Kotlin
:   Language of JetBrains compiled to the same bytecode as Java, preferred by Google for applications since 2019.

Kotlin Multiplatform (KMP)
:   The compilation of one Kotlin module for several systems, to share logic.

KSPP
:   Kernel Self-Protection Project: brings hardening into mainline Linux and publishes recommended options.

Landlock
:   Security module with which a program without privilege restricts itself.

Layer
:   Element that SurfaceFlinger composes: a position, an order, an alpha, and often a buffer. Created with `SurfaceControl`.

liblp
:   Library and on-disk format of the table of logical partitions at the beginning of `super`.

License click-through
:   Obligation to read and accept a license before a download, as for the packages of the SDK; a build server must not accept it in place of a person.

Lineage (signing)
:   Chain of certificates in which each key approves the next, with the capabilities that it keeps.

LineageOS
:   Largest community distribution of Android, successor of CyanogenMod.

Linker namespace
:   Group of libraries with its own search paths, which decides what a process can load.

LKRG
:   Linux Kernel Runtime Guard: module out of the kernel tree that checks its integrity at run time.

LLNDK
:   Short list of system libraries with a stable interface that the vendor image may use.

lmkd
:   The daemon that kills the least important processes when the tasks lose time waiting for memory.

LoadPin
:   Module that requires kernel modules and firmware to come from one read-only file system.

Lockdown
:   Module that prevents root from modifying (integrity) or reading (confidentiality) the kernel.

Lock task mode
:   Mode in which only the applications accepted by the owner of the device can be displayed; used for kiosks.

logd, logcat
:   Daemon that keeps the messages in memory, in several buffers, and the command that reads them.

Looper, Handler
:   Loop of a thread that takes messages from a queue, and the object that sends them. The main thread of an application is such a loop.

LPA (local profile assistant)
:   Application that downloads and manages the profiles of an eUICC.

LSM
:   Linux Security Modules: the hooks of the kernel on which SELinux, AppArmor, and others are built.

lunch
:   Shell function that chooses the product, the release configuration, and the variant of a build.

Macrobenchmark, Microbenchmark
:   Libraries of Jetpack that measure the start and the scrolling of an application, or one function.

Mainline
:   The project that updates parts of the system, as APEX or APK modules, independently from the system image.

Mandatory access control (MAC)
:   Control by a policy that applies to all, root included.

Manifest (repo)
:   XML file that lists the Git repositories of a tree, with their directories and revisions.

Map file
:   Text file `.map.txt` with the symbols of a native library, their versions, and the API level that introduced them; it generates the stub.

mapping.txt
:   File written by R8 with the original and the new names; needed to read the stack trace of an optimized application.

Mask ROM
:   Program engraved in the SoC. It loads the first bootloader, or waits for one on USB when it finds none.

MAUI
:   *Multi-platform App UI*, the framework of .NET whose controls create native widgets.

Maven repository
:   Tree of files `group/name/version` in which build systems find libraries and their dependencies.

mDNS
:   Discovery of services on the local network by multicast; adb uses it to find the devices with wireless debugging.

MediaProvider
:   Module that keeps the database of the shared files and serves the FUSE file system of the shared storage.

Memory cgroup (memcg)
:   Group of processes whose memory the kernel counts and can limit.

`memory.high`, `memory.max`
:   Limits of a memory cgroup. Beyond the first the processes are slowed down, beyond the second killed.

Memory limiter
:   Mechanism of Android 17 that limits the memory of each application, with values that depend on the RAM and on its visibility.

Metadata encryption
:   Encryption by `dm-default-key` of all the blocks that file-based encryption does not protect.

metalava
:   Tool of AOSP that reads Java and Kotlin sources and writes signature files, stubs, and the reports of incompatible changes.

Microdroid
:   Small Android, without Java, that runs the payload of an application in a virtual machine.

microG
:   Free implementation of a part of Google Play services.

minidebuginfo
:   Compressed names of functions inside a program without symbols: enough for a readable stack.

Minijail
:   Library and tool of ChromeOS and Android that applies seccomp, namespaces, and capabilities to a program.

minradio
:   Library of AOSP with base classes for a radio HAL without voice.

minSdkVersion
:   Lowest API level on which a program runs; for native code, it is the number at the end of the target of Clang.

Mirror
:   Copy of a server of repositories or applications, updated at regular intervals.

MMAP stream
:   Audio stream whose buffer is shared by the application and the driver, without mixer.

mmd
:   Memory management daemon, Android 17: prepares the zram device, compresses again its old pages, writes them to the storage.

Module (Soong)
:   Unit of the build, declared in an `Android.bp` file; it has a name, a type, and properties.

MTD, UBI, UBIFS
:   Layers of Linux for raw flash: access to the chip, management of the blocks, file system.

MTE (Memory Tagging Extension)
:   Function of Arm processors that compares a tag of the pointer with a tag of the memory at each access.

Multidex
:   An application with several DEX files, because an index of method has only 16 bits in most instructions.

Multi-HAL
:   Implementation of the sensors HAL that loads one library for each supplier of sensors.

Muppets (TheMuppets)
:   Group of repositories that centralize the vendor files of the devices of LineageOS.

Namespace
:   Private version of a global table of the kernel: mounts, networks, processes, users.

NativeActivity
:   A class of the framework that loads a native library and gives it the window and the events, so that an application needs no Java source.

NativeAOT
:   The compilation of a .NET program to machine code without a virtual machine; experimental on Android.

NDEF
:   NFC Data Exchange Format: the messages in an NFC tag, a list of records with a type.

NDK
:   Native Development Kit: Clang, headers, and stub libraries to compile C, C++, and assembly for Android outside of the platform.

NetworkAgent
:   Object by which a transport (Wi-Fi, mobile data, Ethernet) offers a network to `ConnectivityService`.

neverallow
:   Statement of the SELinux policy checked by the compiler and by CTS: no rule may ever give this right.

Ninja
:   Program that runs the commands of a build, in parallel, and only those whose inputs have changed. Siso replaces it in recent builds.

`no_new_privs`
:   Bit of a process that prevents `execve()` from giving privileges. Required by seccomp and Landlock.

Notification channel
:   Category of notifications, declared by an application, whose importance and sound belong to the user.

nterp
:   The interpreter of ART, written in assembly. It uses the same stack frames as compiled code.

OAT
:   The format of the compiled code of ART: an ELF file with a header `oat`. The files have the extension `.odex` or `.oat`.

ODM partition
:   Partition for the differences of one board from the vendor image of its processor.

Offload
:   Decoding or mixing done by the audio processor, so that the main processor can sleep.

OHA
:   Open Handset Alliance: the group of companies that announced Android in 2007.

Oneshot service
:   Service that `init` does not restart when it exits.

One-way call
:   Binder call without an answer: the client does not wait, and the calls to one object are executed in order.

`oom_score_adj`
:   Number between -1000 and 1000, written by the activity manager for each process. The highest dies first.

OP-TEE
:   Open source operating system for the secure world of ARM processors.

OTA (over the air)
:   Update of the system that a device receives through a network, and by extension its package.

Overlayfs
:   File system of Linux that shows a writable directory over a read-only one; `adb remount` uses it.

PAC
:   Pointer authentication: signature of the return addresses, on arm64.

PackageManagerService (PMS)
:   The service that knows the installed packages, installs them, and resolves the intents.

Package visibility
:   Rule since Android 11: an application sees only the packages that it names, with some exceptions.

Pairing
:   First connection of wireless debugging, in which a code or a QR code protects the exchange of the keys.

Parcel
:   Container of the data of a Binder transaction, with its values, objects, and file descriptors.

Parcelable
:   Structure that can be written in a parcel.

Partial clone
:   Git repository that downloads the content of old files only when it is needed.

Partition group
:   Set of dynamic partitions with a maximum total size, such as those of the platform or of the vendor.

Payload (OTA)
:   File `payload.bin`: the list of the operations that create the new partitions, their data, and two signatures.

payload.bin
:   File of an OTA package that contains the operations to apply to each partition, with their checksums and signatures.

PendingIntent
:   Intent that an application gives to another program, which can send it later with the identity of the first one.

Perfetto
:   System of Android to record traces, to query them in SQL, and to display them.

Permission
:   Right that an application requests in its manifest; the system or the user grants it.

Persistent application
:   Application of the system image that is started at boot, restarted when it dies, and never killed for memory.

pKVM
:   Protected KVM: small hypervisor for arm64 that takes from the kernel of Android the access to the memory of the virtual machines.

Plane
:   Reader of images in the display controller, which can place and blend a buffer without the GPU. Also called overlay.

Platform channel
:   In Flutter, a named channel of messages between Dart and Java or Kotlin.

Platform tools
:   Package of the SDK with adb and fastboot; the last version works with all versions of Android.

Platform view
:   A view of Android displayed inside a Flutter scene.

POM (Project Object Model)
:   XML file that describes a library in a Maven repository: coordinates, licenses, dependencies.

Prebuilt SDK
:   Stub archives of all released API levels, in `prebuilts/sdk`; a branch of applications or of modules compiles against them.

Prefab
:   Directory of an AAR that contains native libraries with their headers, for the native build of the application.

Presubmit, postsubmit
:   Tests that run before, or after, a change is accepted in the source tree.

Privileged application
:   Application of the system image in a directory `priv-app`, which may receive permissions refused to others.

Product
:   Makefile that says which modules and properties make a system for a device; it is the first part of the `lunch` name.

Product flash
:   Command `fastboot flashall`, which writes all the images of a build in the order given by `fastboot-info.txt`.

Profile (ART)
:   File `.prof` with the hot methods and the classes of an application, written by the runtime, read by `dex2oat`.

Profile (Bluetooth)
:   Definition of one use of Bluetooth: the protocols, and the role of each side. A2DP is music, HFP is calls.

Project quota
:   Counter of the space used by the files that carry the same project number, kept by the file system.

Property
:   Pair of strings shared by all processes through a memory area, and modified only by `init`.

Property trigger
:   Condition `on property:name=value` that executes an action when the property receives this value.

proprietary-files.txt
:   List, in a device tree, of the vendor files to extract, with their options and optional hashes.

Protected VM (pVM)
:   Virtual machine whose memory the host itself cannot read; pKVM enforces it.

Proxy execution
:   The scheduler runs the owner of a lock with the rights of the task that waits for it.

PSDS
:   Predicted orbits of the satellites, downloaded to shorten the search for the first position.

PSI
:   Pressure Stall Information: the share of time during which tasks wait for the processor, the memory or the storage. Measured by the kernel.

PSS, RSS, USS
:   Three measures of the memory of a process: pages present (RSS), pages present with the shared ones divided by the number of users (PSS), private pages only (USS).

pstore (persistent store)
:   Area of memory that survives a warm restart, where the kernel keeps its last messages.

Pyjnius
:   A Python library that uses Java classes through JNI and reflection.

QPR
:   Quarterly platform release: an update of an Android version between two annual ones; QPR2 comes with its source.

QuickJS
:   A small JavaScript interpreter in C, easy to embed.

Quiescent boot
:   Complete boot with the screen off, for example after an update at night.

R8
:   Compiler from `.class` to `.dex` that also removes unused code and renames classes.

Ramdisk
:   Compressed archive that the bootloader loads in memory with the kernel, and that serves as the first root file system.

Ravenwood
:   Environment of the platform which runs the code of the framework in the Java machine of the workstation.

Read barrier
:   Check at each load of a reference, needed by the older concurrent collector of ART. The collector based on `userfaultfd()` does not need it.

ReadyToRun
:   The format of .NET in which a part of the code is compiled in advance, and the rest at run time.

Reconciliation
:   Way of managing a system by comparing the desired state with the present one, and executing only the difference. It can be repeated without harm.

Recovery
:   Small independent system that erases or updates the device when the main one cannot.

Registered app store
:   Status given by Google to a store, which then installs and updates applications without a confirmation for each one.

Release configuration
:   Set of values of the build and feature flags for a release, such as `cp4a` or `trunk_staging`.

Release fence
:   Fence returned with a buffer to its producer, signaled when nobody reads the old image any more.

Relocking
:   Locking the bootloader again after the installation of another system, so that Verified Boot accepts only its key.

RELRO
:   Part of a library that contains addresses, written by the linker and then made read-only.

RenderEngine
:   Part of SurfaceFlinger that composes with the GPU, by means of Skia.

repo
:   Program that manages the thousand Git repositories of an Android tree from a manifest.

Reproducible build
:   Build that gives the same bytes when another person repeats it from the same source.

Rescue party
:   Component that applies stronger and stronger remedies when the system restarts in a loop.

resources.arsc
:   Table of an APK that gives, for each resource and each configuration, a value or a file.

restat
:   Property of a Ninja step: if its output did not change, the steps that depend on it are not run.

RIL (radio interface layer)
:   Historical name of the software between telephony and the modem; today `RIL.java` and the radio HAL.

RKP (Remote Key Provisioning)
:   Distribution, by a server, of short-lived attestation certificates, instead of keys installed in the factory.

Rollback index
:   Number in a signed image that must not be lower than the counter stored by the bootloader; prevents the return of old versions.

RPC Binder
:   Protocol that carries Binder calls on a socket, for example towards a virtual machine.

RPMB
:   Area of a flash chip whose writes are authenticated and counted. An old content cannot be put back.

RRO (runtime resource overlay)
:   Package without code that replaces the values of some resources of another package.

Safe mode
:   Start of Android without the applications installed by the user.

SafeSetID
:   Module that limits the changes of UID allowed to a process that has `CAP_SETUID`.

Same-process HAL
:   HAL that remains a library loaded in the process of its user, such as the graphics driver.

Sandboxed Google Play
:   Google Play services installed as normal applications, without privileges, as GrapheneOS does.

Sanitizer
:   Instrumentation by the compiler that finds errors at run time: ASan, HWASan, UBSan.

SBOM
:   Software bill of materials: the machine-readable list of the components of a product and of their versions.

Scoped storage
:   Rules by which an application sees only its own files, and those that the user or a permission gives it, in the shared storage.

Scratch partition
:   Logical partition that contains the changes made to the system partitions after `adb remount`.

Scudo
:   Default memory allocator of Android, designed to resist attacks on the heap.

SDK
:   Software Development Kit: stub classes of an API level (`android.jar`), build tools, platform tools, and emulator.

SDM file
:   "Secure DEX metadata": signed archive with machine code made outside of the device, installed next to the APK.

SDV
:   Software-defined vehicle: a car whose functions are software on a few central computers; also an automotive platform of AOSP without Java.

Seccomp
:   Filter that limits the system calls of a process; the zygote installs one in each application.

Second stage
:   Second execution of `init`, from `/system`, with SELinux enabled: properties, scripts, and services.

Secretkeeper
:   HAL of the TEE that keeps secrets of virtual machines and gives them only to versions that are equal or newer.

Secure decoder
:   Decoder whose decrypted pictures stay in protected memory, that only the display can read.

Semantics (Flutter)
:   The tree that describes the meaning of the widgets for accessibility services.

Sepolicy
:   Usual name of the SELinux policy of Android, and of the directory that contains it.

Service (component)
:   Part of an application without interface that works in the background or answers the calls of other processes.

servicemanager
:   Process that associates the names of the services with their Binder objects.

Shadow call stack
:   Second stack that contains only the return addresses.

Shared library (Java)
:   Library installed once on the device that several applications name in `<uses-library>`.

Shared UID
:   One UID for several packages signed with the same key. Deprecated since Android 10.

Signature file
:   Text file such as `current.txt` that lists an API; the build fails if it does not describe the source.

Signature spoofing
:   Change in the system that lets one application present the certificate of another. microG needs it.

simpleperf
:   Sampling profiler of Android for native and Java code.

Siso
:   Executor of the build graph, compatible with Ninja, that AOSP uses now; it can run steps on remote machines.

Skia
:   Library that draws in two dimensions, used by HWUI and RenderEngine.

Slot
:   One of the two sets of partitions, `_a` and `_b`, that the bootloader can start.

Smack
:   Simplified Mandatory Access Control Kernel: label-based module with one-line rules, used by Tizen.

smali
:   Readable form of DEX bytecode, and the assembler that turns it into DEX again.

snapuserd
:   Daemon that presents the updated partitions of Virtual A/B while their merge is not finished.

Soong
:   Build system of Android. It reads the `Android.bp` files and writes a Ninja graph.

Source stamp
:   Additional signature of an APK that identifies who built or distributed it.

Sparse image
:   File format that describes an image by chunks and leaves out the blocks that do not matter.

Split APK
:   One of several packages with the same name, version, and signature that Android installs as one application.

Stability (Binder)
:   Mark of an object that says between which partitions it may travel. A HAL needs the stability `@VintfStability`.

Stacking
:   Having several security modules active at the same time.

Stagefright
:   Historical name of the media framework in native code, still in the names of its libraries.

Staging directory
:   Directory of `out/` that contains the files of a partition before the image is made.

Standby bucket
:   Class of use of an application (from active to restricted) that limits its jobs, its alarms, and its network.

Static shared library
:   Library in a package of its own, with a version; a user names the exact version and the certificate.

Stripping protection
:   Signed attribute that announces the newer signatures of a file, so that their removal is noticed.

StrongBox
:   Implementation of KeyMint in a separate secure element.

Structured concurrency
:   Rule by which a coroutine lives in a scope that waits for its children, cancels them together, and receives their failures.

STS (Security Test Suite)
:   Tests which verify that known vulnerabilities are corrected.

Stub library
:   Library or `.jar` that contains only declarations: it is enough to compile and to link, and the device provides the code.

Subcontext
:   Child process of `init` that executes the commands of the vendor scripts with fewer rights.

super
:   Partition that contains the dynamic partitions; the metadata at its start describes them.

Superproject
:   Git repository that records the revision of each project of a manifest in one commit.

SurfaceFlinger
:   Native daemon that receives the buffers of all the windows and composes them for each display.

Suspension point
:   Call at which a coroutine may leave its thread, and where its cancellation is observed.

Synthetic password
:   Random secret of each user, from which the storage and Keystore keys derive. The PIN only protects it.

System on chip (SoC)
:   Chip with the processors, the GPU, and the controllers of a device; its maker delivers the BSP.

System property
:   See *Property*.

`system_server`
:   The first child of the zygote. It contains about two hundred services of the framework.

System service
:   Object registered in the service manager; usually a class of `system_server` that applications reach through a manager.

SystemUI
:   Application that draws the status bar, the notification shade, the lock screen, and the volume dialog.

systrace
:   Former command that recorded traces; Perfetto has replaced it.

Target files
:   Archive of a build with all its files, images, and metadata; the input of signing and of the creation of packages.

Task profile
:   Named list of actions on cgroups, in `task_profiles.json`.

TEE (Trusted Execution Environment)
:   Small system isolated by the processor, which keeps the keys; Trusty and OP-TEE are examples.

TEST\_MAPPING
:   File that says which tests to run when a file of its directory changes.

Thrashing
:   State in which the kernel drops file pages that are needed again at once. `lmkd` measures it as a share of the file pages.

Tombstone
:   File that describes the death of a native process: signal, registers, calls, and memory.

TOMOYO
:   Security module based on paths and on the history of executions, able to learn its policy.

toybox
:   Single program that provides most of the commands of the Android shell.

Trade Federation (Tradefed)
:   Program for the workstation which prepares the devices, runs test modules and writes the reports.

Transaction (Binder)
:   One Binder call, with its target, its code, its flags, and its data.

Transaction (SurfaceControl)
:   Set of changes to one or several layers, applied in the same frame.

Transport
:   In adb, one connection to a device, by USB, TCP, or the emulator; its number distinguishes devices with the same serial number.

Treble
:   The architecture, since Android 8, that separates the system image from the vendor image by stable interfaces.

Trusted Web Activity
:   An activity in which the browser of the device shows a site in full screen, after verification that the site and the application belong together.

Trusty
:   Operating system of Google for the TEE.

TurboModule
:   A native module of React Native, loaded at its first use and called through JSI.

udev rule
:   Line in `/etc/udev/rules.d` that gives the user the right to open the USB interface of a device; without it adb prints `no permissions`.

uevent
:   Message of the kernel when a device appears, changes or disappears.

ueventd
:   Process that creates the files of `/dev`, gives them their owner and mode, and serves the firmware requests of the drivers.

UID
:   Number of a Linux user. Android gives one to each application and each user profile: 10123, 1010123.

UniFFI
:   A generator of Kotlin, Swift, and Python interfaces for a library in Rust.

Update engine
:   Daemon that downloads, verifies, and applies an OTA package while Android runs.

USAP
:   Unspecialized application process: a process forked in advance by the zygote, that waits for its identity.

User namespace
:   Namespace in which an ordinary user is root. Absent from the GKI.

Variant (build)
:   `user`, `userdebug`, or `eng`: the level of debugging of a system.

Variant (module)
:   Version of a module for one architecture, partition, or kind of link.

vbmeta
:   Signed structure with the hashes, the hash trees, and the keys of the partitions.

VDEX
:   File with the result of the verification of a DEX file, and the DEX itself in some cases.

Vendor API level
:   Version of the interfaces between the system and the vendor partition, written as a year and a month, such as 202604.

vendor_boot
:   Partition with the ramdisks, the device tree, and the boot parameters of the vendor.

Vendor hook
:   Place in the Android kernel where a module of the vendor can attach a function.

Vendor tree
:   Directory `vendor/MANUFACTURER/DEVICE` with the binary files of a device and the makefiles that install them.

VHAL
:   Vehicle HAL: the interface that presents the car as a table of properties.

VINTF
:   Set of manifests and matrices that describe what the vendor offers and what the framework requires.

Virtual A/B
:   A/B update without a second copy: the new slot is a snapshot, merged after a successful start.

VNDK
:   Former set of system libraries for the vendor image, deprecated since Android 15.

vold
:   Daemon that manages the encryption keys, the volumes, and the maintenance of the file systems.

VSYNC
:   Beginning of a cycle of the panel; the rhythm of the drawing and of the composition.

VTS
:   Vendor Test Suite: the tests of the kernel and of the HALs.

Vulkan
:   Modern API for the GPU. With ANGLE, OpenGL ES runs on top of it.

Waiver
:   Accepted failure of a test, for one product, with a reason and an end.

Wake lock
:   Request that prevents the suspension of the device while it is held.

Wakeup source
:   Object of the kernel that keeps the system awake while an event is processed.

Watchdog (system server)
:   Thread of `system_server` that kills the process when one of its important threads does not answer for 60 seconds.

Waydroid
:   Project that runs an Android system in a container on a Linux desktop that uses Wayland.

Weaver
:   HAL of a secure element that gives a secret against a key, with a delay that grows after each wrong try.

Wi-Fi Direct
:   Connection of Wi-Fi devices without an access point, also called P2P: one of them becomes the group owner.

Window size class
:   Name of an interval of widths or heights in dp (compact, medium, expanded...), used to choose a layout.

Write amplification
:   Bytes written in the flash cells, divided by the bytes that the application wrote.

Yama
:   Small module that limits `ptrace()`.

Yoga
:   The layout engine of React Native, in C++, which implements Flexbox.

Zero shutter lag
:   Use of a picture already captured before the user pressed the button.

zipalign
:   Tool that aligns the entries of an APK. It must run before `apksigner`.

zram
:   Compressed block device in memory, used as swap.

Zygote
:   The process that loads the framework once, then forks every application.
