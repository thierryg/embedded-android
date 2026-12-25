# Embedded Android

A reference on the Android Open Source Project, for those who put Android into a device: a book
([embedded-android.pdf](embedded-android.pdf), Markdown sources in `book/`), its tested examples, and
printable reference cards. It covers the source tree and the build, the complete boot sequence, the middleware
(Bionic, Binder, AIDL, HALs, ART, `system_server` and its services, graphics, audio, camera, radio), security,
updates, porting, debugging, and tests.

It translates, corrects, updates, and extends a French course given in 2014.

| Component | Version |
|---|---|
| Android | 17 QPR2 (API level 37.2): manifest `android-latest-release`, projects `android17-qpr2-release` |
| Device used by the examples | Cuttlefish, `aosp_cf_x86_64_only_phone-userdebug`, build 17174557 |
| Kernel of this device | `android17-6.18` |

## Quick start

```sh
make deps                               # install the packages (Debian, Ubuntu, Mint, Fedora, Red Hat, Gentoo)
make                                    # build the PDFs
examples/cuttlefish/cvd.sh fetch        # download a virtual Android device (2.2 GB)
examples/cuttlefish/cvd.sh start        # start it
make check                              # compile and test the examples on it
make help                               # everything else
```

The examples need neither a board nor the 400 GB of a complete source tree. They run on a real Android system, a virtual device
that lives in a container and does not change your machine. See [examples/README.md](examples/README.md).

## Layout

| Path | Content |
|---|---|
| `embedded-android.pdf` | the book |
| `refcards/` | 16 reference cards on one page each (adb, fastboot, logcat, build, SELinux...), and all of them in `all-refcards.pdf` |
| `book/chapters/*.md` | the sources of the book |
| `book/figures/*.dot` | the diagrams (Graphviz); sequence diagrams, timelines, and graphs are in the text |
| `book/references.bib` | the bibliography (more than 400 references) |
| `book/chapters/95-glossary.md` | the glossary (540 terms) |
| `book/chapters/93-links-solutions.md` | the useful links, starting with the most important ones, and the solutions of the exercises |
| `examples/` | the examples, with one README per directory |
| `examples/cuttlefish/` | download and start of the virtual device |
| `examples/Dockerfile` | the image that contains the tools and runs the virtual device |
| `tests/` | all the tests: a runner (`tests/run.sh`), and the scripts of the experiments of the book |
| `scripts/build_pdf.py` | Markdown to PDF, in Python 3; it also updates the table of contents below |
| `scripts/build_refcards.py` | builds the reference cards |
| `scripts/check_docs.py` | checks that every source is documented |
| `scripts/check_links.sh` | checks the addresses of the bibliography and of the useful links |
| `scripts/*.sh` | the same programs in bash; every Python program of the examples also has a bash version |
| `scripts/install-deps.sh` | installs the packages (`--dry-run` to look first) |

## Table of contents

<!-- toc:begin -->

- [Preface](book/chapters/00-preface.md)
  - Where it comes from
  - Who should read what
  - Versions and sources
  - The examples
  - Conventions
  - License

### Foundations

- **1.** [What Android Is](book/chapters/01-introduction.md)
  - A definition
  - History in dates
  - Versions and API levels
  - What each version changed under the applications
  - What AOSP contains, and what it does not
  - Who makes what
  - Following the book on a device
- **2.** [The Architecture of Android](book/chapters/02-architecture.md)
  - The layers, with their processes
  - A tour of the running device
  - Partitions and their owners
  - Three separations
  - How the processes talk
  - The journey of a touch
  - The journey of a connection
  - When a part fails
- **3.** [Licenses, Releases, and Obligations](book/chapters/03-ecosystem.md)
  - What you may call your device
  - Licenses: what to give in return
  - How a version is made
  - Security patches and support lifetimes
  - Contributing
  - Duties in the European Union
  - Rules for applications
- **4.** [Applications Seen from the System](book/chapters/04-apps.md)
  - Four kinds of components
  - Intents
  - The life of an activity
  - Work without a screen
  - Resources and user interface
  - Identity, files, and permissions
  - The package
  - The commands of the platform engineer
