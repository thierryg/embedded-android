# Products and Devices {#ch-products}

The modules of [chapter 11](#ch-androidbp) are bricks. A *product* is the list of the bricks that enter an image, with the
settings of the board that receives it. This chapter creates one: `opal`, a tablet with a LED controller, on
a fictional 64-bit Arm board. It follows the makefiles from the name that you give to `lunch` to
the partitions, then shows how a product changes the behavior of Android without changing its code, with
properties and resource overlays.

Everything is in `examples/08-products`. No board and no complete tree exist for it, but the first stage of a build,
the product configuration, only needs makefiles. The script `check/config.sh` therefore runs the real one, the
program `ckati` on the makefiles of Android 17 QPR2, in less than a second. The values, errors, and
inheritance trees printed in this chapter come from it.

## From a name to a configuration {#sec-products-config}

Four words are easily confused. A [product]{.idx key="product!definition"} is what is sold: a set of software for a device.
Several products can share a [device]{.idx key="device!in the build system"}, for example one for each market. A device is a
board with its partitions and its kernel. The device belongs to a *platform*, the family of the processor. These names are
the values of variables, and the names of directories:

| Level | Variable | Defined in | Example |
|---|---|---|---|
| product | `PRODUCT_NAME` | `device/example/opal/aosp_opal.mk` | `aosp_opal` |
| device | `PRODUCT_DEVICE`, then `TARGET_DEVICE` | the same file; selects `device/example/opal/BoardConfig.mk` | `opal` |
| platform | `TARGET_BOARD_PLATFORM` | `BoardConfig.mk` | `opal`; often a family of SoCs |
| architecture | `TARGET_ARCH`, `TARGET_CPU_VARIANT` | `BoardConfig.mk` | `arm64`, `cortex-a55` |

: The levels of a target {#tbl-products-levels}

![What is read, and when, during the product configuration](figures/ch08-config.pdf){#fig-products-config width=70%}

The build system searches `device/`, `vendor/`, and `product/` for files named
[`AndroidProducts.mk`]{.idx key="AndroidProducts.mk"}. They only announce names:

```{.makefile include="08-products/aosp/device/example/opal/AndroidProducts.mk"}
```

After `lunch aosp_opal cp4a userdebug`, the makefile of the product is evaluated, and then that of the board, in this
order ([figure](#fig-products-config)). When `BoardConfig.mk` is read, the `PRODUCT_*` variables
can be tested but no longer changed. The results go into one JSON file, `out/soong/soong.aosp_opal.variables`, which is all
that Soong knows of the product. Open this file first when a value is not the expected one.

Print the variables without building anything:

```console
$ get_build_var TARGET_DEVICE                   # in a tree, after lunch
opal
$ check/config.sh aosp_opal TARGET_DEVICE BUILD_ID PRODUCT_MODEL     # in our example
TARGET_DEVICE='opal'
BUILD_ID='CP4A.261205.010'
PRODUCT_MODEL='Opal'
```

::: {.history title="From the 2014 course"}
A device was declared by a file `vendorsetup.sh` with a line `add_lunch_combo full_opal-eng`, and it inherited from
`full_base.mk`, one large list for the whole system. Today `COMMON_LUNCH_CHOICES` is only documentation for the menu: `lunch`
accepts any product that an `AndroidProducts.mk` declares, and a product inherits one makefile for each partition.
:::

## The product makefile {#sec-products-makefile}

A product is mostly inherited. With [`inherit-product`]{.idx key="inherit-product"}, a makefile takes the values of another
one, which is a better idea than copying it: the generic files change at every release.

```{.makefile include="08-products/aosp/device/example/opal/aosp_opal.mk" snippet="layers"}
```

Each block fills one partition, and the first three are the same for every phone or tablet. Because `/system` is then
identical to that of a *generic system image* (GSI), the device can be tested with a GSI, and its system
partition can be updated without the board. The structure of `opal` is that of the [next figure](#fig-products-layers):
only the yellow files are ours.

![The makefiles of `opal`, and the partitions that they fill](figures/ch08-layers.pdf){#fig-products-layers width=66%}

The result can be printed as a tree. Of 32 makefiles, 29 are generic:

```console
$ check/config.sh --makefiles aosp_opal
device/example/opal/aosp_opal.mk
    build/make/target/product/core_64_bit_only.mk
    build/make/target/product/generic_system.mk
        build/make/target/product/handheld_system.mk
            build/make/target/product/media_system.mk
                build/make/target/product/base_system.mk
...
    device/example/opal/device.mk
        build/make/target/product/virtual_ab_ota/vabc_features.mk
        build/make/target/product/generic_ramdisk.mk
...
    device/example/opal/opal.mk
```

### Rules of inheritance

There are two kinds of `PRODUCT_*` variables. For a **single value**, such as `PRODUCT_MODEL`, the value of the inheriting file wins,
and among the inherited files, the first one. A **list**, such as `PRODUCT_PACKAGES`, is the sum of all of them.

This second rule has a consequence that is not obvious. `PRODUCT_LOCALES` is a list, and its first element is the
default language of the device. Writing `PRODUCT_LOCALES := fr_FR` at the end of a product does not reduce the languages
to one: it adds a second `fr_FR` after the 86 languages of the generic files, and the device still starts in English. To
choose the default language, set the variable *before* the first `inherit-product`. An inherited element cannot be
removed, neither here nor in `PRODUCT_PACKAGES`. If you want fewer packages, inherit from a smaller makefile, or let one of your modules
declare `overrides: ["Name"]`, which replaces an application by yours.

The identity comes last. The user sees it in the settings, applications receive it in
`android.os.Build`, and it enters the *fingerprint* of the build, so choose it once and for all:

```{.makefile include="08-products/aosp/device/example/opal/aosp_opal.mk" snippet="identity"}
```

### What makes it an Opal

Our own additions are in a separate file, which does not know the board:

```{.makefile include="08-products/aosp/device/example/opal/opal.mk"}
```

This separation gives a second product for ten lines. It is the same tablet on the virtual device Cuttlefish, and most of the
team works on it months before the first board arrives:

```{.makefile include="08-products/aosp/device/example/opal/aosp_cf_opal.mk"}
```

The [table](#tbl-products-vars) lists the variables that most products use.

| Variable | Content |
|---|---|
| `PRODUCT_PACKAGES`, `_DEBUG`, `_ENG` | modules to install: always; in `userdebug` and `eng`; in `eng` |
| `PRODUCT_COPY_FILES` | `source:destination`; for text files without a module. ELF files and APKs are refused |
| `PRODUCT_SYSTEM_PROPERTIES`, `_SYSTEM_EXT_`, `_PRODUCT_`, `_VENDOR_`, `_ODM_` | properties, for the `build.prop` of each partition |
| `PRODUCT_SHIPPING_API_LEVEL` | API level of the first release sold with this device; never changes |
| `PRODUCT_CHARACTERISTICS` | `tablet`, `watch`, `tv`, `automotive`...; chooses variants of resources |
| `PRODUCT_SOONG_NAMESPACES` | namespaces of modules that this product may use |
| `PRODUCT_DEFAULT_DEV_CERTIFICATE` | key that signs the applications that do not name one |
| `PRODUCT_OTA_PUBLIC_KEYS` | certificates accepted for updates |
| `PRODUCT_RELEASE_CONFIG_MAPS` | directories with values of the release flags; `device/*/*/release/` is found alone |
| `PRODUCT_HOST_PACKAGES` | tools for the build machine that the product needs |

: Main variables of a product {#tbl-products-vars}

::: warning
A name in `PRODUCT_PACKAGES` that no module has is ignored in silence, and the program is simply absent from the
device. `$(call enforce-product-packages-exist,)`, used above, turns this into an error. The check is made by the
Make part of the build; a product in Soong-only mode does not have it.
:::

The base makefiles also protect themselves. `generic_system.mk` calls [`require-artifacts-in-path`]{.idx key="artifact path
requirements"}: a product that inherits it and installs a file of its own in `/system` gets an error, or
only for unlisted files with `relaxed`. The message is good advice. Your files belong in `/system_ext`, `/product`, or
`/vendor`.

## Properties of the product {#sec-products-props}

Many decisions do not need code, because a program already reads a [system property]{.idx key="property!of a product"}
([chapter 19](#ch-initrc)). Each partition has its own `build.prop`, and its own variable in the makefiles. The rules that the
build applies:

- `name=value` is an assignment. Two different assignments of the same name in one partition stop the build.
- `name?=value` is a default. It gives way to an assignment, and to a later default.
- A vendor property must have a name reserved for vendors, `ro.vendor.*`, `persist.vendor.*`, or `vendor.*`, or one that is
  declared for its use in the SELinux policy.

The product configuration of `opal` shows both forms side by side. A generic makefile gives a default, another one the value for 64-bit
devices:

```console
$ check/config.sh aosp_opal PRODUCT_VENDOR_PROPERTIES
PRODUCT_VENDOR_PROPERTIES='ro.zygote=zygote64 dalvik.vm.dex2oat64.enabled=true ...
ro.recovery.usb.vid?=18D1 ... ro.zygote?=zygote32 ...'
```

On a running device, `getprop -Z NAME` gives the SELinux type of a property, and `grep NAME /*/build.prop
/*/etc/build.prop` finds the partition that sets it.

## The board {#sec-products-board}

[`BoardConfig.mk`]{.idx key="BoardConfig.mk"} answers three questions: for which processor to compile, how to assemble the images, and how
to sign them. The processor first:

```{.makefile include="08-products/aosp/device/example/opal/BoardConfig.mk" snippet="arch"}
```

The variant of the architecture allows instructions, and that of the processor orders them. An image built for
`armv8-2a` does not start on an `armv8-a` core. For a phone that must run 32-bit applications too, the four `TARGET_2ND_*`
variables describe the second architecture; new Arm cores no longer execute it, and AOSP has `64bitonly` products for this reason.

The kernel is not compiled by this build. It is a file, copied:

```{.makefile include="08-products/aosp/device/example/opal/BoardConfig.mk" snippet="kernel"}
```

The separation is that of the *generic kernel image*. `boot.img` contains the kernel of Google and nothing else. All that is
specific to the board, the device tree, the modules needed to reach the storage, and the command line, goes into
`vendor_boot.img`. [Chapter 56](#ch-kernel) explains where these files come from, and
[chapter 13](#ch-images) takes the images apart. The value of `androidboot.hardware` deserves attention: it becomes `ro.hardware`, and
with it `init` finds `fstab.opal` and `init.opal.rc`.

Then come the partitions. Those of a fixed size must agree with the partition table that the bootloader knows:

```{.makefile include="08-products/aosp/device/example/opal/BoardConfig.mk" snippet="partitions"}
```

[`super`]{.idx key="super partition!configuration"} is different: it is a pool, in which the read-only partitions have the size of their content. With
Virtual A/B, a second copy of the partitions does not need a second space, since the update is written as a compressed snapshot
([chapter 53](#ch-updates)); `super` can therefore be about as large as one set of partitions, with a margin for the updates of the
next years. This margin cannot be corrected after the sale. To estimate it, compare the sizes of two successive releases
of a similar product.

The end of the file chooses the file systems, the signatures, and the content of an update:

```{.makefile include="08-products/aosp/device/example/opal/BoardConfig.mk" snippet="avb"}
```

```{.makefile include="08-products/aosp/device/example/opal/BoardConfig.mk" snippet="ota"}
```

The keys above are public. They are in AOSP, so an image signed with them can be produced by anyone. A script of the
release process signs the final images again with the keys of the company ([chapter 51](#ch-keys)).

Mistakes in a board file are found at different moments, the later the more expensive.
We introduced some on purpose:

| Mistake | Found by | Message |
|---|---|---|
| unknown `PRODUCT_DEVICE` | product configuration, 1 s | `No config file found for TARGET_DEVICE opla` |
| a group of `super` without a size | product configuration | `BOARD_OPAL_DYNAMIC_SIZE must not be empty` |
| a variant that does not exist | product configuration | `invalid variant in COMMON_LUNCH_CHOICES` |
| `TARGET_ARCH := arm65` | product configuration | `TARGET_linux-arm65.mk: No such file or directory` |
| an obsolete variable, a misspelled one | nobody, or a warning | the value is ignored |
| `super` smaller than its groups | `check-all-partition-sizes`, at the end | sum of sizes greater than the block device |
| wrong address in `androidboot.boot_devices` | the first boot | `init` waits for `/dev/block/by-name/...`, then restarts |

: Where a mistake in the board files is found {#tbl-products-mistakes}

## The files of the board {#sec-products-files}

The makefile of the vendor side installs what the first processes need:

```{.makefile include="08-products/aosp/device/example/opal/device.mk" snippet="core"}
```

```{.makefile include="08-products/aosp/device/example/opal/device.mk" snippet="files"}
```

The [fstab]{.idx key="fstab"} is the most important of these files. Each line has five columns; the last one
is specific to Android:

```{.txt include="08-products/aosp/device/example/opal/config/fstab.opal"}
```

- `first_stage_mount` entries are mounted before `/system` exists, by the first stage of `init`, from the copy of the
  table that is in the vendor ramdisk. `logical` means a partition inside `super`.
- `slotselect` adds the suffix of the active slot, `_a` or `_b`.
- `avb=vbmeta_system` names the signature that protects the partition: without it there is no verification.
- `latemount` waits until the services that manage the encryption keys are ready. `/data` is encrypted by file, with
  metadata encrypted by the key in `/metadata`.
- `checkpoint=fs` lets an update cancel the changes of `/data` when the new system does not start.
- `voldmanaged` leaves a removable card to `vold`.

The other files, `init.opal.rc` and `ueventd.rc`, contain what is true for this board only: directories, owners of device nodes, the
name of the USB controller. The services are in the `.rc` files of their own modules. For the HALs, a board begins with the example
implementations of AOSP, and replaces them one by one:

```{.makefile include="08-products/aosp/device/example/opal/device.mk" snippet="hals"}
```

[Chapter 60](#ch-porting) uses this list as a plan for the bring-up of a real board.

## Resource overlays {#sec-products-overlays}

The framework and the applications read thousands of settings from their resources: is there a notification LED, how many
lines has the quick settings panel, which theme is the default. A product must change them without editing
`frameworks/base`, otherwise each new Android version becomes a merge. There are two mechanisms. This section explains how they
work; [chapter 38](#ch-customizing) says which values are worth changing.

A **build-time overlay** is a directory with the structure of the tree. The files in
`device/example/opal/overlay_static/frameworks/base/core/res/res/values/` are merged into the resources when
they are compiled, if `DEVICE_PACKAGE_OVERLAYS` names `device/example/opal/overlay_static`.

A [runtime resource overlay]{.idx key="runtime resource overlay (RRO)"} (RRO) is a separate package without code, whose resources replace
those of its target when an application is loaded. It lives in another partition than its target, which makes it compatible with
a generic `/system`. For this reason, a product with `PRODUCT_ENFORCE_RRO_TARGETS := *`, such as all those that inherit
`generic_system.mk`, converts build-time overlays into RROs automatically: they are the packages named
`..._auto_generated_rro_vendor.apk` on the running device.

```console
$ adb shell ls /vendor/overlay
CuttlefishTetheringOverlay.apk
CuttlefishWifiOverlay.apk
Settings__aosp_cf_x86_64_only_phone__auto_generated_rro_vendor.apk
...
```

The overlay of the framework for `opal` is this module, with two values that have the names used in
`frameworks/base/core/res/res/values/config.xml`:

```{.txt include="08-products/aosp/device/example/opal/overlay/Android.bp"}
```

```{.xml include="08-products/aosp/device/example/opal/overlay/res/values/config.xml"}
```

### Which resources, and by whom

An application states which of its resources may be replaced. This contract has a name, the
[`<overlayable>`]{.idx key="overlayable (resource)"} element, and gives each group of resources a policy:

```{.xml include="08-products/rro/panel/res/values/overlayable.xml"}
```

The policies are `public`, `system`, `vendor`, `product`, `odm`, `oem` (the partition of the overlay), `signature` (the key of the target),
`config_signature`, and `actor`. An overlay is a package with an `<overlay>` element:

```{.xml include="08-products/rro/garnet/AndroidManifest.xml"}
```

Our overlay defines four resources: two are public, one asks for a system partition, one is not overlayable. We install both
packages and enable it on the running device:

```console
$ adb install panel.apk && adb install garnet.apk
$ adb shell cmd overlay list org.example.opal.panel
[ ] org.example.opal.panel.garnet
$ adb shell cmd overlay enable --user 0 org.example.opal.panel.garnet
$ adb shell cmd overlay lookup org.example.opal.panel org.example.opal.panel:color/default_led
#ffaa0022
```

| Resource | Policy | Application | Overlay | Read on the device |
|---|---|---|---|---|
| `string/title` | `public` | Opal | Garnet | **Garnet** |
| `color/default_led` | `public` | `#00aa55` | `#aa0022` | **`#aa0022`** |
| `integer/led_count` | `product|vendor` | 1 | 12 | 1 |
| `string/server` | not overlayable | `opal.example.org` | `attack.example.org` | `opal.example.org` |

: Result of the overlay `garnet` on the running device {#tbl-products-rro}

The mapping between the identifiers of both packages is computed once, by `idmap2d`, and saved in
`/data/resource-cache`. It also records why a resource was refused, which is the first thing to read when an overlay has no effect:

```console
$ adb shell cmd overlay dump org.example.opal.panel.garnet
...
W overlay '.../base.apk' is not allowed to overlay resource 'string/server' in target: target
  resource has no overlayable declaration
Mapping:
    0x7f010000 -> 0x7f010000 (color/default_led -> color/default_led)
    0x7f030001 -> 0x7f030001 (string/title -> string/title)
```

An overlay in a system partition is disabled at the first boot, and can be changed, unless a configuration says otherwise. The old attribute
`android:isStatic="true"` still makes it permanent. The recommended form is one file per partition,
`/product/overlay/config/config.xml`:

```xml
<config>
    <overlay package="org.example.opal.framework.overlay" enabled="true" mutable="false" />
</config>
```

When several overlays replace the same resource, the last partition of the list printed by `cmd overlay partition-order` wins:
`system, vendor, odm, oem, product, system_ext`.

::: tip
With a `userdebug` build and root, a value can be tried without any package: `cmd overlay fabricate --target
android --name Try android:color/lighter_gray 0x1c 0xffeeeeee`, then `cmd overlay enable com.android.shell:Try`. There is no
command to delete a fabricated overlay, only to disable it: use this on a device that you will erase.
:::

## A new product, step by step {#sec-products-new}

1. **Begin on Cuttlefish.** Create `AndroidProducts.mk`, the product for Cuttlefish, and the shared `opal.mk`. The team has
   a device that starts on the first day.
2. **Create the board files** from those of the nearest device: `device/google/cuttlefish` for the current structure, and the tree of the
   chip vendor for the values. Read each line that you copy, and delete what you cannot explain.
3. **Check the configuration** with `get_build_var` and `m nothing`: a minute each time, instead of an hour.
4. **Build one image at a time**, `m vendorbootimage`, `m vendorimage`, and look inside ([chapter 13](#ch-images)).
5. **Start the board to a shell** with the serial console: kernel, first stage of `init`, then `adbd` ([chapter 60](#ch-porting)).
6. **Keep the differences visible.** All your changes should be in `device/example` and `vendor/example`. Each project of AOSP that you
   modify costs you at every upgrade ([chapter 9](#ch-source)).

A product for sale to application developers can also publish its own libraries as an SDK add-on or as a
system image for the emulator; [chapter 16](#ch-sdk) explains how an SDK is generated.

::: {.history title="From the 2014 course"}
The course declared SDK add-ons with `PRODUCT_SDK_ADDON_NAME` and its companions, and `make sdk_addon`. The variables still exist in
Android 17. In practice a `java_sdk_library`, whose stubs are given to the developers as a `.jar` or a Maven artifact, has
replaced them.
:::

::: exercises
1. Run `check/config.sh aosp_opal PRODUCT_LOCALES`, then move the line `PRODUCT_LOCALES` to the end of `aosp_opal.mk` and run it
   again. What is the default language if the line is `PRODUCT_LOCALES := fr_FR`?
2. Compare the numbers of packages of `aosp_opal` for `VARIANT=user` and `VARIANT=eng`, with `PRODUCT_PACKAGES`,
   `PRODUCT_PACKAGES_DEBUG`, and `PRODUCT_PACKAGES_ENG`. Is the variable different, or its use?
3. Create a product `aosp_opal_kids`: the same device, another model name, a `Garnet` theme enabled by default, and one application less.
   Which files do you need?
4. Move `integer/led_count` of `rro/panel` to the policy `signature`. Does the overlay now replace it? Why?
5. Find on a real phone the overlays that target `android` (`cmd overlay list android`). Which partition do they come from?
6. The read-only partitions of the first release take 3.4 GiB and grow by 6% each year. Calculate `BOARD_SUPER_PARTITION_SIZE`
   for five years of updates, and explain what happens if you are wrong.
7. A colleague copies a prebuilt library with `PRODUCT_COPY_FILES += vendor/x/liby.so:$(TARGET_COPY_OUT_VENDOR)/lib64/liby.so`. What does the build
   answer, and what is the correct solution?
:::
