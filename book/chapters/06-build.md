# The Build System {#ch-build}

A single command, `m`, turns a thousand git projects into the images of a device. This chapter
opens that command: how the target is chosen, how Soong turns module descriptions into a graph of
two hundred thousand steps, how the graph is executed, what is done again after a change, and how
to keep the time between an edit and a running device short. The language of the modules is the
subject of [chapter 11](#ch-androidbp), the products that of [chapter 12](#ch-products).

No complete tree can be built on the machine where this book was written: it needs 400 GB of disk
and 64 GB of memory [@choose-aosp-req]. The numbers of this chapter therefore come from the public
log of build 17174557, made by the continuous integration of AOSP on December 9, 2026: it is the
build that runs on our device. What concerns the build system itself was read in its sources, and
the principles are shown with a small build system that runs anywhere.

## The stages of a build {#sec-build-stages}

The build of Android has a fixed structure in two halves. The first half *decides*: it reads the
description of the product and of about 100,000 modules, and writes the list of the steps to run. The
second half *executes*: it compares this list with the state of the disk and runs what is missing.
Every question about the speed or the correctness of a build begins by asking in which half it is.

![Stages of a build and the files between them](figures/ch06-pipeline.pdf){#fig-build-pipeline width=60%}

The programs of the [figure](#fig-build-pipeline) are all in the tree:

[soong_ui]{.idx key="soong_ui"}
: The driver, in `build/soong/ui/build`. It locks the output directory, so that two builds never write
  in it at the same time, sets a controlled environment, and calls the other programs in order.

[Kati]{.idx key="Kati"}
: A clone of GNU Make that does not run commands: it evaluates makefiles and writes a Ninja file
  [@kati]. The configuration of products is still written in makefiles, so Kati runs in every build.

[Soong]{.idx key="Soong"}
: The build system proper, written in Go on top of the framework *Blueprint*. The program
  `soong_build` reads every `Android.bp` of the tree and writes a Ninja file.

[Siso]{.idx key="Siso"}
: The executor. It reads the same files as Ninja and replaces it by default. Ninja is still there,
  and is chosen with `SOONG_NINJA=ninja`.

In the CI build of our device, compiling Soong itself and analyzing the tree took 1 minute 40
seconds; the execution of 206,887 steps took 1 hour 12 minutes with 62 parallel jobs. The [next
table](#tbl-build-steps) counts these steps by the tool that they call. Compiling native code
dominates, but one step out of nine only collects license information, and thousands of steps generate
code: this is the price of an image whose interfaces, flags, and licenses are all checked by machine.

| Steps | Tool | What they do |
|--:|---|---|
| 94,635 | `clang`, `clang++ -c` | compile C, C++, and assembly |
| 22,865 | `build_license_metadata` | record the licenses of each module |
| 14,862 | `rm`, `cp` | install into staging directories |
| 9,561 | `cmp`, `cp` | write files that the analysis computed |
| 8,367 | `aconfig` | process feature flags |
| 7,097 | `aidl` | generate the stubs and proxies of Binder interfaces |
| 4,107 | `llvm-ar` | create static libraries |
| 2,391 | `clang++` | link programs and shared libraries |
| 2,284 | `turbine.jar` | extract the headers of Java modules |

: Most frequent steps in the build of `aosp_cf_x86_64_only_phone` (CI build 17174557) {#tbl-build-steps}

## Choosing a target {#sec-build-lunch}

The commands of the build come from a script that is read by the shell of the developer:

```bash
source build/envsetup.sh
lunch aosp_cf_x86_64_only_phone aosp_current userdebug
m
```

[`lunch`]{.idx key="lunch"} takes three names. The **product** says what is built. The **release**
chooses a set of flags, the subject of the [next section](#sec-build-release). The **variant** says for
whom. The older form with dashes, `lunch PRODUCT-RELEASE-VARIANT`, is still accepted, and `lunch PRODUCT`
alone completes the two others with `trunk_staging` and `eng`. These defaults are those of the
developers of the platform; for a product, always give the three names. The menu of older versions is
gone: `list_products`, `list_releases`, and `list_variants` print the possible values. The command
only checks its arguments and sets four variables of the shell, `TARGET_PRODUCT`, `TARGET_RELEASE`,
`TARGET_BUILD_VARIANT`, and `TARGET_BUILD_TYPE`: everything else is computed again by each build, and a
new terminal needs a new `lunch`.

The [variant]{.idx key="build!variant"} changes the packages that are installed and the properties
that the system reads at boot ([table](#tbl-build-variants)).

| Variant | Packages | `ro.debuggable` | `ro.adb.secure` | Use |
|---|---|--:|--:|---|
| `user` | those of the product | 0 | 1 | what is sold; `adb root` is refused |
| `userdebug` | plus `PRODUCT_PACKAGES_DEBUG` | 1 | not set | development, tests: close to `user`, with root access |
| `eng` | plus `PRODUCT_PACKAGES_ENG` | 1 | not set | work on the platform: `ro.secure=0`, more checks, slower |

: The three variants and the properties written by `gen_build_prop.py` {#tbl-build-variants}

Measure performance on `user` or `userdebug`, never on `eng`, whose additional checks (such as CheckJNI) slow
the system down. A product is only ready when its `user` variant boots and passes the tests: SELinux rules or
permissions that only the debug variants grant are a classic trap.

After `lunch`, these commands exist. Those that search do so without leaving the directory:

| Command | Effect |
|---|---|
| `m [GOAL...]` | build from the top of the tree; without a goal, the whole product |
| `mm`, `mmm DIR...` | build the modules of this directory, or of the directories given |
| `croot`, `godir`, `gomod MODULE` | go to the top, to a file, to the directory of a module |
| `cgrep`, `jgrep`, `ktgrep`, `rsgrep`, `resgrep`, `mgrep` | search in C/C++, Java, Kotlin, Rust, resources, makefiles |
| `allmod`, `pathmod`, `outmod`, `dirmods` | list modules; the directory, or the outputs, of a module; modules of a directory |
| `refreshmod` | write again `module-info.json`, which the previous commands use |
| `build-flag get`, `printflags` | value of build flags, of feature flags |
| `tapas APP...`, `banchan APEX...` | `lunch` for applications or APEX modules only, without a device |

: Commands of the build environment {#tbl-build-commands}

::: {.history title="From the 2014 course"}
Builds were started with `make`, from descriptions in `Android.mk`, after choosing a number in the
menu of `lunch`; a full build took 368 minutes on an average server, with Java 6 on Ubuntu 12.04. The
word `make` still works in a tree, but as a shell function that calls `soong_ui.bash`: GNU Make
no longer takes part. A complete build now takes about 6
hours with 6 cores and 64 GB of memory, or 40 minutes on the 72-core machines of Google
[@choose-aosp-req].
:::

## Releases and flags {#sec-build-release}

Android is developed on one branch, where features that are not finished live next to the code that
ships. What separates them is a layer of flags, and a [release configuration]{.idx key="release
configuration"} is a named set of values for these flags. Ours is called `cp4a`, for which
`aosp_current` is an alias:

```text
name: "cp4a"
inherits: "mainline_2026_09"
inherits: "cp3a"
aconfig_value_sets: "aconfig_value_set-platform_build_release-cp4a"
```

It inherits from the previous quarterly releases, back to `bp4a`, and only holds the differences.
There are two families of flags [@eco-flags]:

Build flags
: 457 names that begin with `RELEASE_`, declared in `build/release/flag_declarations`. They act on the build
  itself: version numbers, choice between prebuilt and source modules, stages to skip. Makefiles read
  them as variables, `Android.bp` files with `select(release_flag("RELEASE_X"), ...)`.

Feature flags
: Declared next to the code that they protect, in `.aconfig` files. The tool [aconfig]{.idx key="aconfig"}
  generates from them a library with one function per flag, in Java, C++, and Rust. The code tests
  `Flags.memoryLimiterAppExitinfo()` and contains both behaviors.

One flag of our device shows the path of the [figure](#fig-build-flags). It is declared in
`frameworks/base/core/java/android/app/performance.aconfig`:

```text
flag {
    name: "memory_limiter_app_exitinfo"
    namespace: "system_performance"
    is_exported: true
    description: "The memory limiter kills with an explicit exit-info reason."
    bug: "502575138"
}
```

The release turns it on in `build/release/aconfig/cp4a/android.app/`:

```text
flag_value {
  package: "android.app"
  name: "memory_limiter_app_exitinfo"
  state: ENABLED
  permission: READ_ONLY
}
```

And the device knows the result, with the partition or APEX that contains it:

```console
$ aflags list | grep memory_limiter_app
android.app.memory_limiter_app_exitinfo      enabled  - default read-only system
$ aflags list | wc -l
3531
```

![A release configuration gives values to build flags and to feature flags](figures/ch06-flags.pdf){#fig-build-flags width=80%}

The permission matters. A `READ_WRITE` flag is read when the program runs: `aflags enable`, or a server
through DeviceConfig, can change it on a device. A `READ_ONLY` flag is a constant, and the compiler
removes the code of the branch that is not taken. In our release, `RELEASE_ACONFIG_REQUIRE_ALL_READ_ONLY`
is set, and the 3531 flags are all constants: 3174 enabled and 357 disabled. To try a disabled feature,
change the value in the tree (`overrideflags` helps) and build again.

A device maker uses the same mechanism for its own differences: a directory with a
`release_config_map.textproto`, listed in `PRODUCT_RELEASE_CONFIG_MAPS`, can add flags and give other
values. Compared with branches, a flag costs a condition in the code and a rule: remove it when the
feature is delivered.

## Soong, from modules to steps {#sec-build-soong}

An `Android.bp` file only declares modules and their properties; it contains no command. The
knowledge of *how* to build is in Go, in `build/soong`: one Go type per type of module. The
[analysis]{.idx key="Soong!analysis"} by `soong_build` runs in this order [@soong-readme]:

1. **Parse** all `Android.bp` files, in parallel, into module objects.
2. **Mutate**. A mutator is a function that visits every module. Some add dependencies by looking at
   the properties, others split a module into [variants]{.idx key="Soong!variant"}: one per
   architecture, per kind of link, per partition image, per sanitizer, per APEX that contains it.
3. **Generate**. Each variant computes its build actions: commands with explicit inputs and outputs.
   It gives information to the modules that depend on it through typed *providers*, for example the
   directories of its headers.
4. **Singletons** see all modules at the end, and write what is global: list of all modules, checks of
   licenses, documentation.
5. **Write** the Ninja file, `out/soong/build.PRODUCT.ninja`.

The variant is visible in every path of the output, and explains why one source file is compiled many
times. This object of the math library belongs to the variant for x86-64 devices, static, for APEX
modules of any API level, prepared for a dump of its ABI:

```text
out/soong/.intermediates/bionic/libm/libm/
    android_x86_64_silvermont_static_apex10000_sabi/obj/bionic/libm/upstream-freebsd/...
```

Kati had a second task in older versions: read the `Android.mk` files of the tree and write a second
graph. This half is being removed. A product with [`PRODUCT_SOONG_ONLY := true`]{.idx key="Soong!only"}
skips it, which halves the time of the analysis [@soong-only]; then even the images are described by
Soong modules, which `build/soong/fsgen` creates from the variables of the product. The log of our build
shows them under names such as `aosp_cf_x86_64_only_phone_generated_super_image`. The variable
`SOONG_ONLY=true` tries this mode, and `build/soong/scripts/soong_only_diff_test.py PRODUCT` builds both ways
and reports the differences. One `Android.mk` left in the vendor code is enough to prevent it, a good
reason to finish the conversion ([chapter 11](#ch-androidbp)).

### The execution {#sec-build-exec}

The result is a graph in the format of [Ninja]{.idx key="Ninja"}: files, and commands that transform files
into other files. The executor starts with the wanted goals, walks back through the graph, and runs
the commands whose outputs are missing or older than their inputs [@ninja-manual]. Siso does the same
with two additions: it records a hash of each file, and it knows how to send steps to remote servers or
to fetch their results from a cache.

Commands do not run in the environment of the developer. `soong_ui` keeps only the variables that it
knows, replaces `PATH` with a directory of approved tools, and puts the whole execution in a
[sandbox]{.idx key="build!sandbox"} made with `nsjail`: no network, and a file system where only the
output directory and a temporary directory can be written. Since Android 17, the source tree is mounted
read-only. A generator that writes next to its sources fails; the correct fix is to write in the
output directory, and the temporary one `BUILD_BROKEN_SRC_DIR_IS_WRITABLE := true` in the board
configuration. Rules of type `genrule` go through a second sandbox, `sbox`, that only shows the declared
inputs: the undeclared dependency that breaks one build out of a hundred becomes an error at once.

## Goals and outputs {#sec-build-outputs}

A goal is the name of a module, of a file of `out/`, or one of the names of the [table](#tbl-build-goals).
Several goals can be given together.

| Goal | Result |
|---|---|
| `droid` (default) | all modules of the product, its images, the tools of the host that they need |
| `sync` | the same without the images: enough for `adb sync` |
| `checkbuild` | every module, installed or not, with its checks; what must pass before a change is sent |
| `nothing` | the analysis only: verifies the `Android.bp` files and the makefiles |
| `systemimage`, `bootimage`, `vendorbootimage`... | one image and what it contains |
| `target-files-package` | the files and metadata of all partitions, before the images are signed |
| `updatepackage` | `PRODUCT-img.zip`, for `fastboot update` |
| `otapackage` | a complete update for this build |
| `otatools` | the host tools that sign and create updates, as a zip |
| `dist` | with other goals: also copy the results that a release publishes into `out/dist` |
| `installclean`, `clean` | remove the installed files and images; remove all of `out/` |

: Main goals of the build {#tbl-build-goals}

`make snod` (*systemimage, no dependencies*) and its relatives for other partitions pack a staging
directory again without looking at dependencies. They are quick, and wrong as soon as something else has
changed: prefer `m systemimage`.

The [output directory]{.idx key="out directory"} is organized by consumer, not by project:

```text
out/
  soong/.intermediates/       objects, by module and variant; shared by all products
  soong/build.PRODUCT.ninja   the graph
  host/linux-x86/bin/         tools built for this machine: aapt2, avbtool, apexer...
  target/product/DEVICE/      the device ($ANDROID_PRODUCT_OUT, or $OUT)
    system/ vendor/ product/  staging directories: the future content of each partition
    symbols/                  the same programs with their debug information
    system.img super.img ...  images (chapter 9)
  dist/                       copies made by the goal dist
  soong.log verbose.log.gz build.trace.gz error.log
```

`symbols/` is precious: without it, a crash of a program of this exact build gives addresses and no line
numbers. Keep it with each image that you give to somebody ([chapter 61](#ch-debugging)). `OUT_DIR` moves the
whole directory to another disk; one directory of output per branch avoids most surprises.

The CI of AOSP uses `m dist` and publishes the content of `out/dist`: the zips from which our Cuttlefish
starts, `target_files`, symbols, and the pinned manifest of [chapter 9](#ch-source) are all goals
with a rule `dist-for-goals`. The production of an SDK, with the goals `sdk` and `sdk_addon`, is
explained in [chapter 16](#ch-sdk).

## Full and incremental builds {#sec-build-full-incremental}

A full build happens rarely: the first time, after a large `repo sync`, and on the servers that
make releases. During development, what counts is the *incremental* build: the work that is done again
after a change. A build system is incremental when it knows, for each thing that it computed, what
it has read. Android applies this idea separately to each stage.

### A full build, stage by stage

With an empty `out/`, `m dist` or the CI go through these stages:

1. **Start.** `soong_ui` is compiled if needed, takes the lock of `out/`, refuses a tree with an `Android.mk`
   at its root, checks the memory, and finds all `Android.bp`, `AndroidProducts.mk`, and similar files once.
2. **Product configuration.** The tool `release-config` merges the flags of the release, then Kati
   evaluates the makefiles of the product. The result is a file of variables in JSON,
   `out/soong/soong.PRODUCT.variables`. This takes a few seconds.
3. **Bootstrap and analysis.** Soong is compiled with the Go of the tree (742 steps in our log), then
   writes its graph.
4. **Kati for the modules**, only without the Soong-only mode: `Android.mk` files, then packaging rules.
5. **Execution** of the combined graph. The order is a consequence of the dependencies: tools of the host
   first (`aidl`, `aapt2`, `aconfig`, `turbine`...), then generated sources, objects, libraries, Java and
   Kotlin, API checks, DEX, applications, APEX modules, and the ahead-of-time compilation of Java.
6. **Packaging.** Each partition is a staging directory that becomes a file system image; the hash tree of
   the image is computed and signed; `vbmeta` and `super` come last, because they contain hashes and
   positions of the others.
7. **Release files** with `dist`: target files, `-img.zip`, and OTA packages. The complete and the
   differential updates are made from target files, after the build ([chapter 53](#ch-updates)).

The last stages explain a frustration: any change in a partition, even of one byte, creates its image
again, then its signature, then `super`. This is why the fast loops of the end of this section copy files
to a running device and avoid images.

### Is the analysis replayed?

Before each build, `soong_ui` decides whether `soong_build` must run. It keeps the inputs of the previous
analysis and compares:

- the time stamps of all `Android.bp` files, and of the Go sources of Soong and its plugins;
- the variables of the product. The product configuration always runs, but the JSON file is only
  written if its content changes;
- the [environment variables]{.idx key="environment variables!build"} of a list, in the
  files `soong_used_env_vars.txt`. The build prints those that changed. Two terminals with a different
  `CC_WRAPPER` that build in turn in the same `out/` force an analysis each time;
- the results of the [globs]{.idx key="glob"}. `srcs: ["src/**/*.java"]` means that a *new* file must run
  the analysis again, although no `Android.bp` changed. The analysis writes the globs that it used, and
  `soong_ui` evaluates again those whose directories are more recent.

When the analysis runs, it can also be incremental: for each module, Soong stores the hash of the inputs
and the actions, and reuses the actions if nothing changed. `SOONG_INCREMENTAL_ANALYSIS=true` controls it,
and our release has it on by default (`RELEASE_SOONG_INCREMENTAL_ANALYSIS`, inherited from `cp2a`). A change in the code
of Soong, in the environment, or in the variables of the product cancels this cache. Two experiments
go further: `SOONG_PARTIAL_ANALYSIS=module,...` only analyzes what these modules need, and
`SOONG_USE_PARTIAL_COMPILE=true`, for `eng` builds, compiles only the modified classes of a Java module.

### Which steps are replayed?

The executor compares files, and four mechanisms keep the number of steps small:

- **Dependency files.** The compiler writes the list of the headers that it opened, in a `.d` file. The next
  time, a change of one of them runs the step again; the declaration of headers never has to be exact.
- **[restat]{.idx key="restat"}.** After a step with this attribute, the executor looks whether the
  output really changed. If not, the steps that follow are cancelled. Generators use it: they
  write their output only when the content is different.
- **Interface files.** Users of a library do not depend on the library but on an extract of its interface: a
  table of contents `.toc` for a shared library, a header jar made by `turbine` for a Java module. When you
  change the body of a function, the library is built again and its users are not.
- **Commands are inputs.** A step whose command line changed runs again. A new option in `cflags`
  compiles the module again without any `clean`.

### The principle in one page

`examples/06-incremental` contains a build system in miniature, in Python and in bash, that works the
same way. The analysis reads `mini.bp`, notes everything that it reads, and writes `out/build.ninja`; the
true Ninja executes it. This is how it decides:

```{.python include="06-incremental/minisoong.py" snippet="used"}
```

The rule for the table of contents is the one of Soong, `build/soong/scripts/toc.sh`, reduced to its principle: remove
addresses and sizes from the list of symbols, compare, and replace the file only if it is different.

```text
rule toc
  command = (readelf -d $in | grep SONAME; readelf -W --dyn-syms $in | $
      awk '{$$2 = ""; $$3 = ""; print}') > $out.tmp; $
      if cmp -s $out.tmp $out; then rm $out.tmp; else mv $out.tmp $out; fi
  restat = 1
```

The first build of a library and of the program that uses it runs five steps. Then the text of the library
changes, then a file is added:

```console
$ ./minisoong.py tree
analysis: there is no out/build.ninja
step: CC out/obj/libgreet/lib/greet.o
step: CC out/obj/greet/app/main.o
step: LD out/libgreet.so
step: TOC out/libgreet.so.toc
step: LD out/greet
$ sed -i 's/Hello/Good morning/' tree/lib/greet.c ; ./minisoong.py tree
analysis: nothing to do
step: CC out/obj/libgreet/lib/greet.o
step: LD out/libgreet.so
step: TOC out/libgreet.so.toc
$ echo 'int more = 1;' > tree/lib/more.c ; ./minisoong.py tree
analysis: glob lib/*.c has changed
step: CC out/obj/libgreet/lib/more.o
...
```

The program was not linked again after the first change, since the table of contents did not move. The
test of the example verifies nine such changes. The executor of AOSP, `prebuilts/siso`, gives the same
steps with the same graph.

### From a change to a running device

The [next table](#tbl-build-loop) puts the two halves together with the way to test the result. The
column *Analysis* says whether `soong_build` runs. Costs are orders of magnitude for a machine
that has already built the tree: "small" is less than a minute, "large" can reach the time of a full
build. They depend on the machine, and nothing replaces a look at the trace ([below](#sec-build-speed)).

| I changed | Analysis | I run | I deploy with | Cost |
|---|---|---|---|---|
| body of a C++ or Rust function | no | `m MODULE` | `adb sync` or `adb push`, restart the process | small |
| a header used everywhere | no | `m` | `adb sync`, reboot | large |
| Java code of an application | no | `m APP` | `adb install -r` | small |
| Java code of the framework or of `services` | no | `m framework-minus-apex services` | `adb sync`, `adb shell stop`, `start` | medium |
| a resource of an application | no | `m APP` | `adb install -r` | small |
| a resource of the framework | no | `m framework-res` | `adb sync`, restart the framework | medium |
| a module of an APEX | no | `m APEX` | `adb install`, reboot | medium |
| a public or system API | no | `m update-api`, then `m` | as its module | medium |
| an `.aidl` file | no | `m` | all processes that use it | medium |
| a file added or removed | glob | `m MODULE` | as its module | small |
| `Android.bp` | yes | `m MODULE` | as its module | small |
| value of a feature flag | no | `m` | `adb sync`, reboot | medium |
| a product makefile, a `RELEASE_` flag | yes, complete | `m` | flash | medium |
| an SELinux rule | no | `m selinux_policy` | `adb sync`, reboot | small |
| kernel, ramdisk, `init_boot` | no | `m bootimage` | `fastboot flash` | small |
| the variant | yes, complete | `m` (with `installclean`) | flash all | large |
| the product, same architecture | yes, complete | `m` | flash all | medium |
| `repo sync` | usually | `m` | flash all | large |

: What is replayed after a change, and how to test it {#tbl-build-loop}

Some lines deserve a comment. When the variant or the product name changes in the same product directory,
`soong_ui` notices it and does the `installclean` itself: staging directories are emptied, objects are
kept. Two products of the same architecture share most of `out/soong/.intermediates`, and the second one
costs much less than the first. The number of the build used to change with every `m`, and to force new
images; it is now the constant `eng` on the machine of a developer, unless `BUILD_NUMBER` is set.
An API change that is not recorded fails with a message that gives the command to run: this is the
moment to ask whether the change of interface was intended.

![What to run after a change](figures/ch06-decide.pdf){#fig-build-decide width=74%}

The [figure](#fig-build-decide) sums up the choice of a loop. All loops without flashing need a `userdebug` or `eng`
build, `adb root`, and once `adb remount` ([chapter 14](#ch-running)). [`adb sync`]{.idx key="adb!sync"}
compares the staging directories with the device by date and size, and copies the differences.
[`adevice`]{.idx key="adevice"}, a host tool of `tools/asuite`, does the same by content, removes stale files,
and restarts what is needed: only the framework if all files are applications, jars, or compiled Java, the
device otherwise.

```bash
m sync && adb root && adb remount && adb sync      # then adb reboot, or stop and start
adevice status                                      # what differs between out/ and the device
adevice update                                      # copy, clean, restart
```

::: warning
A device updated by copies is no longer the image of any build. Before you report a bug, and before
you conclude that a change works, flash the images. `m installclean` is the cheap remedy when a file
that was removed from the product is still in an image; `m clean` is almost never necessary.
:::

### Building less {#sec-build-unbundled}

Someone who works on one application or one APEX does not need a product. [Unbundled]{.idx key="unbundled build"}
builds have their own form of `lunch`: `tapas Launcher3 arm64`, or `banchan com.android.wifi arm64`. The goal is
then the package, compiled against prebuilt SDKs, and installed with `adb install`. The Mainline modules
of Google are produced in this way ([chapter 53](#ch-updates)). The kernel is another separate world: it is built with
Bazel, in its own tree, with its own caches ([chapter 56](#ch-kernel)), and the platform consumes the result as a
prebuilt file.

## Speed {#sec-build-speed}

First measure. Each build writes `out/build.trace.gz`, which [Perfetto](https://ui.perfetto.dev) opens: one
line per parallel job, with the name of each step. A second file, `out/soong.log`, ends with the
*critical path*, the longest chain of steps that wait for each other. If the elapsed time is close to it,
more cores change nothing. If it is much longer, more cores or fewer steps help. `soong_metrics`
and `soong_build_metrics.pb` hold the same data for statistics.

Then the machine. The analysis and the large Java steps need memory: with 16 GB or less, `soong_ui` prints a
warning, and the documentation asks for 64 GB [@choose-aosp-req]. The number of jobs is the number of
cores plus two, minus what the memory does not allow (at least 1 GB per job); `m -j8` lowers it. The tree and
`out/` belong on local NVMe disks.

Then the caches:

- **`out/` itself** is the best one. Keep it between branches that are close, and avoid `clean`.
- **[ccache]{.idx key="ccache"}** gives back the result of an identical compilation. AOSP no longer ships it, and
  its authors measured no significant gain in normal use (`build/make/core/ccache.mk`): it slows down
  a build whose cache is empty, and is useful to those who delete `out/` often. It needs `USE_CCACHE=1`
  and `CCACHE_EXEC=/path/to/ccache`.
- **[Remote execution]{.idx key="remote execution"}** (RBE) sends compilations to a cluster that speaks the
  *Remote Execution API*, the protocol of Bazel, and shares results between all developers of a
  team. `USE_RBE=1` turns it on; the addresses and the strategy of each type of step (local, remote,
  or a race between both) are in a JSON file named by `ANDROID_BUILD_ENVIRONMENT_CONFIG` [@soong-rbe].
  This is what makes a full build in minutes possible, for the price of an infrastructure.

::: {.history title="From the 2014 course"}
The course presented `ccache` as the way to accelerate builds, with a prebuilt binary and a cache
of 50 GB, and `distcc` for distribution. Both answered the question "how to rebuild everything
faster?". The progress since then came from the other question, "how to rebuild less?".
:::

## Understanding a build {#sec-build-debug}

When something is built, or is not, without a visible reason:

```bash
m nothing                                    # is the description of the build correct?
NINJA_ARGS="-d explain" m MODULE             # why does each step run? (with SOONG_NINJA=ninja)
get_build_var PRODUCT_SOONG_ONLY             # a variable of the product
build-flag trace RELEASE_SOONG_NINJA         # which file gave its value to a flag
GENERATE_SOONG_DEBUG=true m nothing          # writes the data that soongdbg reads
soongdbg deps MODULE --depth 1               # dependencies, as text, dot, or svg
soongdbg between APP LIBRARY                 # why is this library in that application?
siso query commands -C . out/...             # the exact command of a step
```

`m showcommands` of older versions is replaced by the file `out/verbose.log.gz`, which always contains
every command. After a failure, read `out/error.log`: only the failed steps, without the noise of the
others. `m soong_docs` writes the reference of all module types and properties of *this* tree, more
exact than any page on the web.

For an editor, two files describe the tree. `SOONG_GEN_COMPDB=1 m nothing` writes
`compile_commands.json`, which clangd and CLion use for C and C++; `SOONG_GEN_RUST_PROJECT=1` does it for
rust-analyzer. `SOONG_LINK_COMPDB_TO` puts a link at the root of the tree. For Java and Kotlin, *Android Studio
for Platform* opens a part of an AOSP tree and uses the build of the tree [@asfp].

::: exercises
1. Run the test of `examples/06-incremental`. Then add a header that nobody includes, and a header that `greet.h`
   includes. Predict the steps before each build, and check with `ninja -d explain`.
2. Remove `restat = 1` from `rules.ninja`. Which change of the test now gives a different list of steps? Why?
3. Download `logs/verbose.log.gz` of the CI build of your device, and count the steps that call `rustc_wrapper`,
   `d8`, and `apexer`.
4. Find on your device a disabled feature flag of the package `com.android.bluetooth.flags`. In which file of the
   tree is it declared, and in which file would you enable it?
5. A colleague changes a comment in `system/libbase/include/android-base/logging.h`, and complains that `m` takes half
   an hour. Which mechanism could avoid it, and why is it not applied to C++ headers?
6. `m` runs the analysis at every build on your machine. Name three causes, and the message or file that
   distinguishes them.
7. Write the shortest sequence of commands that tests a change in `services.core` on a device, then the one that
   tests a change in `libbinder`. Why are they different?
:::