- **5.** [Application Formats and Shareable Libraries](book/chapters/04b-app-formats.md)
  - From the sources to the installed files
  - The archive, byte by byte
  - Binary XML and the table of resources
  - Signatures
  - The other formats
  - Writing a library for others
  - One copy on the device
  - Sharing without sharing classes
  - Which kind of sharing for which need
  - Going further
- **6.** [Programming Languages for Android Applications](book/chapters/04c-languages.md)
  - Four ways to run
  - One program, thirteen versions
  - Languages that become DEX
  - Languages that become machine code
  - Languages that bring their runtime
  - Frameworks, one line each
  - What AOSP uses and accepts
  - Choosing
- **7.** [Cross-Platform Frameworks: Flutter and the Others](book/chapters/04d-cross-platform.md)
  - Where the common code stops
  - Flutter: an engine that draws
  - Native widgets: React Native, MAUI, NativeScript
  - The web view: Capacitor, Cordova, TWA, Tauri
  - Sharing the logic only
  - Other renderers
  - Comparison
  - The point of view of the integrator
  - Choosing
- **8.** [Kotlin in Android](book/chapters/04e-kotlin.md)
  - Role and history
  - From the source to DEX
  - What the compiler generates
  - Coroutines
  - With Java, Binder, and JNI
  - Compose, a compiler plugin
  - Kotlin in the platform build
  - Java and Kotlin, measured

### The Source Tree and the Build

- **9.** [Getting the Source](book/chapters/05-source.md)
  - A tree of a thousand repositories
  - Branches, tags, and the rhythm of the releases
  - The manifest
  - Downloading
  - The layout of the tree
  - Working with a tree
  - Your own changes on top of AOSP
  - Going further
- **10.** [The Build System](book/chapters/06-build.md)
  - The stages of a build
  - Choosing a target
  - Releases and flags
  - Soong, from modules to steps
  - Goals and outputs
  - Full and incremental builds
  - Speed
  - Understanding a build
- **11.** [Describing Modules: Android.bp](book/chapters/07-androidbp.md)
  - The language
  - Native code
  - Java, Kotlin, and applications
  - Interfaces, files, and packages
  - Depending on the product
  - Converting Android.mk
  - Errors, and tools for the files
- **12.** [Products and Devices](book/chapters/08-products.md)
  - From a name to a configuration
  - The product makefile
  - Properties of the product
  - The board
  - The files of the board
  - Resource overlays
  - A new product, step by step
- **13.** [Images and Partitions](book/chapters/09-images.md)
  - From out/ to the partitions
  - Boot images
  - Super and logical partitions
  - Sparse images
  - The file systems
  - Verified boot data
  - Packages of a release
- **14.** [Running and Talking to Android](book/chapters/10-running.md)
  - Cuttlefish, the reference device
  - adb: three programs and one protocol
  - fastboot: two programs, one simpler protocol
  - Workflows to flash a complete system
  - Modify a running system: overlayfs
- **15.** [Using adb, fastboot, and the Android Tools of Linux](book/chapters/10b-adb-fastboot.md)
  - Installing the tools
  - Selecting and connecting a device
  - Files and applications
  - The shell, and scripts that report failures
  - Ports, logs, reports, and the screen
  - Root, remount, and the modes of the device
  - fastboot
  - Recipes
  - When it does not work
  - The other tools of the workstation
- **16.** [SDK, NDK, and Public Components](book/chapters/10c-sdk-ndk.md)
  - What an SDK is made of
  - How the API is extracted and checked
  - Building your SDK
  - Extending `android.jar` without the tree
  - The NDK
  - What can be downloaded

### The Boot Sequence

- **17.** [The Complete Boot Sequence](book/chapters/11-boot-overview.md)
  - The whole sequence
  - Measure your own device
  - Before Linux: boot ROM and bootloaders
  - What the Android bootloader must do
  - Verified Boot before the kernel
  - `misc`, the mailbox
  - Why did it restart?
  - The kernel, until `/init`
  - What can fail, and how it looks
