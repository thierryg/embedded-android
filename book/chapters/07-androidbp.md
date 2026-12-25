# Describing Modules: Android.bp {#ch-androidbp}

Whatever you add to Android, a daemon, a library, an application, a configuration file, must be
known to the build system. This chapter is a cookbook for `Android.bp`: the few rules of the language, then
one small and correct model for each kind of module, how to depend on the product, how to convert old
makefiles, and how to read the errors.

All models come from one fictional project, `opal`, in `examples/07-androidbp`: a LED controller
with a daemon, a client application, and what goes between them. They were not built in a complete tree. They
were *analyzed by Soong itself*: the script `check/run.sh` compiles the Go code of the build system and gives it
these files, with the rest of the platform replaced by empty modules. The types, properties, variants, and
installation paths shown here are therefore those of Android 17 QPR2.

![Modules of the project, their dependencies, and their partitions](figures/ch07-opal.pdf){#fig-bp-opal width=82%}

## The language {#sec-bp-language}

An `Android.bp` file is a list of modules. A module has a type and properties, and that is all: no command,
no loop, no condition on the environment. The format, defined by *Blueprint*, resembles JSON with
comments, and without quotes around the names of the properties.

```{.txt include="07-androidbp/aosp/vendor/example/opal/native/Android.bp" snippet="library"}
```

What must be known of the language fits in a few rules:

- **Values** have a fixed type: string, integer, Boolean, list, or a map of properties `{ }`. Lists and strings can be
  joined with `+`.
- **Names** of modules are global to the tree. A [namespace]{.idx key="Soong!namespace"}, declared by
  `soong_namespace {}` at the top of a file, allows the same name twice in projects that never go together, such
  as two device directories; the product lists the namespaces that it uses in `PRODUCT_SOONG_NAMESPACES`.
- **Paths** are relative to the directory of the file and cannot leave it. To use a file of another
  directory, that directory must offer it, in a `filegroup` or an exported header directory.
- **References.** Where a path is expected, `":name"` means the output of the module `name`, and
  `":name{.tag}"` one of its other outputs. `"//device/example/opal:name"` adds the directory of the
  module.
- **Variables** (`common_flags = ["-Wall"]`) are visible in the file and in the files of the subdirectories.
- **Defaults.** Most families have a type `*_defaults`. Properties of the defaults are added to those of
  the module: lists are joined, and for simple values the module wins.

Properties can depend on the target. The maps `arch`, `target`, `multilib`, and `codename` select values during
the analysis: `arch: { arm64: { ... } }`, `target: { vendor: { ... }, host: { ... } }`.

### Who may use a module

The first file of the project contains no module to build, only a [package]{.idx key="Soong!package"}:

```{.txt include="07-androidbp/aosp/vendor/example/opal/Android.bp"}
```

[Visibility]{.idx key="Soong!visibility"} is checked for each dependency. `//visibility:public` opens a module to the whole
tree, `//visibility:private` closes it to its own file, `:__subpackages__` opens it to the project. It is worth
setting a narrow default at the beginning: opening a module later is one line, closing one that ten teams
use is a project. The license is not decoration either: the build collects the licenses of everything
that enters an image and writes the notice file of the device, and an audit can ask for the list.

### One module, many variants {#sec-bp-variants}

![Variants of `libopal`, with the names that Soong gives them](figures/ch07-variants.pdf){#fig-bp-variants width=84%}

One declaration gives several results. In the analysis of our project, `libopal` exists for three targets: the build
machine, the 64-bit and the 32-bit vendor image; then as a static or shared library, and once more for the APEX that
contains it ([figure](#fig-bp-variants)). A user never names a variant. It receives the one that has the same
architecture and image as itself, and the kind of link that it asked for with `static_libs` or
`shared_libs`. When no such variant exists, the analysis stops. Earlier releases created all
combinations; the development configuration `trunk_staging` now creates only those that are used.

The properties of the [table](#tbl-bp-partition) decide the image, and thus the partition.

| Property | Installed in | The module may link with |
|---|---|---|
| none | `/system` | everything of the platform |
| `system_ext_specific: true` | `/system_ext` | everything of the platform |
| `product_specific: true` | `/product` | modules of `product`, or marked `product_available`; the stable libraries |
| `soc_specific: true`, or `vendor: true` | `/vendor` | modules of `vendor`, or marked `vendor_available`; LLNDK; stable AIDL |
| `device_specific: true` | `/odm` | as `vendor` |
| `recovery: true` | ramdisk of the recovery | modules marked `recovery_available` |

: Properties that choose the partition {#tbl-bp-partition}

A module marked `*_available` has one variant for each side. The border between `/system` and
`/vendor` is the one of Treble ([chapter 26](#ch-hal)): a vendor module can only use a system library if this
library promises to stay compatible, which is the case of `libbinder_ndk` or `liblog`, and not of `libbinder`.

## Native code {#sec-bp-native}

The daemon of the project shows the properties that most services need:

```{.txt include="07-androidbp/aosp/vendor/example/opal/native/Android.bp" snippet="binary"}
```

`init_rc` and `vintf_fragment_modules` install the files that make the daemon a service: the first is read
by `init` ([chapter 19](#ch-initrc)), the second is merged into the manifest of the HALs
([chapter 26](#ch-hal)). They belong to the module, so a product that does not install the daemon does not
have them either. This replaces the copies in a product makefile. The word
[required]{.idx key="required (Soong)"} creates a dependency of installation without a dependency of build.

Tests are modules like the others:

```{.txt include="07-androidbp/aosp/vendor/example/opal/native/Android.bp" snippet="test"}
```

Soong writes the configuration of the test by itself. `atest libopal_test` builds it, copies it to the device, runs it,
and reports ([chapter 64](#ch-testing)). For parsers of untrusted data, a `cc_fuzz` module is a second test
of ten lines.

A library that comes as a binary, from a chip vendor for example, has its own type, with one file per
architecture:

```{.txt include="07-androidbp/aosp/vendor/example/opal/native/Android.bp" snippet="prebuilt"}
```

The build checks that the undefined symbols of the file are in the listed `shared_libs`. This check is why ELF files
are refused in `PRODUCT_COPY_FILES`: a copied file has no dependencies, and the error would
appear at run time.

### Rust

[Rust modules]{.idx key="Rust!modules"} look the same, with three differences. The name of a library must be `lib` followed by the
name of the crate; `srcs` contains only the root of the crate; and dependencies on other crates are in
`rustlibs`, those on C libraries in `shared_libs`. `Cargo.toml` files are not read: the crates of the
tree, in `external/rust`, have been converted to `Android.bp`.

```{.txt include="07-androidbp/aosp/vendor/example/opal/rust/Android.bp" snippet="rust"}
```

`rust_ffi_shared` builds a Rust library that C code can call, `rust_bindgen` generates the Rust view of a C
header, `rust_protobuf` that of a protocol buffer.

## Java, Kotlin, and applications {#sec-bp-java}

The property that matters most in Java is [`sdk_version`]{.idx key="sdk\_version"}: the API against which the code is
compiled. `"current"` is the public API, `"system_current"` adds the system API, `"module_current"` that of the
APEX modules, `"core_platform"` is for the core libraries. Without it, and with `platform_apis: true` for
an application, the code sees the hidden classes of the framework, and is tied to this exact build. Take the
smallest one that compiles.

```{.txt include="07-androidbp/aosp/vendor/example/opal/java/Android.bp" snippet="java"}
```

The type [`java_sdk_library`]{.idx key="java\_sdk\_library"} is the richest of the tree: from this declaration, Soong creates
about ten modules, among them the implementation, the stubs that applications compile against, the
XML file that declares the library, and the checks of the API. `static_libs` copies the classes into
the user; `libs` only compiles against them, and expects them on the device.

An application brings together resources, code, a signature, and permissions:

```{.txt include="07-androidbp/aosp/vendor/example/opal/app/Android.bp" snippet="app"}
```

`certificate` accepts a name of `build/make/target/product/security` (`"platform"`, `"media"`, `"shared"`,
`"networkstack"`...) or a module. An application signed with `platform` shares the trust of
the system: use your own certificate unless a permission requires it. [`privileged: true`]{.idx
key="privileged application"} installs into `priv-app`; each privileged permission must then be in an allowlist, given here by
`privapp_allowlist`, or the device refuses to boot ([chapter 33](#ch-packages)). An overlay replaces
resources without touching the application ([chapter 12](#ch-products)):

```{.txt include="07-androidbp/aosp/vendor/example/opal/overlay/Android.bp" snippet="rro"}
```

## Interfaces, files, and packages {#sec-bp-others}

An AIDL interface is one module that gives many:

```{.txt include="07-androidbp/aosp/vendor/example/opal/aidl/Android.bp"}
```

For each version and each backend, Soong creates a library: `org.example.opal-V1-ndk`, `-V1-java`, `-V1-rust`, and the
same with `V2`, the version in development, even when nothing has changed since the last freeze. A user
always names the version. `m org.example.opal-freeze-api` copies the present state into `aidl_api/`, and a build
for a release refuses unfrozen versions. The evolution of interfaces is the subject of [chapter 25](#ch-aidl).

Files that are not compiled have simple types:

```{.txt include="07-androidbp/aosp/vendor/example/opal/etc/Android.bp" snippet="etc"}
```

[`genrule`]{.idx key="genrule"} is the escape hatch of Soong: any command, provided that it only reads `$(in)` and the declared
tools, and only writes `$(out)`. It runs in a sandbox in which other files do not exist. If the output is C++
or a header, use `cc_genrule`, which has the variants of the native world, and the properties
`generated_sources` and `generated_headers` of the user.

An [APEX]{.idx key="APEX!module"} packs programs, libraries, and files in one image that can be updated alone:

```{.txt include="07-androidbp/aosp/vendor/example/opal/apex/Android.bp" snippet="apex"}
```

The report of the analysis shows what enters it. Only the daemon and two files are listed, and the libraries follow
by themselves:

```text
apex  org.example.opal.hal  apex/org.example.opal.hal/bin/opald
apex  org.example.opal.hal  apex/org.example.opal.hal/etc/opald.apex.rc
apex  org.example.opal.hal  apex/org.example.opal.hal/etc/vintf/opald.apex.xml
apex  org.example.opal.hal  apex/org.example.opal.hal/lib64/libbase.so
apex  org.example.opal.hal  apex/org.example.opal.hal/lib64/libopal.so
...
apex  org.example.opal.hal  vendor/apex/org.example.opal.hal.apex
```

The [next table](#tbl-bp-types) lists the types that a product needs, with the model of the project to
copy. The complete list, with all properties, is written by `m soong_docs`.

| To build | Module type | Model |
|---|---|---|
| a program in C or C++; for the build machine | `cc_binary`; `cc_binary_host` | `native` |
| a library, both kinds, one kind, only headers | `cc_library`, `cc_library_shared`, `_static`, `_headers` | `native` |
| a program, a library in Rust | `rust_binary`, `rust_library`, `rust_ffi_shared` | `rust` |
| an eBPF program loaded at boot | `bpf`, `libbpf_prog` | |
| a Java library; an Android library with resources | `java_library`; `android_library` | `java` |
| a library declared to applications | `java_sdk_library` | `java` |
| a command in Java, started with `app_process` | `java_binary` | |
| an application; an existing APK; a renamed copy | `android_app`; `android_app_import`; `override_android_app` | `app` |
| an overlay of resources | `runtime_resource_overlay` | `overlay` |
| a Binder interface | `aidl_interface` | `aidl` |
| a file of `etc`; a font; a firmware; a media file | `prebuilt_etc`; `prebuilt_font`; `prebuilt_firmware`; `prebuilt_media` | `etc` |
| a script | `sh_binary` | `etc` |
| a generated file | `genrule`, `gensrcs`, `cc_genrule` | `etc` |
| a prebuilt library, jar | `cc_prebuilt_library_shared`, `java_import` | `native` |
| kernel modules | `prebuilt_kernel_modules` | |
| feature flags | `aconfig_declarations`, `*_aconfig_library` | `flags` |
| an updatable package | `apex`, `apex_key` | `apex` |
| tests | `cc_test`, `rust_test`, `java_test`, `android_test`, `sh_test`, `cc_fuzz` | `native` |
| nothing: a name for a group of modules | `phony` | |

: Module types for the needs of a product {#tbl-bp-types}

SELinux rules are not modules: the board lists directories of `.te` files, and `system/sepolicy` compiles them
([chapter 49](#ch-selinux)). The kernel is not one either ([chapter 56](#ch-kernel)).

## Depending on the product {#sec-bp-select}

Two products often need the same module with a different source file or option. Makefiles had `ifeq`. In
Soong, a property receives its value from [`select()`]{.idx key="select()"}, evaluated during the analysis [@soong-selects]:

```{.txt include="07-androidbp/aosp/vendor/example/opal/flags/Android.bp" snippet="select"}
```

A condition is one of `arch()`, `os()`, `soong_config_variable(namespace, name)`, `release_flag(name)`, and
`product_variable(name)`. Several conditions are grouped in parentheses, and tested together. The first matching line
wins; without a `default`, a value that is not listed is an error, which is often what you want. The
value can also be used in the result, with `any @ name`. Not every property accepts `select()`: its Go type must
be `Configurable`, and the error message says so when it is not.

The variable comes from the makefile of the product:

```makefile
$(call soong_config_set,opal,bus,spi)              # a string
$(call soong_config_set_bool,opal,has_dimmer,true) # a Boolean
```

Which mechanism to choose depends on *when* the choice is made:

| The choice is made | By | Mechanism |
|---|---|---|
| for each architecture | the target | `arch: { }`, `target: { }` |
| for each product, when it is built | its makefile | `select(soong_config_variable())` |
| for each release, for a feature in preparation | the release configuration | feature flag of `aconfig` |
| on the running device | the vendor, the hardware | system property, configuration file, overlay |

: Four ways to make a module depend on something {#tbl-bp-choice}

The last line deserves more use than it gets. A program that reads `ro.vendor.opal.bus` at start serves ten
products with one binary, one test, and one update.

::: {.history title="From the 2014 course"}
Modules were written in `Android.mk`: set variables that begin with `LOCAL_`, then include a makefile
such as `BUILD_EXECUTABLE`. Being a program, a makefile could do anything, including slow down the whole
tree. In Android 17, most directories of AOSP refuse `Android.mk`, several `BUILD_*` types no longer exist, and
products built in Soong-only mode accept none.
:::

## Converting Android.mk {#sec-bp-convert}

`androidmk` translates an `Android.mk` and `bpfix` corrects common patterns; both are in the tree (`m androidmk`).
This file describes an executable with a condition, an application, and a configuration file:

```{.makefile include="07-androidbp/aosp/vendor/example/opal/legacy/Android.mk"}
```

The tool does most of the work, and marks what it does not understand:

```console
$ androidmk Android.mk
cc_binary {
    name: "opal-ping",
    srcs: ["opal_ping.c"],
    cflags: [
        "-Wall",
        "-Werror",
    ] + ["-DOPAL_FAST"], // ANDROIDMK TRANSLATION ERROR: unsupported conditional
    // ifeq ($(TARGET_ARCH),arm64)
...
prebuilt_etc {
    name: "opal-legacy.conf",
    src: "opal-legacy.conf",
    relative_install_path: "opal",
    proprietary: true,
}
```

The condition on the architecture becomes `arch: { arm64: { cflags: ["-DOPAL_FAST"] } }`, by hand. Read the rest too: the
result keeps old names such as `proprietary`, today `vendor`. Then delete the `Android.mk` in the same change, because
two files that define the same module are an error. The [table](#tbl-bp-mk) gives the main equivalents; the guide of
the tree has the full list [@soong-mk2bp].

| `Android.mk` | `Android.bp` |
|---|---|
| `BUILD_EXECUTABLE`, `BUILD_SHARED_LIBRARY`, `BUILD_STATIC_LIBRARY` | `cc_binary`, `cc_library_shared`, `cc_library_static` |
| `BUILD_PACKAGE`, `BUILD_JAVA_LIBRARY`, `BUILD_STATIC_JAVA_LIBRARY` | `android_app`, `java_library` with `installable: true`, `java_library` |
| `BUILD_PREBUILT` | according to the class: `prebuilt_etc`, `android_app_import`, `cc_prebuilt_*`, `java_import` |
| `BUILD_RRO_PACKAGE`, `BUILD_NATIVE_TEST` | `runtime_resource_overlay`, `cc_test` |
| `LOCAL_MODULE`, `LOCAL_PACKAGE_NAME`; `LOCAL_SRC_FILES` | `name`; `srcs`, with globs `["src/**/*.java"]` |
| `LOCAL_C_INCLUDES`; `LOCAL_EXPORT_C_INCLUDE_DIRS` | `local_include_dirs`; `export_include_dirs` |
| `LOCAL_SHARED_LIBRARIES`, `LOCAL_STATIC_LIBRARIES`, `LOCAL_WHOLE_STATIC_LIBRARIES` | `shared_libs`, `static_libs`, `whole_static_libs` |
| `LOCAL_JAVA_LIBRARIES`, `LOCAL_STATIC_JAVA_LIBRARIES` | `libs`, `static_libs` |
| `LOCAL_REQUIRED_MODULES` | `required` |
| `LOCAL_VENDOR_MODULE`, `LOCAL_PRODUCT_MODULE`, `LOCAL_SYSTEM_EXT_MODULE` | `vendor`, `product_specific`, `system_ext_specific` |
| `LOCAL_MODULE_TAGS := optional`, `eng`, `debug` | nothing: the product lists the module, or puts it in `PRODUCT_PACKAGES_DEBUG` |
| `ifeq ($(TARGET_ARCH),...)`; `ifeq` on another variable | `arch: { }`; `select()` |
| `$(shell ...)`, `$(call ...)`, own rules | `genrule` |

: From `Android.mk` to `Android.bp` {#tbl-bp-mk}

## Errors, and tools for the files {#sec-bp-errors}

Soong stops at the analysis, before it compiles anything, and names the file and line. The first five messages of the
[next table](#tbl-bp-errors) were met while writing this project.

| Message (shortened) | Cause | Correction |
|---|---|---|
| `"x" depends on undefined module "y". Or did you mean [...]` | a misspelled name, a project that is absent from the tree, or a namespace that is not exported | correct the name, sync the project, `PRODUCT_SOONG_NAMESPACES` |
| `dependency "liblog" of "libopal" missing variant: os:linux_glibc, link:shared` | the dependency does not exist for this target | `host_supported`, `vendor_available`... in the dependency; or do not ask for this target |
| `compiles against system API, but dependency "..." is compiling against module API` | a library cannot expect more than its user | align the `sdk_version` of both |
| `cannot depend directly on java_sdk_library "x"; try depending on "x.stubs"` | users must compile against the API only | name the stubs |
| `is missing tracking files for previously released library versions` | the first version of an SDK library | `unsafe_ignore_missing_latest_api`, until a version is released |
| `unrecognized property "..."` | the property belongs to another type, or was removed | `m soong_docs` |

: Messages of the analysis and what they mean {#tbl-bp-errors}

Because the format is regular, tools can edit it. `bpfmt -w .` gives the standard layout, which reviews
expect; `bpfmt -d .` shows the differences in a pre-upload check. `bpmodify` changes one property in many
files, without damaging the comments:

```bash
bpfmt -d -s .                                                # differences, with sorted lists
bpmodify -w -m opald -property shared_libs -a libutils native/Android.bp
m nothing                                                    # analyze the tree without building
```

The experiment that verified this chapter is useful beyond it. A project with many modules
can analyze its files in two seconds on a laptop without a tree, by calling the test
fixtures of Soong as `examples/07-androidbp/check` does.

::: exercises
1. Run `examples/07-androidbp/check/run.sh --fetch`, then `check/run.sh`. In the module `opald`, write `libopa` instead
   of `libopal`. What does Soong suggest?
2. Give `opal-colors` the visibility `//visibility:private` and analyze again. Which module is refused?
3. Add a command `opal-bench` in C++, installed only in `userdebug` builds, in `/system_ext/bin`. Which part is
   in `Android.bp`, and which part is not?
4. `libopal` must be used by a program of `/system` and by the daemon of `/vendor`. Change one line. How many
   shared variants exist now, and where are they installed?
5. On your device, find with `adb shell` a file that was installed by `vintf_fragment` or `vintf_fragments`, and one by
   `init_rc`. How do you find the module that owns them in the tree?
6. Convert an `Android.mk` that you own, or that of the legacy project, with `check/run.sh androidmk`. List what you had
   to correct, and decide for each `ifeq` between `arch`, `select()`, and a system property.
7. Two teams each have a module `libdisplayconfig`, in two device directories. Compare three solutions: rename,
   namespaces, one common module.
:::
