# Customizing a Product {#ch-customizing}

An Android product is AOSP with a few hundred decisions: what the power key does, which applications are there, what the user can
reach, how it looks during the boot. Almost all these decisions can be made *without modifying* the sources of Android, and this is what keeps a
product maintainable. This chapter gives the mechanisms, from the cheapest to the most expensive one, then applies them to a
complete case: a device with a single application. `examples/31-product` contains this product, and runs it on the virtual device.

## Where a change belongs {#sec-custom-where}

| Mechanism | Changes | Cost at the next version of Android |
|:---------------------------------------|:-------------------------------------------|:------------------------------------|
| Properties, `PRODUCT_*` variables | language, sounds, limits, services | none |
| XML files in `etc/permissions`, `etc/sysconfig` | features, exemptions, first permissions | almost none |
| Resource overlays (RRO) | 1,700 values of the framework, SystemUI, Settings | read the list of removed names |
| Packages: `PRODUCT_PACKAGES`, `overrides` | applications, launcher, keyboard | your own code only |
| Device policy, at run time | what the user may do | none: public API |
| HAL, system service of the product | functions, hardware ([26](#ch-hal), [37](#ch-new-service)) | API of the system |
| Patch in `frameworks/base` or SystemUI | everything | a merge for each release, each month |

: The ways to customize, from the cheapest one {#tbl-custom-where}

The order is also the order in which to look for a solution. Before a patch, search the
resource: `grep config_ frameworks/base/core/res/res/values/config.xml`, with its comments, is the best documentation of what Google itself had
to make adjustable for the products of others.

The files belong in the `product` partition when they concern the software product, and in `vendor` or `odm` when they describe the hardware (the
resolution of a panel, the shape of a camera hole). A generic system image can then replace `system` without
losing them ([chapter 13](#ch-images)).

::: {.history title="From the 2014 course"}
The course added its files and options directly in `frameworks/base`, `packages/apps`, and `device/`, with overlays that the build copied over the original resources. The build-time
overlay still exists (`PRODUCT_PACKAGE_OVERLAYS`), but it changes `framework-res.apk` itself, and is thus
impossible in a product whose `system` image is common to several devices. With `PRODUCT_ENFORCE_RRO_TARGETS := *`, the build converts it into runtime overlays, whose
names end with `__auto_generated_rro_product.apk`.
:::

## Resource overlays {#sec-custom-overlay}

A [runtime resource overlay]{.idx key="overlay!runtime resource (RRO)"} is a package without code. It names a target package, and gives other values for some of its resources:

```{.xml include="31-product/framework-overlay/AndroidManifest.xml"}
```

```{.xml include="31-product/framework-overlay/res/values/config.xml"}
```

The names must exist in the target; the identifiers do not have to match. [`idmap2`]{.idx key="overlay!idmap2"} compares the two resource tables
by name, and writes the correspondence in `/data/resource-cache`. The lookup of a resource then reads this small table before the original
value, in each process, without IPC [@aosp-rro]:

![From an overlay package to the value that a program reads](figures/ch31-overlay.pdf){#fig-custom-overlay width=92%}

The path on the right explains the most frequent surprise. There are three kinds of overlays:

- **[Static]{.idx key="overlay!static"}** (`isStatic="true"` in a system partition): Zygote loads it, thus all the processes and `system_server` have it from their
  first instruction. It cannot be disabled.
- **Mutable**: a package that `cmd overlay enable`, or an application with the permission, activates. [`OverlayManagerService`]{.idx} then sends the
  new list to the processes that use the target. The navigation modes and the shapes of the camera holes are such overlays.
- **[Fabricated]{.idx key="overlay!fabricated"}**: an overlay without an APK, created at run time from values. The dynamic colors, computed from the wallpaper, use it: `android:dynamic_0` in the
  list of any device.

```console
# cmd overlay fabricate --target android --name autopower \
      android:bool/config_enableAutoPowerModes 0x12 0x1
# cmd overlay enable com.android.shell:autopower
# cmd overlay lookup android android:bool/config_enableAutoPowerModes
true
# reboot; ...; dumpsys deviceidle enabled deep
0
```

The lookup says `true`, even after a reboot, but Doze remains disabled: `DeviceIdleController` reads the
value when `system_server` starts, before the mutable overlays are applied. A value of the *framework* used by a service needs
a static overlay. With the overlay of our example, the last command prints `1`.

When several overlays change the same value, the last one wins, in this order:

```console
$ adb shell cmd overlay partition-order
Partition order (low to high priority): system, vendor, odm, oem, product, system_ext
Established by default
```

`/product/overlay/partition_order.xml` changes the order; inside a partition, `android:priority` decides. A file `overlay/config/config.xml` in a partition can fix
the state of each overlay instead of the attribute `isStatic`:

```xml
<config>
    <overlay package="org.example.opal.product.framework" mutable="false" enabled="true"/>
</config>
```

A target may restrict the operation: resources inside an [`<overlayable>`]{.idx key="overlay!overlayable"} element can only be changed by overlays that satisfy its *policy*
(partition, signature, role). The framework, whose `config_` values are not declared overlayable, accepts all those of the system partitions; the modules such as
Wi-Fi or tethering declare a precise list, in a file `overlayable.xml`.
`idmap2` ignores the forbidden names, and the only symptom is a line in the log.

These values answer most of the questions of embedded products. The defaults are those of AOSP:

| Resource of the framework | Default | Effect |
|:--------------------------------------------------|:--------|:-----------------------------------------------|
| `config_enableAutoPowerModes` | false | Doze and app standby |
| `config_longPressOnPowerBehavior` | 5 | 0: nothing, 1: menu, 5: assistant |
| `config_shortPressOnPowerBehavior` | 1 | 0: nothing, 1: sleep, 5: home |
| `config_showNavigationBar`, `config_navBarInteractionMode` | false, 0 | presence of the bar; 0: three buttons, 2: gestures |
| `config_disableLockscreenByDefault` | false | no lock screen when no PIN is set |
| `config_lidOpenRotation`, `config_reverseDefaultRotation` | -1, false | orientation |
| `config_allowAllRotations` | false | 180 degrees too |
| `config_enableWallpaperService` | true | the service, and its buffers |
| `config_multiuserMaximumUsers` | 1 | more than one user |
| `config_statusBarIcons` | list | order of the icons, and which exist |
| `config_defaultBrowser`, `config_defaultSms`, ... | | first holders of the roles |
| `config_systemUIServiceComponent`, `config_recentsComponentName` | SystemUI, Launcher3 | which package provides them |
| `config_deviceSpecificSystemServices` | empty | your services ([chapter 37](#ch-new-service)) |

: Useful resources for an embedded product {#tbl-custom-resources}

SystemUI, Settings, SettingsProvider, and Launcher3 have their own `config.xml` or `defaults.xml`, which an overlay changes in the
same way.

## Configuration files {#sec-custom-files}

At its start, `PackageManagerService` reads the XML files of `etc/permissions` and `etc/sysconfig` in every partition
(class [`SystemConfig`]{.idx}, about seventy different elements), and the first user receives the permissions of `etc/default-permissions`.

| Element | Directory | Effect |
|:---------------------------------|:---------------------|:-------------------------------------------------------------------|
| `<feature>`, `<unavailable-feature>` | `permissions` | what `hasSystemFeature()` answers; the second one always wins |
| `<library>` | `permissions` | shared library for `<uses-library>` |
| `<privapp-permissions>` | `permissions` | privileged permissions accepted for a package |
| `<allow-in-power-save>` | `sysconfig` | not restricted by Doze |
| `<allow-implicit-broadcast>` | `sysconfig` | broadcast delivered to the manifests |
| `<initial-package-state>` | `sysconfig` | `stopped="false"`: started normally after the installation |
| `<install-in-user-type>` | `sysconfig` | in which types of users the package is present |
| `<disabled-in-sku>`, `<enabled-in-sku-override>` | `sysconfig` | variants of a product |
| `<exception>` | `default-permissions` | runtime permissions already granted |

: Elements of the configuration files {#tbl-custom-files}

Three details cost time to those who do not know them:

- A **[privileged permission missing]{.idx key="permission!privileged allowlist"}** from the allowlist stops the boot, on purpose: `system_server` throws an exception with the name of the package and
  of the permission [@aosp-privapp]. The build can check it (`privapp_allowlist` in `Android.bp`).
- A **[preinstalled application is stopped]{.idx key="application!stopped state"}** until its first start: it does not receive `BOOT_COMPLETED`. This
  is new (`config_stopSystemPackagesByDefault`). If your application has no icon, it needs
  `<initial-package-state package="..." stopped="false"/>`. [Chapter 39](#ch-system-apps) compares the ways to start with Android.
- The **[default permissions]{.idx key="permission!granted by default"}** are granted when a user is created, or after an update of the system; not at each boot. On a device
  that you modify by hand, nothing happens. The test of the example therefore creates a second user:

```console
$ adb shell dumpsys package org.example.opal.kiosk
...
        android.permission.CAMERA: granted=true, flags=[ SYSTEM_FIXED|GRANTED_BY_DEFAULT ]
```

## Applications {#sec-custom-apps}

A product installs its applications in `/product/app`, or `/product/priv-app` when they need privileged permissions. To *remove* one, there is no
variable: a list that you inherit cannot be reduced. Either inherit a smaller product (`base_*.mk` or `media_*.mk` instead of `handheld_*.mk`), or let your module take the
place of the other:

```{.text include="31-product/aosp/vendor/example/opal/product/Android.bp" snippet="kiosk"}
```

With [`overrides`]{.idx key="Android.bp!overrides"}, the kiosk of the example replaces the launcher. The rest of the file declares the overlays, and one `prebuilt_etc` for each XML file. The other replacements are choices among installed packages:

| Function | How the system finds it |
|:-----------------------|:---------------------------------------------------------------------------------------|
| Home screen | activity with the category `HOME`; the role `android.app.role.HOME` when there are several |
| Recent applications | `config_recentsComponentName`; must share the launcher's certificate or be privileged |
| Keyboard | `InputMethodService` of a system package, enabled by default if its languages match |
| WebView | `config_webview_packages.xml`: list of accepted packages, in order |
| First start | `HOME` activity with a higher priority, which disables itself at the end; AOSP: `Provision` |
| Assistant, browser, SMS | roles, `config_default...` |

: Replacing standard applications {#tbl-custom-apps}

The application [`Provision`]{.idx key="provisioning!Provision application"} of AOSP shows nothing: it writes `device_provisioned` and `user_setup_complete` in the settings, then disables itself. A product
that replaces it must write these two values too. Until then the Home key, the notification shade, and calls are blocked, and nobody understands why.

::: {.history title="From the 2014 course"}
The bookmarks of the browser and the list of e-mail providers were files to modify. Both applications have left AOSP; the image
contains only a small WebView test browser. The APN list still exists: `/product/etc/apns-conf.xml`, read by the
telephony provider at its first start. What an operator requires is now in *[carrier configuration]{.idx key="carrier configuration"}*, hundreds of keys that `CarrierConfigManager` documents: the
package CarrierConfig contains a file for each operator, and `cmd phone cc set-value` changes one for a test ([chapter 45](#ch-telephony)).
:::

## Boot animation {#sec-custom-bootanim}

Between the logo of the bootloader and the home screen, [`bootanimation`]{.idx key="boot animation"} plays the images of a zip archive ([chapter 20](#ch-bootcomplete)
describes when it starts and stops). A text file, `desc.txt`, describes them:

```text
360 674 30
c 1 0 part0
f 0 0 part1 15
```

The first line gives the size and the number of images per second. Each other line is a part: type, repetitions (0 means until the end of the
boot), pause, directory. The types are `p` (interrupted when the boot ends), `c` (always played completely), and `f` (`p`, then a fade of N images). A color
`#RRGGBB` and the position of a clock may follow [@aosp-bootanim]. Two lines change the colors at run time, `dynamic_colors` and `device_colors`, for images whose
channels are masks.

`examples/31-bootanimation` draws a ring with a small C program that writes PNG files, and packs it. The interesting part is the verification, because `bootanimation` never complains: it
shows a black screen.

```{.python include="31-bootanimation/bootanim.py" snippet="desc"}
```

| Mistake | Result |
|:---------------------------------------------------------|:------------------------------------------------|
| images compressed in the archive (use `zip -0`) | ignored, black screen |
| no end of line after the last part | this part is not played |
| images with another ratio than the panel | stretched: the size of `desc.txt` fills the whole display |
| files not in order in the archive | played in the order of the archive, not of the names |
| 1080p PNG images, 60 per second | the decoder cannot follow; reduce the size, use a palette, or `trim.txt` |
| part of type `c` with a long duration | the boot is longer by the same time |

: Mistakes that a boot animation hides {#tbl-custom-bootanim}

The archive is searched in the APEX `com.android.bootanimation`, then in `/product/media`, `/oem/media`, and `/system/media`. `bootanimation-dark.zip` is used when
`ro.boot.theme` is 1; `shutdownanimation.zip`, in the same directories, is for the shutdown. Without any of them, the program draws the
word "ANDROID" with a moving light.

```console
# setprop service.bootanim.exit 0; start bootanim
# logcat -d -s BootAnimation
D BootAnimation: /product/media/bootanimation.zip is loaded successfully
D BootAnimation: Playing files = .../part0, Requested repeat = 1, playUntilComplete = true
D BootAnimation: Playing files = .../part1, Requested repeat = 0, playUntilComplete = false
```

## A kiosk {#sec-custom-kiosk}

A vending machine, a check-in terminal, a control panel: one application, and no way to leave it. There are several levels:

| Solution | The user can still | Needs |
|:--------------------------------------|:------------------------------------------|:-------------------------------|
| Application is the home screen, immersive mode | open the notification shade, the settings, recent applications | an APK |
| Screen pinning | leave with two keys | the user's agreement |
| Lock task mode | nothing that you did not allow | device owner |
| The same, SystemUI and launcher removed | nothing | a product |
| User of type `full.DEDICATED_TASK` | nothing, and other users remain | system application, new |

: Levels of isolation of an application {#tbl-custom-kiosk}

[Lock task mode]{.idx key="kiosk!lock task mode"} is the right level for most products: it uses public API only, so the kiosk can also run on a commercial tablet [@android-lock-task]. The application must be in the list of
an owner ([chapter 36](#ch-catalog)):

![The states of a kiosk](figures/ch31-kiosk.pdf){#fig-custom-kiosk width=100%}

```{.java include="31-kiosk/src/org/example/opal/kiosk/Admin.java" snippet="policy"}
```

```{.java include="31-kiosk/src/org/example/opal/kiosk/KioskActivity.java" snippet="lock"}
```

In this mode, [`LockTaskController`]{.idx} refuses the start of any activity of another package. The features (`setLockTaskFeatures()`) give back parts of the
interface, one by one: clock and battery, notifications, Home, recent applications, power menu, lock screen.

```console
$ adb shell dpm set-device-owner org.example.opal.kiosk/.Admin
Success: Device owner set to package org.example.opal.kiosk/.Admin
$ adb shell input keyevent HOME
$ adb shell am start -a android.settings.SETTINGS
Error: Activity not started, unknown error code 101
$ adb shell dumpsys activity | grep mLockTaskModeState
    mLockTaskModeState=LOCKED
```

The code calls `apply()` at each start, and not only when it becomes the owner. It is a habit to take: after an update of the application, a new policy must reach the devices that
were installed two years ago.

**How a device gets its owner.** `dpm` is for tests: it needs adb. In production, there are two ways. The public one is the [provisioning]{.idx key="device policy!provisioning"}: the first start screen
reads a QR code that contains the address of the application and its hash. For your own product, a privileged application
with the permission `MANAGE_PROFILE_AND_DEVICE_OWNERS` calls `DevicePolicyManager.provisionFullyManagedDevice()` at its first start. In
both cases the device must have no account yet.

**The ways out.** Test them all: power key held (hardware reset, menu), keys of the bootloader and of recovery, USB (`user` build, `ro.adb.secure`), safe mode, a crash of the application (the
home activity restarts, but for how long?), a permission dialog, a keyboard with a settings key, a link that opens a browser, an emergency call, and above all, the case
when *you* must enter: keep a [hidden gesture]{.idx key="kiosk!maintenance access"} with a code, or a remote command.

## Look: bars, colors, fonts {#sec-custom-look}

The status bar, the shade, the lock screen, the volume panel, and the dialogs of the system are in SystemUI, a large application (written in Kotlin, with Compose, and hundreds of flags) that
changes at each quarterly release. Modify it only as a last resort. What overlays can do:

- the icons: `config_statusBarIcons` in the framework (order), `config_statusBarIconsToExclude` in SystemUI. The equivalent of the exercise of 2014, to add an icon, is
  `StatusBarManager.setIcon()` from a system service with `STATUS_BAR` permission; it needs a new slot in the list, not a new class in SystemUI;
- the parts: `StatusBarManager.disable()` hides the notifications, the clock, or the Home button at run time. It is what the lock task mode uses;
- the tiles of quick settings: `quick_settings_tiles_default`;
- the classes that SystemUI starts: `config_systemUIServiceComponentsPerUser`.

A *[theme]{.idx key="theme"}* is also a set of overlays. The applications of the system use `Theme.DeviceDefault`, whose colors are the resources `system_accent1_500` and
others, computed from the wallpaper or from a color of the user. A product that wants its own color overlays these resources,
or `config_...` values of the theme service. Fonts are in `/product/fonts` with a file `/product/etc/fonts_customization.xml`, which adds a family without
replacing the list of the system.

## Removing parts, down to headless {#sec-custom-remove}

Why remove? The storage used, the memory, the time of the boot, the attack surface, and the number of components to follow. `SystemServer` tests
a feature, a resource, or a property before it starts about sixty of its services:

| To remove | Set |
|:------------------------------------|:-------------------------------------------------------------------------|
| Printing, backup, widgets, picture in picture | `<unavailable-feature>` `android.software.print`, `.backup`, `.app_widgets`, `.picture_in_picture` |
| Telephony, telecom | features `android.hardware.telephony*`; inherit `generic_no_telephony.mk` |
| Slices | *add* the feature `android.software.slices_disabled` |
| Camera service | property `config.disable_cameraservice=true`, and no camera provider |
| Network time, text classification | `config.disable_networktime`, `config.disable_systemtextclassifier` |
| Advertising, personalization | `ro.system_settings.service.adservices_enabled=false`, `...odp_enabled=false` |
| Wallpaper, virtual devices | resources `config_enableWallpaperService`, `config_enableVirtualDeviceManager` |
| Autofill, credentials, content capture | features, or empty `config_default...Service` |

: What SystemServer accepts not to start {#tbl-custom-remove}

An application that calls `getSystemService()` for an absent service receives `null`. The compatibility rules ([chapter 3](#ch-ecosystem)) require many of these features on a phone or a tablet; an industrial panel
that does not claim compatibility is free.

Without a screen, there are three levels, and they are not successive steps of the same work ([chapter 65](#sec-variants-headless) compares the products that use them):

| Level | What you remove | What remains |
|:-------------------------|:---------------------------------------|:------------------------------------------|
| No interface | launcher, SystemUI, keyboard, wallpaper | the framework and its applications |
| No panel | the display driver | the same, on a display that does not exist |
| No framework | Zygote, thus `system_server` and all the APKs | `init`, HALs, native services, APEX |

: Three levels of removal {#tbl-custom-headless}

**No interface.** Remove the packages with `overrides`, as the kiosk does. SystemUI is not an ordinary application: `SystemServer` starts the
component named by `config_systemUIServiceComponent`, and the keyguard, the volume panel, and the permission to project the screen are in it. A product without it must verify each of
these paths.

The virtual device can show the result without a build:

```console
# pm disable com.android.systemui; pm disable com.android.launcher3
# pm disable com.android.inputmethod.latin; sleep 20; reboot
# dumpsys window | grep mCurrentFocus
  mCurrentFocus=Window{... com.android.settings/com.android.settings.FallbackHome}
# am start -a android.settings.SETTINGS
```

The boot finishes and nothing crashes. The home screen is `FallbackHome`, an empty activity of Settings; there is no lock screen, and an application fills the whole display, without bars.
But the gain is modest. The memory used by the processes was between 1,058 and 1,071 MB in three boots with the interface, and 990 MB in one boot without it; all the services are still
there, and `system_server` remains the largest process. `pm disable` is also only a simulation. SystemUI is *persistent*, and `startPersistentApps()` does not look at this state: an empty process of
43 MB still starts, which would not exist if the package were not in the image.

::: tip
The delay before the reboot is necessary. `PackageManagerService` writes the state of the packages ten seconds after a change (`WRITE_SETTINGS_DELAY`), and an immediate `adb reboot` loses it without a message.
:::

**No panel.** The framework cannot start without a display. `DisplayManagerService` waits ten seconds for the default one, then throws an exception that stops
`system_server`, and the framework restarts in a loop:

```
Timeout waiting for default display to be initialized.
```

The answer is in the composer HAL, not in the framework. When no connector is connected, `drm_hwcomposer` creates a *null display*, with one mode named `HEADLESS-MODE`: 1024 x 768 at 60 Hz.
The framework and the applications thus have a size, a density, and a VSYNC. If a real display is connected later, it takes the place of this one.

**No framework.** `core_no_zygote.mk` sets `ro.zygote=no_zygote`, and `init` then imports a file without any service. You lose the package manager, the permissions, and all the Java API, `ConnectivityService` included: the network
is yours to configure. Microdroid is the example to read ([chapter 52](#ch-avf)). At this level, the first question is whether an embedded Linux is not the better base ([chapter 67](#ch-choosing)).

::: {.history title="From the 2014 course"}
The slides proposed two ways to have Android without a screen: `BUILD_TINY_ANDROID`, a build with only `init`, Bionic, and a few tools, and a full stack from which SurfaceFlinger, the window manager, the
wallpaper, and the input methods were removed by patches that returned false values. The first one has disappeared; `core_no_zygote.mk`, which gives an `init` configuration without Zygote, is its nearest
successor. The second one is not necessary any more: the composer provides a display that does not exist, and the framework runs unmodified above it.
:::

## Language, time, first values {#sec-custom-defaults}

- **Language.** `PRODUCT_LOCALES := fr_FR en_US` selects the translations that the image contains; the first one becomes `ro.product.locale`. The user's choice is in
  `persist.sys.locale`, and wins. A shorter list makes all the APKs of the system smaller.
- **[Time zone]{.idx key="time zone!default"}.** `persist.sys.timezone` in the properties of the product gives the first value; the detection by the
  telephone network or the position changes it afterward (`cmd time_zone_detector`). `cmd alarm set-timezone Europe/Paris` for tests. A device without a battery-powered clock starts at the date of its build ([chapter 35](#ch-power)).
- **Settings.** The overlay of `SettingsProvider` (`def_screen_off_timeout`, `def_bluetooth_on`, `def_wifi_on`, `def_volume...`), as in the example. They are read
  once, at the creation of the user: a later update cannot change them this way.
- **Sounds.** `ro.config.ringtone`, `ro.config.notification_sound`, `ro.config.alarm_alert`: names of files in `/product/media/audio`.

A `persist.` property in a `build.prop` file is only a first value: once written in `/data/property`, the
stored one wins. The same distinction, first value or permanent rule, exists for each mechanism of this chapter, and it is the question to ask before each change: *what happens on the devices that are already
in the field?*

| Mechanism | On a device that receives the update |
|:---------------------------------------------|:--------------------------------------------------------|
| static overlay, `ro.` property, feature | the new value applies |
| `persist.` property, default setting | the old value remains |
| default permission | granted if the user has never decided |
| new preinstalled application | installed, stopped |
| removed application | its data are deleted |

: First value or permanent rule {#tbl-custom-update}

## Giving an API to others {#sec-custom-api}

When other companies write applications for the product, they need the classes of [chapter 37](#ch-new-service) without your sources. `java_sdk_library` builds, from one module, the implementation for
the device, the *[stubs]{.idx key="API!stubs"}* against which they compile, and the text file of the API that the build protects. The stubs go in an SDK add-on, or, more simply today, in an `.aar` or `.jar` file published in a Maven repository with a
`<uses-library>` line to copy. The device gets the library, and an application installed on another product
can test its absence. [Chapter 16](#ch-sdk) builds both forms.

::: exercises
1. Run `./check-product.sh --keep` in `examples/31-product`, then list the enabled overlays of the target `android`. Which partition does each one come from?
2. Make an overlay that gives SystemUI another height of the status bar. Is the name of the dimension in the framework or in SystemUI? Install it as a mutable overlay, and observe
   which processes receive a configuration change.
3. Remove the line of `OpalDemo` in the allowlist of `examples/30-system-service`, and boot. Find the message, and return to a working device without erasing it.
4. Draw a boot animation of your own at 720x1348, then at half this size. Compare the size of the archive, the `BootAnimation` lines of the log, and the number of images really
   displayed per second (Perfetto).
5. In the kiosk, allow the notifications and Home (`LOCK_TASK_FEATURE_HOME`, `..._NOTIFICATIONS`). What can a user reach now? Add the policy that closes this way.
6. The kiosk application crashes at each start, because of a corrupted file. Describe what the user sees, minute by minute (look for "crash loop" in [chapter
   24](#ch-am) and rescue party in [chapter 53](#ch-updates)), and what you add so that the device repairs itself.
7. Choose ten services of `system_server` that your product does not use, find the condition of each one in `SystemServer.java`, remove them with an overlay and a permissions file, and
   measure the memory and the boot time. Was it worth it?
:::