- **18.** [init, the First Process](book/chapters/12-init.md)
  - One program, four roles
  - The first stage
  - The SELinux stage
  - The second stage, in order
  - When pid 1 fails
  - Stopping the device
  - See it on your device
- **19.** [Services, Properties, and Devices](book/chapters/13-init-language.md)
  - The language
  - Actions and triggers
  - Services
  - The properties
  - `/dev`: ueventd
  - Finding errors
- **20.** [From the Zygote to the Home Screen](book/chapters/14-userspace-boot.md)
  - The path to the home screen
  - The screen before the framework
  - The Zygote prepares itself
  - system_server builds the framework
  - Ready: the activity manager opens the door
  - The end of the animation
  - Unlocking the user
  - When the framework does not start
- **21.** [Boot Time, Boot Modes, and Boot Repair](book/chapters/15-boot-time.md)
  - Define what you measure
  - Tools
  - Making the boot shorter
  - The other ways to start
  - Repairing a boot

### The Native Layer and the Runtime

- **22.** [Bionic: the C Library and the Linker](book/chapters/16-bionic.md)
  - One library for the whole system
  - Bionic, glibc, and musl
  - Before main()
  - System properties
  - The linker and its namespaces
  - A memory allocator that suspects
  - Pages of 16 KB
- **23.** [Native Daemons and Tools](book/chapters/17-daemons.md)
  - What a daemon is
  - The map
  - logd: where the messages go
  - tombstoned: when a process dies
  - statsd: numbers instead of texts
  - The shell and its commands
- **24.** [Binder in the Kernel](book/chapters/18-binder.md)
  - Why not a socket
  - Objects, nodes, and handles
  - The conversation with the driver
  - One copy
  - Threads
  - Death, freezing, and errors
  - Security
  - The three devices and binderfs
  - servicemanager
  - Observation
  - What a call costs
- **25.** [AIDL: Interfaces and Services](book/chapters/19-aidl.md)
  - From an interface to a call
  - The language
  - What travels
  - A native service
  - Callbacks, death, and threads
  - Interfaces that change
  - Services that start on demand
  - Binder without the driver
  - The mistakes of every project
- **26.** [Hardware Abstraction Layers](book/chapters/20-hal.md)
  - From a library to a service
  - The HALs of a device
  - The contract: VINTF
  - How a HAL starts
  - A HAL for a new device
  - When the interface changes
- **27.** [The Android Runtime](book/chapters/21-art.md)
  - From source code to a running method
  - The DEX format in short
  - Who executes a method
  - Ahead-of-time compilation
  - The garbage collector
  - JNI: the border between Java and C
  - Hidden interfaces
  - Java without an application: app_process
  - Going further
- **28.** [The Java Stack over Time: File Formats and Performance](book/chapters/21b-dex-formats.md)
  - Eighteen years of runtimes
  - The DEX file
  - Instructions
  - What dexopt and dex2oat write
  - Profiles and delivery
  - The life of a class
  - Performance
- **29.** [The Zygote](book/chapters/22-zygote.md)
  - What the zygote prepares
  - The socket protocol
  - Between the fork and the application
  - Copy on write, measured
  - Prepared processes: the USAP pool
  - A family of zygotes
  - Going further

### The Framework

- **30.** [The System Server](book/chapters/23-system-server.md)
  - A process with many tenants
  - Start: four groups and eight phases
  - Anatomy of a service
  - Threads, locks and priorities
  - Asking for the state: dumpsys
  - When system_server blocks
  - When system_server dies
- **31.** [Activities, Processes, and the Activity Manager](book/chapters/24-activity-manager.md)
  - Two services for four components
  - From the tap to the first image
  - The importance of a process
  - Services, broadcasts and providers
  - When an application does not respond
  - Cached processes and the freezer
  - The am command
