# Examples

Every directory contains one subject of the book, with a README, a Makefile, and a test. The number is
the one of the file of the chapter in `book/chapters/`.

    cuttlefish/cvd.sh fetch            # download a virtual Android device (once, 2.2 GB)
    cuttlefish/cvd.sh start            # start it
    make                               # compile everything
    make check                         # run all the tests
    make -C 18-raw-binder check        # one example
    make -C 18-raw-binder deps         # install the packages

## How they are compiled

Neither the source tree of Android nor Android Studio is necessary. The programs in C, C++, Rust, and Java are compiled
in a container (`Dockerfile`, `container.sh`) with the compiler of AOSP and small packages downloaded from
the public servers of AOSP by `toolchain.sh`. `common.mk` contains the rules for native programs, `app.mk` those for applications.

Set `AA_NATIVE=1` to use the tools of your machine instead of the container.

## Where they run

On the virtual device of [`cuttlefish/`](cuttlefish/README.md), or on your own: `AA_ADB=adb make check`. Without a device, the tests that need one print
SKIP. The few tests that restart or modify the system use a second virtual device, started for them.

Everything large goes into `~/android-lab`; set `AA_WORK` to choose another directory.

## Python and bash

Every tool written in Python also exists in bash, with the same options and the same output; the tests compare the two.

## The examples

