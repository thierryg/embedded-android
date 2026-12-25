# SDK, NDK, and Public Components {#ch-sdk}

Who writes a program for your device compiles it against files that you, or Google, prepared: `android.jar` for Java and
Kotlin, a *sysroot* for C and C++. This chapter explains what these files are, how the build system extracts
them from the platform, and how to produce your own: a complete SDK, a jar that adds your API, a new NDK, or a
simple stub library for one partner. The last part is a catalog of what is public in the
Android world, with the address, the license, and the way to fetch it from a script.

The examples `10c-sdk` and `10c-ndkstub` do on your machine, without the source tree, what the build does in the tree:
they run the same extractor on a library of ours and test the result on the device.

## What an SDK is made of {#sec-sdk-content}

An application is linked with nothing from the device. It is compiled against [stubs]{.idx key="stub!SDK"}: classes with the right names and signatures, and no
code. This is a method of a stub made by the example:

```java
public static java.lang.String getProduct(java.lang.String prefix) {
    throw new RuntimeException("Stub!");
}
```

At run time, the class loader finds the real class in the device. The stub file is therefore a *contract*: what it shows may be used,
and what it hides does not exist for the compiler. The whole art of an SDK is to decide what enters this file, and
never to break it afterwards.

The SDK that developers install is a directory with several packages. Only the first two depend on the
version of the platform.

| Package | Content | Built from |
|---|---|---|
| `platforms;android-37.2` | `android.jar`, `core-for-system-modules.jar`, `optional/*.jar`, `framework.aidl`, `data/api-versions.xml`, `data/annotations.zip`, resources, templates | platform tree, `m sdk_repo` |
| `sources;android-...` | Java sources for the debugger | platform tree |
| `system-images;android-37.2;default;x86_64` | images for the emulator | platform tree, `m emu_img_zip` |
| `build-tools;37.0.0` | `aapt2`, `d8`, `apksigner`, `zipalign`, `dexdump`, `aidl` | platform tree |
| `platform-tools` | `adb`, `fastboot`, and a few file system tools | platform tree |
| `cmdline-tools;latest` | `sdkmanager`, `avdmanager`, `apkanalyzer`, `lint`, `retrace`, `android` | the tree of the Android Studio tools |
| `emulator`, `ndk;30...`, `cmake;3...` | | their own trees |