- **32.** [Memory: From an Allocation to a Kill](book/chapters/25-memory.md)
  - The path of a page
  - Who uses the memory?
  - Compressed swap: zram and mmd
  - Who kills: lmkd
  - Cached processes: compaction and freezer
  - Limits for one application
  - Choosing the size, and small devices
- **33.** [The Package Manager](book/chapters/26-packages.md)
  - What the service does at each boot
  - An installation, step by step
  - The state on the disk
  - Identity
  - Updates
  - Who may install
  - The pm command
- **34.** [Windows and Input](book/chapters/27-windows-input.md)
  - WindowManagerService
  - The life of a window
  - Several displays
  - InputFlinger: from the driver to a window
  - SystemUI
  - The launcher
  - The keyboard
- **35.** [Power, Alarms, Jobs, and Time](book/chapters/28-power-jobs.md)
  - Sleep by default
  - PowerManagerService
  - Alarms
  - Jobs
  - Doze and standby buckets
  - Measuring energy
  - Temperature
  - The date
- **36.** [The Catalog of the Services](book/chapters/29-services-catalog.md)
  - Reading the list
  - All the names
  - Notifications
  - Settings
  - Users
  - Device policy
  - App ops and roles
  - Content, accounts, clipboard, backup
  - Assistance and companions
- **37.** [Adding a System Service](book/chapters/30-new-service.md)
  - Is it the right place?
  - The pieces
  - The interface and its manager
  - The service
  - Down to the hardware
  - Starting it in system_server
  - The permission
  - SELinux
  - The API
  - Building it, and running it without a build
  - Tests
- **38.** [Customizing a Product](book/chapters/31-customizing.md)
  - Where a change belongs
  - Resource overlays
  - Configuration files
  - Applications
  - Boot animation
  - A kiosk
  - Look: bars, colors, fonts
  - Removing parts, down to headless
  - Language, time, first values
  - Giving an API to others
- **39.** [Two Complete System Applications: Updater and Application Manager](book/chapters/31b-system-apps.md)
  - What makes an application a system application
  - The updater
  - The application manager
  - Putting them into the image

### Hardware Subsystems

- **40.** [Graphics: From View to Panel](book/chapters/32-graphics.md)
  - The path of a frame
  - Drawing: HWUI
  - Buffers: gralloc and BufferQueue
  - The same thing, by hand
  - SurfaceFlinger
  - Who composes: the composer HAL
  - The clock: VSYNC, deadlines, refresh rate
  - Color, secure windows, protected content
  - Bringing up a display on a board
- **41.** [Audio](book/chapters/33-audio.md)
  - The processes and their roles
  - AudioFlinger: threads and tracks
  - AAudio and MMAP
  - The policy: who decides
  - The AIDL audio HAL
  - Effects, spatial audio, and sound dose
  - AudioService: focus, volumes, and the hardening of Android 17
  - Audio on a board
  - Going further
- **42.** [Media: Codecs, Containers, DRM](book/chapters/34-media.md)
  - Who runs what
  - MediaCodec: the contract
  - Codec2: the interface below
  - The list of codecs, and which one is chosen
  - Extractors
  - Protected content
  - Performance class and transcoding
  - Bringing a hardware codec to a product
- **43.** [Camera](book/chapters/35-camera.md)
  - The objects and the processes
  - The model: a pipeline of requests
  - Streams and sessions
  - The HAL
  - The emulated cameras
  - External, virtual, and libcamera
  - The driver before the HAL
  - Testing and debugging
- **44.** [Connectivity](book/chapters/36-connectivity.md)
  - A network is an object
  - From the choice to the kernel
  - Firewall and counters in BPF
  - Ethernet on a product
  - Wi-Fi
  - Bluetooth
  - NFC, UWB, and Thread
  - Reading a network problem
- **45.** [Telephony](book/chapters/37-telephony.md)
  - Who does what
  - The radio HAL
  - A message and a call
  - A data connection
  - The configuration of an operator
  - Telephony on a product
  - Emergency, privacy, and debugging