| Directory | Subject |
|---|---|
| [`02-journey`](02-journey/README.md) | Follow a touch and a connection through the system |
| [`03-notice`](03-notice/README.md) | The licenses of what is in the images |
| [`04-apk`](04-apk/README.md) | Read an APK without the SDK |
| [`04-app`](04-app/README.md) | A complete application, driven from the shell |
| [`04-screen`](04-screen/README.md) | A screen, as an application sees it |
| [`04b-apk-inspect`](04b-apk-inspect/README.md) | The map of an APK, its signing block, its resources |
| [`04b-shared-library`](04b-shared-library/README.md) | One Java library, shared in every way |
| [`04c-languages`](04c-languages/README.md) | One function, thirteen versions, one package |
| [`04d-flutter`](04d-flutter/README.md) | A Flutter application without the Flutter tool |
| [`04e-kotlin`](04e-kotlin/README.md) | What Kotlin becomes |
| [`05-manifest`](05-manifest/README.md) | Read a repo manifest, fetch one directory without repo |
| [`06-incremental`](06-incremental/README.md) | What runs again when something changes |
| [`07-androidbp`](07-androidbp/README.md) | A small project described for Soong |
| [`08-products`](08-products/README.md) | A device and a product, checked by the true product configuration |
| [`09-images`](09-images/README.md) | Decode the images of Android |
| [`10-adb-protocol`](10-adb-protocol/README.md) | Speak to a device without adb and without fastboot |
| [`10-hello`](10-hello/README.md) | A first native program |
| [`10b-adb`](10b-adb/README.md) | Scripts around adb |
| [`10c-ndkstub`](10c-ndkstub/README.md) | Stub libraries, or how the NDK is made |
| [`10c-sdk`](10c-sdk/README.md) | An SDK with your own API |
| [`11-boot-timeline`](11-boot-timeline/README.md) | The timeline of the last boot |
| [`11-misc`](11-misc/README.md) | Decode the partition misc |
| [`13-init-rc`](13-init-rc/README.md) | Read the init scripts in the order of init |
| [`13-properties`](13-properties/README.md) | Read and watch the system properties |
| [`13-service`](13-service/README.md) | A daemon started by init |
| [`13-uevents`](13-uevents/README.md) | Listen to the kernel |
| [`14-server-timing`](14-server-timing/README.md) | Where does system_server spend its time? |
| [`15-bootchart`](15-bootchart/README.md) | Where does the time of the boot go? |
| [`16-bionic`](16-bionic/README.md) | The C library and the dynamic linker of Android |
| [`17-daemons`](17-daemons/README.md) | The native processes of Android |
| [`18-raw-binder`](18-raw-binder/README.md) | The protocol of the Binder driver, without libbinder |
| [`19-aidl-service`](19-aidl-service/README.md) | A complete service with AIDL |
| [`20-opal-hal`](20-opal-hal/README.md) | A HAL, from the interface to its tests |
| [`21-app-process`](21-app-process/README.md) | A command line tool in Java |
| [`21-dex`](21-dex/README.md) | Read a DEX file, and the headers of the other files of ART |
| [`21-java-bench`](21-java-bench/README.md) | The same loops, interpreted, compiled and in C++ |
| [`21-jni`](21-jni/README.md) | The price and the rules of the border between Java and C |
| [`22-cow`](22-cow/README.md) | Copy on write, measured |
| [`22-zygote-client`](22-zygote-client/README.md) | Speak to the zygote |
| [`22-zygote-species`](22-zygote-species/README.md) | One service, four zygotes |
| [`23-lock-chain`](23-lock-chain/README.md) | Who blocks whom |
| [`23-minidumpsys`](23-minidumpsys/README.md) | The principle of dumpsys |
| [`24-exit-info`](24-exit-info/README.md) | Why did the processes end? |
| [`24-process-states`](24-process-states/README.md) | The importance of a process, seen from the kernel |
| [`25-memhog`](25-memhog/README.md) | What the numbers of memory mean, and a safe place to use too much of it |
| [`25-procmem`](25-procmem/README.md) | Who uses the memory |
| [`26-abx`](26-abx/README.md) | Read the binary XML files of the system |
| [`26-splits`](26-splits/README.md) | One application in several files, and what the system refuses |
| [`27-input`](27-input/README.md) | An input device made of software |
| [`28-power`](28-power/README.md) | Wake locks, jobs, alarms, Doze |
| [`29-service-map`](29-service-map/README.md) | The services of a device |
| [`30-system-service`](30-system-service/README.md) | `opal`, a new service in system_server |
| [`31-bootanimation`](31-bootanimation/README.md) | Draw, pack, and check a boot animation |
| [`31-kiosk`](31-kiosk/README.md) | A device with one application |
| [`31-product`](31-product/README.md) | The product partition of a small product |
| [`31b-appmanager`](31b-appmanager/README.md) | An application manager that starts with Android |
| [`31b-updater`](31b-updater/README.md) | A system update application |
| [`32-framestats`](32-framestats/README.md) | Where the time of a frame goes |
| [`32-surface`](32-surface/README.md) | Two layers without View, HWUI, or OpenGL |
| [`33-aaudio-tone`](33-aaudio-tone/README.md) | Which audio path did I get, and how late is it? |
| [`33-audio-hal`](33-audio-hal/README.md) | Play a sound without AudioFlinger |
| [`34-clearkey`](34-clearkey/README.md) | An encrypted video, from the key request to the picture |
| [`34-mediacodec`](34-mediacodec/README.md) | Encode, multiplex, extract, decode |
| [`35-camera-burst`](35-camera-burst/README.md) | One exposure per request |
| [`35-v4l2-check`](35-v4l2-check/README.md) | Qualify a V4L2 camera before the HAL |
| [`36-bpf-maps`](36-bpf-maps/README.md) | How the kernel counts and filters the traffic |
| [`36-ethernet`](36-ethernet/README.md) | A second Ethernet port, its configuration, and its network |
| [`37-modem-at`](37-modem-at/README.md) | Speak AT to the modem, and play the network |
| [`38-sensors`](38-sensors/README.md) | The sensors with the NDK |
| [`38-usb-gadget`](38-usb-gadget/README.md) | A USB device made of files |
| [`39-fuse-cost`](39-fuse-cost/README.md) | What shared storage costs |
| [`39-power-cut`](39-power-cut/README.md) | Which writes survive |
| [`39-scoped-storage`](39-scoped-storage/README.md) | The shared storage seen by an application |
| [`40-sandbox`](40-sandbox/README.md) | What each sandbox refuses |
| [`41-sepolicy`](41-sepolicy/README.md) | Questions to the policy of a device, and a new domain |
| [`41b-confine`](41b-confine/README.md) | Confine a program, and measure the security of a kernel |
| [`42-attestation`](42-attestation/README.md) | A key in the secure hardware, and its certificates |
| [`42-avb`](42-avb/README.md) | Verified Boot by hand |
| [`42-locked`](42-locked/README.md) | The keys of the storage, and a locked device |
| [`43-vm`](43-vm/README.md) | Virtual machines on Android |
| [`44-ota`](44-ota/README.md) | A real update, from the package to the reboot |
| [`44-payload`](44-payload/README.md) | Inside payload.bin |
| [`44b-apex`](44b-apex/README.md) | A module of Android, opened, changed, installed, rolled back |
| [`45-gki-module`](45-gki-module/README.md) | A module for the unmodified kernel of the device |
| [`45-kernel-config`](45-kernel-config/README.md) | The kernel configuration that Android requires |
| [`45b-android-kernel`](45b-android-kernel/README.md) | What Android adds to Linux |
| [`46-char-driver`](46-char-driver/README.md) | A character driver for Linux 6.18 and later |
| [`47-filesystems`](47-filesystems/README.md) | Size and speed of the same directory in several file systems |
| [`48-bringup`](48-bringup/README.md) | Why does the boot stop, and which HALs are there? |
| [`49-crash`](49-crash/README.md) | Six crashes, and how to read their tombstones |
| [`49-debugger`](49-debugger/README.md) | A breakpoint in Java and in C++ |
| [`49-triage`](49-triage/README.md) | What happened on this device? |
| [`50-flame`](50-flame/README.md) | Where does the processor time go? |
| [`50-perfetto`](50-perfetto/README.md) | Record a trace and explain a slow start |
| [`51-cold-start`](51-cold-start/README.md) | Measure a start, and know when a difference is real |
| [`51-costs`](51-costs/README.md) | What do elementary operations cost? |
| [`52-cts`](52-cts/README.md) | Run a part of the CTS, and read a report |
| [`52-product-test`](52-product-test/README.md) | The acceptance tests of a product, and a nightly job |
| [`53b-repos`](53b-repos/README.md) | List, count, and compare the repositories of Android |
| [`54-floor`](54-floor/README.md) | The smallest user space on the kernel of Android |
| [`54-meld`](54-meld/README.md) | Glibc and Bionic side by side |
| [`91-java`](91-java/README.md) | Java and Kotlin for C programmers |
