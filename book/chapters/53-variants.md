# Android Beyond the Phone {#ch-variants}

The same source tree builds a phone, a television, a watch, the dashboard of a car, a laptop, and a virtual machine with
no screen and no Java. A manufacturer must know which of these exist in AOSP, which exist only at Google, and which are
finished. This chapter describes each type of device at the end of 2026: what defines it, what it adds to the
common platform, and which product to build to try it. The distributions made from AOSP by others are in [another
chapter](#ch-roms).

## One source, several types {#sec-variants-types}

![The common platform and what each type adds](figures/ch53-types.pdf){#fig-variants-types width=98%}

There is no "Android for televisions" in a separate repository. A [device type]{.idx} is a set of choices, made at four places:

- **A product**: makefiles that select the system applications and the modules ([chapter 12](#ch-products)).
- **A feature**, declared in an XML file of `/vendor/etc/permissions` or `/system/etc/permissions`, that the framework and the applications test with
  `PackageManager.hasSystemFeature()`.
- **Resources**: overlays that change the behavior of the framework, such as the number of users that run together.
- **A section of the [CDD]{.idx key="CDD!device types"}**, if the product must be compatible ([chapter 3](#ch-ecosystem)). Section 2 of the document for Android 17 has five types.

| Type | Feature | CDD | Example of requirement [@var-cdd] |
|:-----------|:------------------------------------------------------|:-----|:-------------------------------------------|
| Handheld | `android.hardware.touchscreen` | 2.2 | Screen of 4 to 8 inches; 1,280 MB for a full HD display in 64 bits |
| Television | `android.software.leanback` | 2.3 | A direction pad, Bluetooth, a screen over 24 inches or a video output |
| Watch | `android.hardware.type.watch` | 2.4 | Screen of 1.1 to 2.5 inches; 416 MB of memory; a microphone |
| Automotive | `android.hardware.type.automotive` | 2.5 | Screen of 6 inches or more; 4 GB for `/data` |
| Tablet | None: the size of the screen | 2.6 | As a handheld, with exceptions |
| PC | `android.hardware.type.pc` | None | |
| Embedded | `android.hardware.type.embedded` | None | |

: Types of devices {#tbl-variants-types}

The last two rows matter to industrial products: the feature exists in `PackageManager.java`, but no section of the CDD describes such a device. A control panel in a factory is outside of the compatibility program. It can use AOSP, but not the
name or the Google applications.

Our device declares none of the types:

```console
$ adb shell pm list features | grep -c "hardware.type"
0
```

AOSP contains one virtual device for almost every type. This list comes from `device/google/cuttlefish/AndroidProducts.mk`; we ran only the first one, and `lunch` with one of these names is the
quickest way to see the others ([chapter 10](#ch-build)).

| Product | What it is |
|:-----------------------------------|:-------------------------------------------------------------|
| `aosp_cf_x86_64_phone` | The device of this book |
| `aosp_cf_x86_64_foldable` | A phone with a hinge |
| `aosp_cf_x86_64_desktop` | A laptop: keyboard, windows |
| `aosp_cf_x86_64_tv` | A television |
| `aosp_cf_x86_64_wear` | A watch |
| `aosp_cf_x86_64_auto`, `..._auto_md` | A car; with several displays |
| `aosp_cf_x86_go_phone` | A phone with little memory |
| `aosp_cf_x86_64_only_phone_hsum` | A phone in headless system user mode |
| `aosp_cf_x86_64_slim` | A system with its drawing disabled, for tests |
| `aosp_cf_x86_64_minidroid` | No framework, no Java |
| `aosp_cf_riscv64_phone` | The phone for the RISC-V architecture |

: Cuttlefish products by type {#tbl-variants-cuttlefish}

## Cars {#sec-variants-auto}

Two products of Google have almost the same name. [Android Auto]{.idx} is an application of the phone that shows its screen on the display of a car, whatever system the car runs. [Android Automotive OS]{.idx} (AAOS) *is* the system of the car. Only the
second one concerns us. It is not a fork: it lives in the common tree [@var-aaos].

What it adds:

- **`CarService`** (`packages/services/Car`), a persistent application with its own services, such as `CarPropertyService` and `CarPowerManagementService`, next to `system_server` and connected to it. Applications use the library `android.car`.
- **The [VHAL]{.idx key="Vehicle HAL"}**, `hardware/interfaces/automotive/vehicle`: the whole car as a table of properties (`PERF_VEHICLE_SPEED`, `HVAC_TEMPERATURE_SET`), each with a type, an area, and a mode of change. The manufacturer connects it to the buses.
- **[EVS]{.idx key="Extended View System"}**, `hardware/interfaces/automotive/evs`: the camera of the rear, visible before the framework has started.
- **`audiocontrol`**: zones, and priorities between navigation, warnings, and music.
- **Several displays and several users** at the same time, for the driver and the passengers.
- **A power policy**: when the car is turned off, the VHAL asks for the stop, and the system first enters [garage mode]{.idx}, with the screen off, to execute the jobs that wait for an idle device [@var-garage]. Then it shuts down, suspends to memory, or hibernates, as the vehicle requested.

In a car, user 0 is nobody. This is the [headless system user mode]{.idx} (HSUM): user 0 runs the services, and each person, the first included, has a user from number 10. The property is `ro.fw.mu.headless_system_user`, set by `hsum_common.mk`.
Code that says "user 0" for "the owner" fails there. Verify the mode of a device with:

```console
$ adb shell cmd user is-headless-system-user-mode
false
```

### The software-defined vehicle {#sec-variants-sdv}

Android 17 publishes a second automotive platform, [AAOS SDV]{.idx key="Android Automotive OS!SDV"} (software-defined vehicle) [@var-sdv]. It is no longer a system for the screen but for the functions of the car: seats, lights, climate, telemetry, updates.

![Several systems on one processor](figures/ch53-sdv.pdf){#fig-variants-sdv width=90%}

The system *SDV Core* is an Android without a JVM. Its services are written in Rust or C++, described in an interface language (VSIDL), and delivered as APEX packages, that can be updated one by one. *SDV Media* draws the instrument cluster, with a
part that monitors the display of the warning lights. The products are in `device/google/sdv`, for example `aosp_cf_x86_64_sdv_core`. According to the documentation, the version published in the second quarter is the base for production, the one of the fourth quarter
is for evaluation. For a platform engineer, SDV Core is interesting even without a car: it is the first *maintained* example, in AOSP, of a small system made with the native half of Android ([below](#sec-variants-headless)).

## Televisions {#sec-variants-tv}

Android TV adds the [TV Input Framework]{.idx} [@var-tif]: each source of images (tuner, HDMI input, channel on the network) is an application that implements `TvInputService`; the database of the channels is in `TvProvider`. The interfaces are in
`hardware/interfaces/tv`: `tuner` for the demultiplexer and the descrambling, `hdmi` and `cec` for the cable, `input`, and `mediaquality` for the picture settings. The user has a remote control and no touch screen: everything must be
reachable with the direction keys.

AOSP contains the framework, `packages/apps/TvSettings`, `packages/apps/TvSystemUI`, the products of `device/google/atv`, and a reference television application. The home screen of the products in shops, *Google TV*, is not in it. The versions do not follow
those of the phones: the documentation of the platform  describes "Android 16 for TV" at the end of 2026, while phones have Android 17 [@var-tv16].

## Watches and glasses {#sec-variants-wear}

[Wear OS]{.idx} is a product of Google above AOSP. Version 7 (June 2026) is based on Android 17, and version 7.1 on Android 17 QPR2 [@var-wear]. The product `aosp_cf_x86_64_wear` of AOSP contains a reduced system with a few general applications, such as `Contacts` and `Settings`, and nothing made for a watch. A manufacturer without a license of Google starts from there and
writes the interface and the link with the phone.

[Android XR]{.idx} is the variant for headsets and glasses. The first headset is the Galaxy XR of Samsung [@var-xr]. Applications use the Jetpack XR libraries or OpenXR. `PackageManager` has the features (`android.software.xr.api.openxr`,
`android.hardware.xr.input.hand_tracking`), and the manifest of QPR2 has `external/openxr-sdk`, but we found no XR product and no compositor in it. Consider that the platform is not published.

## Laptops and large screens {#sec-variants-desktop}

Android has had free windows for years as an experiment. They are now a normal mode, [desktop windowing]{.idx}, with a title bar, resizing, a task bar, and a state for each display. In Android 17 it can be enabled per display [@var-desktop]. Each display is in one of two modes:

| | Desktop-first | Touch-first |
|:--------------------|:------------------------------------|:-------------------------------|
| Default window | Free | Full screen |
| Made for | Keyboard and pointer | Fingers |
| Default on | Laptops; external displays, typically | Tablets |

: The two modes of desktop windowing {#tbl-variants-desktop}

The code is in the shell of the window manager, `frameworks/base/libs/WindowManager/Shell` ([chapter 34](#ch-windows)). An industrial terminal with a mouse and a large screen profits from it at no cost.

In October 2026, Google began to sell laptops under the name [Googlebook]{.idx}, which it describes as built on the Android technology stack with foundations from ChromeOS [@var-googlebook]. The product `aosp_cf_x86_64_desktop` shows the public part of this work.

## Little memory: Go {#sec-variants-go}

[Android (Go edition)]{.idx key="Android Go"} is a configuration and not another system [@var-go]. `build/make/target/product/go_defaults_common.mk` contains the essential in a few lines:

```
PRODUCT_VENDOR_PROPERTIES += \
     ro.config.low_ram=true \

PRODUCT_SYSTEM_SERVER_COMPILER_FILTER := speed-profile

PRODUCT_ART_TARGET_INCLUDE_DEBUG_BUILD := false

PRODUCT_MINIMIZE_JAVA_DEBUG_INFO := true
```

The property  makes `ActivityManager.isLowRamDevice()` true: picture in picture, split screen, live wallpapers, and other functions are disabled by default. The CDD requires it under 1 GB. These options are useful on any small board, whatever its commercial name. The minimum of the commercial
program rises with the versions: 512 MB for Android 8.1, 1 GB for 11, 2 GB for 13.

::: {.history title="The variant for connected objects"}
Google had a version of Android for small devices: *Brillo* in 2015, then [Android Things]{.idx} from 2016. One application, no `SystemUI`, images built and updated by Google. In February 2019 it was limited to speakers and smart displays [@var-things], new projects stopped on January 5, 2021, and
the console closed one year later. The projects that depended on its servers for their updates had to move. AOSP, that you build and sign yourself, does not have this risk; a service of a supplier has it.
:::

## Android inside another system {#sec-variants-containers}

A Linux machine can run Android next to its own programs. The question is what the two share.

```{.stack caption="A container: two user spaces, one kernel" #fig-variants-container}
Linux programs [green]: Wayland compositor | your services | glibc
Android container [blue]: `system_server` | applications | `surfaceflinger` | Bionic
-- namespaces, cgroups, binderfs --
One Linux kernel [gray]: scheduler | drivers | `binder` module
```

| Method | Kernel | Isolation | Graphics | Examples |
|:--------------------|:---------------|:---------------|:-------------------------|:------------------------|
| Container | Shared, needs `binder` | Namespaces | The GPU of the host, directly | Waydroid |
| Virtual machine | Its own | Hypervisor | Virtual GPU, or a screen on the network | Cuttlefish, emulator |
| Two processors, or two systems on a hypervisor | Its own | Hardware | One display each, or shared planes | Cars, medical devices |

: Three ways to put Android beside Linux {#tbl-variants-inside}

[Waydroid]{.idx} is the open project of the first kind [@var-waydroid]. It starts an image derived from LineageOS in namespaces, and its composer gives each Android window to the Wayland compositor of the host. The image described by its documentation is based on Android 13: a container follows AOSP with
a delay, like any distribution. What it needs from the kernel is a short list: `CONFIG_ANDROID_BINDER_IPC`, `CONFIG_ANDROID_BINDERFS`, memfd in place of the old ashmem, and the usual options for containers. Since [binderfs]{.idx}, each container can have its own Binder devices ([chapter 24](#ch-binder)).

The choice between these methods is a choice of risk. In a container, a fault of the kernel stops both systems, and an attack on the kernel from an application reaches the host. That is acceptable for a desktop, seldom for the controller of a machine. [Chapter 67](#ch-choosing) compares the hybrid architectures.

The product of Microsoft in this family, *Windows Subsystem for Android*, was withdrawn on March 5, 2025 [@var-wsa].

::: {.history title="From the 2014 course"}
Under "ports", the slides listed the BlackBerry PlayBook, BlueStacks, and Alien Dalvik: systems that ran Android applications above another kernel, by implementing the API again or in a virtual machine. The idea lives in Waydroid and in the emulators for games. The PlayBook and Alien Dalvik are history.
:::

## Without a screen {#sec-variants-headless}

"[Headless]{.idx key="headless Android"} Android" means three different things, and the confusion costs time in meetings.

| Meaning | What runs | For |
|:------------------------------|:-------------------------------------|:-------------------------------------|
| No display connected | Everything; the composer simulates a display | A box with occasional screens, servers of tests |
| No framework | `init`, Binder, native services, APEX | Controllers, gateways, virtual machines |
| Headless system user (HSUM) | Everything; user 0 has no interface | Cars, shared devices |

: Three meanings of "headless" {#tbl-variants-headless}

**Without a display.** The framework needs a display to exist: applications ask for its size. It does not need a panel. A composer HAL that reports one virtual display is enough, and nothing in the framework is patched. That is what Cuttlefish does ([chapter 40](#ch-graphics)), and [chapter 38](#ch-customizing) shows how to remove the parts
that nobody will use. You keep the applications, the package manager, and the Java services, and you pay their price in memory.

**Without the framework.** Here `zygote` does not start, and the device is a Linux system with the native services of Android. Three products of the tree are built in this way:

| | `..._minidroid` | `..._sdv_core` | Microdroid |
|:-------------------|:----------------------------|:-----------------------------|:-------------------------------|
| Purpose | Test of native services | Functions of a car | Protected virtual machine |
| Location | `device/google/cuttlefish/shared/minidroid` | `device/google/sdv` | `packages/modules/Virtualization` |
| Java | No | No | No |
| `logd`, `servicemanager` | Yes | Yes | Reduced |
| APEX and updates | APEX | APEX, A/B | With its host |
| Maintained for products | No | Yes, for cars | Yes ([chapter 52](#ch-avf)) |

: Android systems without a framework {#tbl-variants-native}

The list of packages of `sdv_core_base.mk` is a good definition of the minimum:

```
PRODUCT_PACKAGES += \
    init_second_stage \
    libbinder \
    libbinder_ndk \
    ...
    apexd \
    atrace \
    debuggerd \
    linker \
    servicemanager \
    service \
    tombstoned \
    ...
    logcat \
    logd \
```

There are two ways to prevent the start of the framework. SDV Core and the minidroid product give `init` another main script, with `androidboot.init_rc` in the boot configuration ([chapter 18](#ch-init)). The file `core_no_zygote.mk` keeps the normal
script but sets `ro.zygote=no_zygote` and installs `init.no_zygote.rc`, whose only content is this comment:

```
# This is an empty file that does not specify any zygote services.
# It exists to support targets that do not include a zygote.
```

What you gain was measured on Cuttlefish with 3 GB of memory. We started the complete system, then stopped the framework, then also stopped every native service that a minimal system does not need:

```{.plot caption="Memory used on a device of 3 GB" x="0 5 1 state" y="0 1500 250 MB" #fig-variants-memory}
bar with the framework: 1,1322
bar native services only: 2,520
bar minimal: 3,404
bar the same kernel with BusyBox: 4,95
```

These values are `MemTotal - MemAvailable`. The framework costs about 800 MB here, before any application of yours. The last bar is another virtual machine, with the same kernel and memory but one program in its user space (example `54-floor`): the kernel
alone needs 84 to 113 MB in 13 runs, and a third of this is a reserve of free pages, which `MemAvailable` excludes and which grows with the memory: on a machine of 512 MB, the same system uses 48 MB. Our two middle values come from a system that had started completely before we stopped its parts, so they also contain what the full start left in the kernel, drivers and caches. A product built
without the framework from the beginning uses less than 404 MB; we did not measure how much less. Without it, you lose the applications, the package manager, the Java API, the connectivity
service, and the web view; you keep Binder, SELinux and its policy, verified boot, A/B updates, APEX, `logd`, `tombstoned`, Perfetto, and the HALs.

Is it still Android, and is it worth it compared with a small Linux system? It is if you already have Android elsewhere, on the same processor or in the same company: the same HALs, the same update server, the same tools, the same engineers. If this is the only product, compare
honestly with Yocto or Buildroot ([chapter 67](#ch-choosing)).

## Distributions, forks, and separate systems {#sec-variants-forks}

A *distribution* follows AOSP, version after version, with changes: LineageOS, GrapheneOS, CalyxOS, /e/OS, Replicant. [Chapter 66](#ch-roms) presents them, with their sources and the way to build them. A *fork* leaves the common road and carries the cost of each merge itself.
A *separate system* has no code of Android any more, even if its past suggests it. Two former forks took this last step:

- **Amazon.** Fire OS is a fork of Android and continues. In September 2025 Amazon announced *Vega OS*, based on Linux, for its new devices; its applications are written with React Native [@var-vega].
- **Huawei.** HarmonyOS began with the code of AOSP. Since the version called "Next", presented in 2024, it contains none [@var-harmony].

Both companies have their own application store. The lesson for a smaller product is about distance: the further a tree is from AOSP, the more each security bulletin costs. Keep the changes in `device/`, `vendor/`, and overlays; send the rest upstream or do without it.

::: exercises
1. List the features of the device with `pm list features`. Which ones does an application test to know that it runs on a television?
2. Compare `vsoc_x86_64_only/tv/aosp_cf.mk` and `vsoc_x86_64_only/wear/aosp_cf.mk` in `device/google/cuttlefish`. Which file chooses the system applications in each one?
3. Print `cmd user list` on your device. How would the list look in headless system user mode, and which numbers would the users have?
4. Read `sdv_core_base.mk` in `device/google/sdv` and list five packages of a phone that are not in it. What replaces `system_server`?
5. On a second Cuttlefish device, execute `stop` as root and compare `MemAvailable` in `/proc/meminfo` before and after. Which processes with the user `system` are still alive?
6. A customer asks for "headless Android" for a gateway with an occasional HDMI screen for the technician. Which of the three meanings do you propose, and what would make you change your mind?
:::