- **46.** [Sensors, Location, USB, and Small Hardware](book/chapters/38-sensors-location.md)
  - Sensors: the path of an event
  - Rate, batches, and power
  - Your sensor
  - Location
  - USB, on both sides
  - Lights, vibration, infrared
  - A wire for the application
- **47.** [Storage](book/chapters/39-storage.md)
  - Which directory for which data
  - vold, the volume daemon
  - The shared storage: FUSE and MediaProvider
  - Removable disks, tried without hardware
  - Space
  - Performance and maintenance

### Security and Updates

- **48.** [The Security Model](book/chapters/40-security.md)
  - One user per application
  - What the kernel checks
  - How an application process loses its rights
  - Permissions
  - Protections added by the compiler
  - Attack surface and hardening
- **49.** [SELinux in Practice](book/chapters/41-selinux.md)
  - The model, on a real device
  - Asking questions to a policy
  - From the sources to the kernel
  - Labels: the files that name things
  - Applications
  - A policy for `opal`
  - Denials
  - Tests, from the desk to the CTS
- **50.** [Securing the Kernel: LSMs, Hardening, Namespaces, and Cgroups](book/chapters/41b-kernel-security.md)
  - The Linux Security Modules framework
  - The modules, one by one
  - What Android uses, and why
  - Hardening the kernel itself
  - Namespaces
  - Cgroups
  - A program that confines itself
  - Defense in depth for a product
- **51.** [Keys, Verified Boot, and Secure Hardware](book/chapters/42-keys-avb.md)
  - The keys of a product
  - Verified Boot by hand
  - Locked, unlocked, old, and damaged
  - Signing the release
  - Keystore and KeyMint
  - Attestation: proof at a distance
  - From the lock screen to the keys
  - The encryption of `/data`
- **52.** [Virtual Machines: pKVM, AVF, Microdroid](book/chapters/43-virtualization.md)
  - What isolates what
  - pKVM: the kernel loses a right
  - Who creates a machine
  - Microdroid: an Android without Java
  - A program that keeps a secret from Android
  - The identity of a machine
  - Who uses it
  - In a product
- **53.** [Updates: Slots, Snapshots, and Rollback](book/chapters/44-updates.md)
  - What an update must guarantee
  - From recovery to slots
  - Slots, and the memory of the bootloader
  - Virtual A/B: one copy and a difference
  - The merge
  - User data: the checkpoint
  - `update_engine` on one page
  - Rollback, and why it is limited
  - Three ways to install a build
  - Decisions for a fleet
- **54.** [The Workflow of an OTA](book/chapters/44a-ota-workflow.md)
  - The chain on one page
  - From the build to a signed target-files
  - Creating the packages
  - What delta_generator does
  - Inside the package
  - Real sizes and times
  - Verify before you publish
  - Distribution
  - Installation, action by action
  - Restart and first start
  - Interrupted, at every step
  - Errors
  - By cable: sideload and recovery
  - Enabling updates in a product
  - Troubleshooting and checklist
- **55.** [APEX Modules and Mainline](book/chapters/44b-apex-mainline.md)
  - One image, two signatures
  - What apexd does at each start
  - Mainline: the modules of Android
  - Installation
  - The way back
  - Your own modules

### Kernel and Porting

- **56.** [The Android Kernel](book/chapters/45-kernel.md)
  - From Linux to the device
  - One image and its modules
  - The interface of the modules
  - The configuration
  - Building: Kleaf and the DDK
  - What changed in recent kernels
  - What Android changes in Linux
  - Choosing a kernel for a product
  - Going further
- **57.** [What Android Adds to Linux](book/chapters/45b-android-kernel.md)
  - The difference, measured
  - Hooks for the modules
  - Sharing memory: Binder, memfd, DMA-BUF
  - When memory is short
  - Power and accounting
  - Scheduling
  - Files and storage
  - Network
  - Security
  - Finding out why it died
  - Devices
  - Summary: then and now
  - Without the patches: Android on a kernel of kernel.org
  - Going further