: Packages of the SDK repository {#tbl-sdk-packages}

### Surfaces {#sec-sdk-surfaces}

The framework has several publics, and each has its own contract. A [surface]{.idx key="API!surface"} is the set of methods that one of
them may call. The marks are annotations in the Java sources.

| Surface | Mark in the source | Who may use it | File | `sdk_version` in `Android.bp` |
|---|---|---|---|---|
| public | none: `public`, not `@hide` | all applications | `current.txt` | `current` |
| system | `@SystemApi` | privileged applications and applications signed by the platform | `system-current.txt` | `system_current` |
| module-lib | `@SystemApi(client = MODULE_LIBRARIES)` | Mainline modules in the process of an application, or `system_server` | `module-lib-current.txt` | `module_current` |
| system-server | `@SystemApi(client = SYSTEM_SERVER)` | `services.jar`, from classes of modules | `system-server-current.txt` | `system_server_current` |
| test | `@TestApi` | CTS | `test-current.txt` | `test_current` |
| none | `@hide` | the framework itself | none | `core_platform`, or `platform_apis: true` |

: The surfaces of the framework API {#tbl-sdk-surfaces}

```{.stack caption="The surfaces include each other; the numbers are lines of signatures of Android 17 QPR2" #fig-sdk-surfaces}
Public [green]: 108550 lines: `android.jar` of the SDK
System [blue]: + 34088 lines | on another branch, the test surface
Module-lib [yellow]: + 2778 lines
Hidden [red]: every other public method, marked `@hide`
```

A permission often protects a system API, but the surface itself protects nothing: it only informs the compiler. The real barrier for
hidden methods is in ART, which refuses the reflection and the direct calls of ordinary applications for the members of the list `blocked` ([chapter 27](#ch-art)).
The older hidden members that applications already used are in the list `unsupported`, and still answer.

### Versions: levels, minor levels, extensions {#sec-sdk-versions}

Three numbers say what a device offers, and an application tests the one that introduced the method it needs.

- **The API level**, 37 for Android 17: `Build.VERSION.SDK_INT`. It changes once a year, with changes of behavior.
- **The minor level**, 37.1, then 37.2: `Build.VERSION.SDK_INT_FULL`, 100000 times the major number plus the minor one. It adds methods with a
  quarterly release, and changes no behavior. The property is `ro.build.version.sdk_full`.
- **The [SDK extension]{.idx key="SDK!extension"}**, 24 on our device: a version of the Mainline modules, which are updated apart from the platform. An Android 14 with
  recent modules has the methods of extension 24 in these modules. `SdkExtensions.getExtensionVersion()` reads it. In each APEX,
  a file `etc/sdkinfo.pb` contains the version of the module. At boot, `derive_sdk` looks for the highest extension whose
  requirements are met by all the modules, and writes it in the properties `build.version.extensions.*`.

```text
$ adb shell getprop | grep -E 'sdk_full|extensions.(r|ad)'
[build.version.extensions.ad_services]: [24]
[build.version.extensions.r]: [24]
[ro.build.version.sdk_full]: [37.2]
```

## How the API is extracted and checked {#sec-sdk-api}

![From the Java sources to the SDK](figures/ch10c-sdk.pdf){#fig-sdk-pipeline width=92%}

One tool does everything: [metalava]{.idx key="metalava"} (`tools/metalava`). It reads Java and Kotlin sources, or class files, and
writes the interface in a text file, the *signature file*. This is the one of the example:

```{.text include="10c-sdk/api/current.txt"}
```

This text is versioned with the sources, and that is the main idea. A change of the API appears in the review
as a change of `current.txt`, and the owners of the API must approve it. Three checks protect it:

1. **The text describes the source.** Otherwise the build stops and asks for `m update-api`.
2. **The interface is compatible with the last released one**, kept in `prebuilts/sdk/LEVEL/SURFACE/api/`. Nothing may
   disappear, change type, or become more restrictive. The accepted exceptions are in the files `*-incompatibilities.txt` of the
   same place.
3. **The interface follows the API guidelines**: names, nullness annotations, no public fields, and many other rules
   (*API lint*). The old faults are listed in `lint-baseline.txt`; new ones stop the build.

Here is what the second check says when a method of the last release is no longer in our library:

```text
released.txt:5: error: Binary breaking change: Removed method
    org.example.opal.OpalInfo.getModel() [RemovedMethod]
Aborting: Found compatibility problems checking the public API
```

From the same model, metalava writes the stubs, the documentation stubs, `annotations.zip` (nullness, ranges, permissions, used by the IDE), and
`api-versions.xml`, the level at which each method appeared, which `lint` uses to say
`Call requires API level 37`. Reading the previous `android.jar` files one by one gives this history.

The commands in the tree:

| Command | Effect |
|---|---|
| `m update-api` | write all the signature files of the tree |
| `m MODULE-update-current-api` | only those of one library; much faster |
| `m checkapi` | run the checks |
| `m android_stubs_current` | the stubs of the public surface; also `android_system_stubs_current`, `android_module_lib_stubs_current`, `android_test_stubs_current` |
| `m MODULE.stubs`, `MODULE.stubs.system` | the stubs of one `java_sdk_library` |

: Targets for the API {#tbl-sdk-targets}

An API that is still behind a flag ([chapter 10](#ch-build)) is annotated with `@FlaggedApi`. The text file contains it, and the stubs of
the tree too (*everything* stubs), so that the platform can use it. The stubs that leave the tree, named
`.exportable`, contain only the APIs whose flag is enabled in the release configuration.

### A library with its own API {#sec-sdk-library}

You do not need the framework to have an SDK. The module type `java_sdk_library` gives the
same machinery to any library, and most Mainline modules use it. It is the right way to give an interface to your partners
([chapter 37](#ch-new-service) builds the service behind it):

```{.txt include="10c-sdk/aosp/Android.bp" snippet="library"}
```

It produces the library, `org.example.opal.jar` in `/product/framework`; its declaration in
`/product/etc/permissions/org.example.opal.xml`; the stubs `org.example.opal.stubs`, against which the users compile; the signature files in `api/`. For
the first version, the command `build/soong/scripts/gen-java-current-api-files.sh` creates the empty files, then `m
org.example.opal-update-current-api` fills them. An application declares `<uses-library
android:name="org.example.opal"/>`; without this line, or on a device without the library, it dies with
`NoClassDefFoundError`.

Do not add your methods to the packages `android.*`, `androidx.*`, `com.android.*`, or `java.*`. Section 3.6 of the compatibility definition
forbids it for a device that wants to be called Android compatible, for public, system, and test APIs alike. A package of your own, in
your own name space, is allowed.

## Building your SDK {#sec-sdk-build}

What do your partners need? The answer decides how much you build.

| What you deliver | How | When |
|---|---|---|
| A jar of stubs, 2 KB for our example | `m org.example.opal.stubs` | they use only your library, next to the official SDK. The best choice in most cases |
| The same, installed by the SDK manager | an add-on, [below](#sec-sdk-addon) | many developers, several versions |
| `android.jar` with system APIs | `m android_system_stubs_current` | privileged applications written outside of the tree |
| A whole platform package | `m sdk_repo` | a fork with changes in the framework itself |
| Everything in one archive | `m sdk` | a closed network; continuous integration |
| Images for the emulator | `lunch sdk_phone64_x86_64-...`, `m emu_img_zip` | the partners have no hardware |

: Several ways to deliver an API {#tbl-sdk-ways}

### The complete SDK {#sec-sdk-full}

```bash
source build/envsetup.sh
m update-api                         # only if you changed the API on purpose
lunch sdk                            # a product of its own: build/make/target/product/sdk.mk
m sdk                                # the archive of everything
m sdk_repo dist                      # the packages of the repository, copied to out/dist
```

`sdk` is a goal that refuses company: only `sdk_repo` and `dist` may be on the same command line, because it changes the list of what is
built. The result is `out/host/linux-x86/sdk/sdk/android-sdk_linux-x86.zip`, for Linux only. A file `development/build/sdk.atree` describes
its content, line by line, and `PRODUCT_SDK_ATREE_FILES` adds yours. The module `android_sdk_repo_host` of Soong (`development/build/Android.bp`) makes the
packages `sdk-repo-linux-platforms.zip`, `sdk-repo-linux-build-tools.zip`, `sdk-repo-linux-platform-tools.zip`,
`sdk-repo-linux-sources.zip`, and others. We could not run these builds here: they need the complete tree, and
hours on a workstation; the names come from the makefiles of this release.

To install the platform package by hand, unpack it in `platforms/android-NAME` of an existing SDK. Give it a name and
a level that the official ones do not have. When the level of your tree is still in development, the name is its code name, and
applications set `compileSdkPreview` to it instead of `compileSdk`.

### An add-on, in a repository of your own {#sec-sdk-addon}

The [SDK manager]{.idx key="SDK!manager and repositories"} installs what an XML index describes. Its format has a type for our case, the *add-on*:
libraries that come on top of a platform. The example `10c-sdk` writes this index, with the size and the checksum of the archive:

```{.bash include="10c-sdk/mkaddon.sh" snippet="index"}
```

Put the two files on any web server, and name the index in the configuration of each workstation:

```{.bash include="10c-sdk/test/sdkmanager.sh" snippet="cfg"}
```

The official tool then treats the package like the others. This is its real output, from a server on `localhost`:

```text
$ sdkmanager --no_https --list
  Path                          | Version | Description
  add-ons;addon-opal-example-37 | 1       | Opal add-on for Android 37
$ sdkmanager --no_https 'add-ons;addon-opal-example-37'
$ find $ANDROID_HOME/add-ons -name '*.jar'
add-ons/addon-opal-example-37/libs/opal-stubs.jar
```

`--no_https` is for this test only: serve yours with HTTPS. Two limits must be known. Sources added by a user may contain add-ons and system images, but
not a platform: an index with the type of `platforms;android-37` is refused as an unexpected element. And `sdkmanager` itself is
deprecated since version 23 of the command-line tools, in favor of `android sdk install`; we did not test this file with the new tool. For applications
built with Gradle, a Maven repository is simpler and will last longer: publish `opal-stubs.jar` as `org.example:opal`, and use it as `compileOnly`, so that the
stubs do not enter the APK.

::: {.history title="From the 2014 course"}
The course built an SDK with `lunch sdk-eng` and `make sdk`, and an add-on from the sample of
`device/sample`, with the goal `sdk_addon`. The first still works, without `-eng`. The second is gone: the goal `sdk_addon` is still declared in
`build/make/core/main.mk`, and `device/sample/README.txt` still describes it, but its rules (`core/tasks/sdk-addon.mk`) are no longer in the
tags of Android 17. Only the format of the packages survives, and a script of fifty lines replaces the goal.
Eclipse is replaced by Android Studio, and by any editor that speaks to Gradle.
:::

### Module SDKs {#sec-sdk-modules}

A third thing is called SDK. The Mainline modules are built apart from the platform, by another team, at another rhythm. So that the platform can compile
without their sources, each release of a module publishes a [module SDK]{.idx key="Mainline!module SDK"}: a snapshot of its stubs, its signature files, its
libraries, and the `Android.bp` that declares them as prebuilts. The snapshots are in `prebuilts/module_sdk/`, 30 projects in our manifest, and
`packages/modules/common/build/mainline_modules_sdks.sh` creates them:

```bash
TARGET_BUILD_APPS=com.android.wifi packages/modules/common/build/mainline_modules_sdks.sh
```

A tree chooses between sources and snapshot for all the modules with the release flags and the property
`PRODUCT_MODULE_BUILD_FROM_SOURCE`. A product maker who modifies a module must build from source, and leaves the updates of Google for this
module ([chapter 53](#ch-updates)).

## Extending `android.jar` without the tree {#sec-sdk-demo}

metalava is published on the Maven repository of Google, so that everything above can be repeated on a laptop. The example `10c-sdk` has a
library with a method that is `@hide`, and a client that also calls `android.os.ServiceManager`, a hidden class. It makes an extended `android.jar` in three
steps:

```{.bash include="10c-sdk/mksdk.sh" snippet="extract"}
```

The second step deserves attention: metalava makes stubs from *text*. So, to compile against a hidden class, you write its signature, and nothing else:

```{.text include="10c-sdk/api/hidden.txt"}
```

This is cleaner than what is often seen, the `classes.jar` of the framework put in front of the SDK: you see the exact list of what you depend on. It is also as
fragile, because nobody promises that these methods will stay. On the device, a program started by `app_process` as `shell` can use them:

```text
$ make check
product: aosp_cf_x86_64_only_phone
SDK: 37.2, library level 2
services: 367
activity: true
ok   the public SDK does not know our library
ok   nor the hidden class of the platform
ok   the extended SDK knows both
...
ok   without the library, the class is missing
10c-sdk: 19 passed, 0 failed
```

A trap found while writing it: `@hide` hides a method only as a block tag, at the beginning of a line of the documentation comment. In the middle of
a sentence it is ordinary text, and the method becomes public. The review of `current.txt` is what catches this.

## The NDK {#sec-ndk-build}

### Content, and the idea of the sysroot {#sec-ndk-content}

The [NDK]{.idx key="NDK"} is the same contract for C and C++. Its *sysroot* holds the headers of the platform and, for each
architecture and each API level, a stub of every public library:

```text
toolchains/llvm/prebuilt/linux-x86_64/
    bin/clang, ld.lld, llvm-objdump, lldb, aarch64-linux-android35-clang...
    sysroot/usr/include/android/log.h...
    sysroot/usr/lib/aarch64-linux-android/21/liblog.so
    ...
    sysroot/usr/lib/aarch64-linux-android/35/liblog.so
    sysroot/usr/lib/aarch64-linux-android/libc++_shared.so    (real code, for the APK)
```

`35/liblog.so` is an ELF library whose functions are empty. The linker only needs the names, their versions, and the type of each symbol.
At run time the application gets the `liblog.so` of the device. Since the level chooses the directory, a function that did not exist in level 24
is an undefined symbol when you build for level 24. The target gives the level: `--target=aarch64-linux-android24`.

There are about thirty such libraries, listed in `system/core/rootdir/etc/public.libraries.android.txt`, plus `libc++`, which is
not in the platform's contract and must be packed in the APK. The interface of these libraries is in C only: the ABI of C++ is not frozen enough for a promise of
fifteen years.

### Symbol files: one source for all stubs {#sec-ndk-map}

Each library of the NDK has a [symbol file]{.idx key="NDK!symbol file"} `libfoo.map.txt`. It is an ordinary version script of the linker, with tags in the comments.
Here is the one of our example:

```{.text include="10c-ndkstub/libopal.map.txt"}
```

| Tag | Meaning |
|---|---|
| `introduced=35`, `introduced-arm64=35` | absent from the stubs of lower levels, for all architectures or one |
| `var`, `weak` | data, not a function; weak symbol |
| `arm x86 arm64...` | only for these architectures |
| `llndk`, `apex`, `systemapi` | in the interface for vendors, for modules, for privileged code; not in the NDK |
| `platform-only`, and versions `*_PRIVATE`, `*_PLATFORM` | in no stub |
| `versioned=35` | without version before this level |

: Tags of the symbol files {#tbl-ndk-tags}

`ndkstubgen` (`build/soong/cc/ndkstubgen`) reads this file for one architecture and one level, and writes a C file with an empty function per symbol and a version script. The compiler
does the rest. In the `Android.bp` of a platform library, two modules put the headers and the stubs in the sysroot:

```{.txt include="10c-ndkstub/aosp/Android.bp" snippet="ndk"}
```

The module type `ndk_library` is limited to the NDK, and to the owners of the platform. For a library of yours, the property `stubs` with `symbol_file` gives the same
stubs to the modules of the tree, and the example does the same outside of it.

### A stub library for a partner {#sec-ndk-stub}

`10c-ndkstub/mapstub.py` rewrites the filter of `ndkstubgen` in a hundred lines, and `mapstub.sh` does it in bash. The core is the decision to keep a symbol:

```{.python include="10c-ndkstub/mapstub.py" snippet="filter"}
```

The compiler gets the flags that Soong uses:

```{.makefile include="10c-ndkstub/Makefile" snippet="stub"}
```

We compared the result with the official script on 35 symbol files of the platform, with five sets of options: no difference. The partner receives `opal.h`
and a stub of a few kilobytes, builds a client, and the client runs on the device with the real library:

```text
libopal 35, period 250 ms
3 blinks take 750 ms
dim 47% gives 40%
```

The same method opens a door that is normally closed. The NDK does not have `android_logger_list_open()`, which `logcat` uses:
`ld.lld: error: undefined symbol: android_logger_list_open`. A stub of `liblog` made with `--systemapi` has it, and the program `logtail` links and
runs. For a tool of the laboratory this is fine. For a product it is a debt: outside of the public contract, a function can change with any update.

Two failures are instructive. If you push the *stub* to the device by mistake, the client starts, and all functions return 0: nothing warns you. And when the client calls a function of
level 34 but is built for level 33, the compiler stops it (`'opal_blink' is only available on Android 34 or newer`), unless the call is inside `__builtin_available(android
34, *)`, which tests the device at run time.

### Building the NDK itself {#sec-ndk-checkbuild}

![Two source trees make one NDK](figures/ch10c-ndk.pdf){#fig-ndk-build width=94%}

The NDK is not built with the platform. It has its own manifest and its own build script in Python [@ndk-building]:

```bash
mkdir ndk && cd ndk
repo init -u https://android.googlesource.com/platform/manifest -b master-ndk --partial-clone
repo sync -c -j8
cd ndk && poetry install                                  # the Python environment
poetry run ./checkbuild.py --package --no-build-tests     # out/dist/android-ndk-*.zip
poetry run ./checkbuild.py --system windows64             # cross-compiled from Linux
```

For the source of a release, take the branch `ndk-r30-release` instead. `infra/ci_docker` in the tree describes a container with all the dependencies. The build does not
compile clang: the compiler is a prebuilt of `toolchain/llvm-project`, from its own branch. So the time goes to libc++, simpleperf, the shader tools, the archives, and the
tests, which take three times as long as the rest. We did not run this build here, it needs a tree of several tens of gigabytes.

If you want to modify the NDK, first find which part. To add **headers and stubs** of a platform library, work in the platform tree, then import the sysroot:

```bash
cd platform
OUT_DIR=ndk-out DIST_DIR=ndk-dist build/soong/scripts/build-ndk-prebuilts.sh
cd ../ndk/ndk
poetry run update-sysroot --no-download ../../platform/ndk-dist/ndk_platform.tar.bz2
```

But consider the alternative: a private NDK is one more product to maintain, for each new release, on three hosts. Partners accept more easily the official NDK and a
small archive with your headers, stubs, and a CMake file. This is what `prebuilt` directories of the *prefab* format, inside an AAR, are for.

The current versions, in December 2026: r30 is the long-term release (30.0.16248370), r31 is in beta, and the examples of this book use r29. Each build of the branch
`aosp-master-ndk` can also be downloaded from ci.android.com.

::: {.history title="From the 2014 course"}
`ndk/build/tools/make-release` rebuilt GCC for all architectures and asked for confirmation, because it took "several hours"; `make-standalone-toolchain.sh`
then extracted one compiler. GCC left the NDK in r18. Since r19 the toolchain is directly usable, `clang --target=aarch64-linux-android35`, and
the script is only a memory. The course also proposed a toolchain with uClibc: such a program runs on an Android kernel if it is static, but it cannot use
a library of the platform, which needs Bionic ([chapter 22](#ch-bionic)). For a static program, the NDK does the same with `-static`.
:::

### NDK, LLNDK, VNDK: three contracts for native code {#sec-ndk-llndk}

| | NDK | LLNDK | VNDK |
|---|---|---|---|
| For | applications | vendor programs that use libraries of `/system` | vendor programs, until Android 14 |
| Stable for | all future versions | the life of a device: older vendor, newer system | one version, kept as a snapshot |
| Examples | `libandroid`, `liblog`, `libmediandk` | `libc`, `liblog`, `libbinder_ndk`, `libselinux` | `libutils`, `libcutils`, `libhidlbase` |
| Source | `.map.txt` | the same file, tag `llndk` | `vndk: { enabled: true }`, removed |
| State today | alive | alive | frozen: `com.android.vndk.v31` to `v34` for old vendor images; new devices put their own copies in `/vendor` |

: Three interfaces between native code and the system {#tbl-ndk-llndk}

## What can be downloaded {#sec-public}

Android is a large open-source project, and also a set of proprietary products. Three questions classify any component: is the source public, are the
binaries public, and must you accept a license to download them?

The example `public.sh` asks the servers that need no account and no acceptance. Each function is one or two lines of `curl`, which you can copy:

```{.bash include="10c-sdk/public.sh" snippet="source"}
```

```{.bash include="10c-sdk/public.sh" snippet="ci"}
```

### Sources

| What | Where | How |
|---|---|---|
| Everything that is AOSP: 3169 projects, of which 2601 of the platform and 205 of kernels | `android.googlesource.com` | `repo`, `git clone`; one file or one directory: `public.sh file`, `dir` |
| Search and history, reviews | `cs.android.com`, `android-review.googlesource.com` | browser |
| Jetpack | `github.com/androidx/androidx`, branch `androidx-main` of AOSP | git |
| Mainline modules | `packages/modules/*`, tags `aml_*` | git |
| NDK, Studio, emulator | branches `master-ndk`, `studio-main`, `emu-main-dev` of the manifest | repo |
| Kernels | `kernel/common`, `kernel/manifest` | repo, [chapter 56](#ch-kernel) |
| Kernel of each phone on the market | the site of its maker: the GPL obliges it, not to publish the rest | archives, of uneven quality |
| Documentation as Markdown | `developer.android.com/tools/adb.md`, or any page of the two sites with the header `Accept: text/markdown` | `curl` |

: Public sources {#tbl-public-src}

There is no archive of a complete release: the tag `android-17.0.0_r1` of the manifest is the release. Do not look for code of the current development: since 2026 it is
published twice a year ([chapter 3](#ch-ecosystem)).

### Binaries without a license to accept

| What | Where | Remarks |
|---|---|---|
| Cuttlefish images, host tools, for x86, Arm, RISC-V, phone and car | `ci.android.com`, branch `aosp-android-latest-release` | what this book runs; `public.sh build`, then `artifact` |
| NDK of the development branch | `ci.android.com`, branch `aosp-master-ndk` | archives for Linux and Windows |
| GKI kernels: `Image`, `boot.img`, modules, symbols | `ci.android.com`, target `kernel_aarch64`; the list of the certified builds is on source.android.com | `public.sh kernel` |
| Prebuilt tools of the tree: clang, Rust, JDK, build tools | `android.googlesource.com/platform/prebuilts/...` | git, large; `examples/toolchain.sh` fetches single files |
| Libraries: Jetpack, Material, Compose; tools: R8, aapt2, bundletool, lint, metalava, the Gradle plugin | Google Maven, `dl.google.com/dl/android/maven2`, index on `maven.google.com` | `public.sh maven GROUP:ARTIFACT` prints the license |
| Kotlin, Robolectric and its `android-all` jars, the real framework for tests on a PC | Maven Central, `repo1.maven.org/maven2` | Apache 2.0 |
| Snapshots of Jetpack | `androidx.dev` | one build is kept some weeks |
| CTS, CTS Verifier | `source.android.com/docs/compatibility/cts/downloads` | 30 GB for x86; the sources are in AOSP |
| VTS | no archive: `m vts` | |
| `trace_processor`, `tracebox` | `get.perfetto.dev` | Apache 2.0 |

: Public binaries that a script can fetch {#tbl-public-bin}

### Components under a license of Google {#sec-public-license}

These downloads are free of charge, and their page or tool asks you to read and accept terms first. The terms are different, and some
forbid what a product maker would like to do, mainly to redistribute.

| What | Where | Terms |
|---|---|---|
| Packages of the SDK: platforms, build-tools, platform-tools, emulator, NDK, system images | `dl.google.com/android/repository`; index `repository2-4.xml`, `sys-img/android/sys-img2-4.xml` | Android SDK License; the preview packages have another |
| System images with Google APIs or Google Play | the same, `sys-img/google_apis...` | the same; for tests only |
| Generic system images (GSI), with and without GMS | `developer.android.com/topic/generic-system-image/releases` | a license for each download; no redistribution |
| Factory images and complete OTA of Pixel phones | `developers.google.com/android/images`, `/ota`; `flash.android.com` in the browser | for your own device; no redistribution |
| Driver binaries of Pixel phones, to build AOSP for them | `developers.google.com/android/drivers` | licenses of the chip makers. The newest entry is for the Pixel 9a and Android 15: no newer phone is supported this way |
| Libraries of Google Play services, Firebase, ML Kit | Google Maven; no page in between, the license is in the POM | Android SDK License; useless without GMS on the device |

: Public binaries with terms to accept {#tbl-public-lic}

No script of this book accepts a license for you. `sdkindex.py` reads the index of the SDK, which is public, and shows
what exists, its size, its address, and *which license applies*:

```text
$ ./sdkindex.sh '^(platform-tools|build-tools;37.0.0|platforms;android-37.2|ndk;30[^-]*)$'
platforms;android-37.2     2             stable       68.1 MB  android-sdk-license
ndk;30.0.16248370          30.0.16248370 stable      738.6 MB  android-sdk-license
ndk;30.0.16138531          30.0.16138531-rc3 stable      738.8 MB  android-sdk-preview-license
ndk;30.0.15729638          30.0.15729638-rc2 stable      737.2 MB  android-sdk-preview-license
ndk;30.0.14904198          30.0.14904198-rc1 stable      713.6 MB  android-sdk-preview-license
build-tools;37.0.0         37.0.0        stable       66.1 MB  android-sdk-license
platform-tools             37.0.3        stable        9.6 MB  android-sdk-license
7 packages              
```

In continuous integration, the acceptance is a decision of your company: a person runs `sdkmanager --licenses` once, reads, and
keeps the files of the directory `licenses/` that result. The builds then find them.

### What is not public

- **Google Mobile Services**: Play Store, Play services, WebView signed by Google, Maps. They come with a contract
  ([chapter 3](#ch-ecosystem)).
- **The Mainline modules signed by Google** (`com.google.android.*`). The sources of the modules are in AOSP, and your tree
  builds them as `com.android.*`; the binaries that Google distributes to devices are for partners.
- **Everything between the kernel and the HAL for a given chip**: GPU driver, modem, camera, Wi-Fi firmware, bootloader, trusted applications. You get
  them from the maker of the SoC, under its license, or from the image of a board that is sold with them.
- **Widevine, HDCP, and the codecs with patents**: a license from their owners.

### Modules, one by one {#sec-public-modules}

[Table](#tbl-public-modules) gives, for the APEX files of our device, the project that contains the source. All have the Apache 2.0 license, or that of
the external project that they contain.

| APEX | Source | Content |
|---|---|---|
| `com.android.adbd` | `packages/modules/adb` | adbd |
| `com.android.art` | `art`, `libcore` | runtime, core libraries, odrefresh |
| `com.android.runtime`, `.i18n` | `bionic`; `packages/modules/RuntimeI18n`, `external/icu` | libc, linker; ICU. Not updated by Google |
| `com.android.conscrypt` | `external/conscrypt` | TLS |
| `com.android.media`, `.media.swcodec` | `packages/modules/Media`, `frameworks/av` | extractors, MediaSession; software codecs |
| `com.android.mediaprovider` | `packages/providers/MediaProvider` | media database, FUSE daemon |
| `com.android.tethering` | `packages/modules/Connectivity` | tethering, ConnectivityService, eBPF programs, NSD, Thread |
| `com.android.resolv` | `packages/modules/DnsResolver` | DNS, DoT, DoH |
| `com.android.wifi`, `.bt`, `.nfcservices`, `.uwb` | `packages/modules/Wifi`, `Bluetooth`, `Nfc`, `Uwb` | radio stacks |
| `com.android.telephonycore`, `.cellbroadcast` | `packages/modules/Telephony`, `CellBroadcastService` | telephony; alerts |
| `com.android.permission` | `packages/modules/Permission` | PermissionController, roles |
| `com.android.os.statsd`, `.profiling`, `.uprobestats` | `StatsD`, `Profiling`, `UprobeStats` | metrics, ProfilingManager |
| `com.android.sdkext`, `.scheduling`, `.configinfrastructure`, `.crashrecovery` | same names, `SdkExtensions`... | extensions, reboot readiness, DeviceConfig, rescue party |
| `com.android.appsearch`, `.healthfitness`, `.adservices`, `.ondevicepersonalization`, `.devicelock`, `.webapp`, `.npumanager` | same names | services for applications |
| `com.android.rkpd`, `.ipsec`, `.tzdata`, `.virt`, `.neuralnetworks` | `RemoteKeyProvisioning`, `IPsec`, `system/timezone`, `Virtualization`, `NeuralNetworks` | keys of attestation, IKE, time zones, virtual machines, NNAPI |

: APEX of the device and their sources {#tbl-public-modules}

::: exercises
1. Run `make check` in `10c-sdk`. Add the method `getBoard()` to `OpalInfo`, run `mksdk.sh build`, read the difference, accept it. Then rename `getSdkVersion()` and
   ask whether the result is compatible with the last release.
2. Use the extended `android.jar` to call `ServiceManager.getService()` with the names `SurfaceFlinger` and `vold`, and the hidden method
   `getDeclaredInstances()`, from a program started by `app_process`. Then do the same from an ordinary application. Which calls are stopped, by which barrier,
   and what does the log say?
3. Add a function with `introduced=36` to `libopal.map.txt`. Generate the stubs of levels 35 and 36, compare them with `llvm-nm -D`, and build a client for each.
4. With `llvm-readelf -d` and `-s`, list the public libraries that an application of your device uses, and the lowest level at which it could run.
5. With `sdkindex.sh`, find the size of a complete installation for the development on Android 17: platform, build tools, platform tools, emulator, one
   system image, NDK.
6. Find the last certified GKI kernel of `android17-6.18` with `public.sh kernel`, and compare the symbols of its `System.map` with `/proc/kallsyms` of the
   running device.
7. Your company sells a board with a library in C and one in Java. Write the list of files that you give to customers, the version numbers that you guarantee,
   and the tests that prove that a new release keeps the promise.
8. Choose five components of your product from the [table](#tbl-public-lic). For each, find the clause of the license about redistribution.
:::