- **58.** [Linux Essentials for the Platform Developer](book/chapters/46-linux-basics.md)
  - Two systems on one kernel
  - The kernel in one page
  - The device model
  - The device tree
  - A complete driver
  - Use a subsystem before you write a driver
  - From the driver to the application
- **59.** [Flash Storage and File Systems](book/chapters/47-flash.md)
  - What flash memory is
  - Raw flash, in short
  - Managed flash: eMMC and UFS
  - The file systems, measured
  - One byte written by the application
  - Zoned storage
  - Replace a system that runs
  - Choosing
- **60.** [Bringing Android to a New Board](book/chapters/48-porting.md)
  - Choosing the hardware
  - What a port is made of
  - The order of work
  - The boot chain with U-Boot
  - Which HALs are mandatory?
  - A boot that stops
  - A product without a screen
  - How long does it take?
  - Going further

### Debugging, Performance, Tests

- **61.** [Debugging: Logs, Crashes, Debuggers](book/chapters/49-debugging.md)
  - What died, and where?
  - Reading the log
  - A native crash
  - Memory errors
  - Java: exceptions and silence
  - Debuggers
  - Reading a bugreport
  - When the kernel dies
- **62.** [Tracing and Profiling](book/chapters/50-tracing.md)
  - Trace, profile, count
  - Perfetto
  - A slow start, explained
  - The processor: simpleperf
  - The memory: heapprofd
  - Inside the kernel, and without changing the code
  - Windows: Winscope
  - Which tool?
- **63.** [Performance and Benchmarks](book/chapters/51-performance.md)
  - Measuring without fooling yourself
  - The start of an application
  - Frames that miss their date
  - What an operation costs
  - Processor, memory, storage: who is missing?
  - Benchmarks: thirty names, and what remains
  - The settings, layer by layer
  - Keeping it fast
- **64.** [Testing and Compatibility](book/chapters/52-testing.md)
  - Which test catches what
  - Without a device
  - A test of your own product
  - Trade Federation, the harness
  - The CTS, really
  - Reading a report, and accepting a failure
  - The HALs and the kernel: VTS
  - Several devices
  - A night of work for the machine

### Variants and Choices

- **65.** [Android Beyond the Phone](book/chapters/53-variants.md)
  - One source, several types
  - Cars
  - Televisions
  - Watches and glasses
  - Laptops and large screens
  - Little memory: Go
  - Android inside another system
  - Without a screen
  - Distributions, forks, and separate systems
- **66.** [Repositories, ROMs, Vendor Files, and Application Sources](book/chapters/53b-sources-roms.md)
  - The official server
  - The sources of the manufacturers
  - The distributions
  - Services that build or publish images
  - Vendor files
  - Application stores and repositories
  - Going further
- **67.** [Android or Embedded Linux?](book/chapters/54-choosing.md)
  - Four families
  - What a system costs in resources
  - What a system costs in time
  - Security, licenses, obligations
  - The decision
  - Both: the hybrid architectures
  - Moving from one to the other

### Appendices

- **A.** [From the 2014 Slides to This Book](book/chapters/90-appendices.md)
- **B.** [Commands by Task](book/chapters/90-appendices.md)
- **C.** [Identifiers, Files, and Properties](book/chapters/90-appendices.md)
- **D.** [Tools of the Examples](book/chapters/90-appendices.md)
- **E.** [Java and Kotlin for C Programmers](book/chapters/91-java.md)
- **F.** [The Git Repositories of AOSP](book/chapters/92-aosp-repositories.md)
- **G.** [Useful Links](book/chapters/93-links-solutions.md)
- **H.** [Solutions of the Exercises](book/chapters/93-links-solutions.md)
- [Glossary](book/chapters/95-glossary.md)
- Bibliography and index (in the PDF)

<!-- toc:end -->

## License

The text of the book is under the license [Creative Commons Attribution-ShareAlike 4.0](LICENSE), because the course of 2014 contained
material from the *Embedded Android* courseware of Karim Yaghmour (Opersys), published under CC BY-SA 3.0. The examples and the scripts are under the MIT license. See [LICENSE](LICENSE).
