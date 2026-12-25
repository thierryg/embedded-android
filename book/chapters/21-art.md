# The Android Runtime {#ch-art}

Java and Kotlin code does not run on a Java virtual machine in Android. It is converted to another
bytecode, DEX, and executed by ART, the Android Runtime, which interprets it, compiles it while it
runs, or maps machine code compiled earlier. This chapter explains the file format, who compiles
what and when, how memory is collected, how Java and C call each other, and how to see and change
each of these on a device. Almost every process that is not a native daemon contains ART: every
application, `system_server`, and many command line tools.

## From source code to a running method {#sec-art-overview}

The [figure](#fig-art-pipeline) shows the path of the code. `javac` and `kotlinc` produce ordinary `.class`
files. [D8]{.idx key="D8 (compiler)"} converts them to DEX, and R8 does the same after it has
removed, renamed and optimized what it can; both are in `r8.jar`, and Soong calls them for every
Java module. From here everything is Android's own: one `classes.dex` in an APK or a JAR, and
[dex2oat]{.idx key="dex2oat"}, the compiler that translates DEX to machine code before execution
(*ahead of time*, AOT).

![From source code to execution. The profile closes the loop: what the user really runs decides what is compiled.](figures/ch21-pipeline.pdf){#fig-art-pipeline width=78%}

ART is not a part of the system partition. It is the APEX module `com.android.art`, updated through
Mainline ([chapter 53](#ch-updates)):

```console
# ls /apex/com.android.art/bin
art_boot  art_exec  artd  dalvikvm  dalvikvm64  dex2oat  dex2oat64  dexdump  dexlist
dexopt_chroot_setup  dexoptanalyzer  oatdump  odrefresh  profman
# ls /apex/com.android.art/javalib
apache-xml.jar  bouncycastle.jar  core-libart.jar  core-oj.jar  okhttp.jar  service-art.jar
```

`libart.so` (15 MB here) is the runtime: class linker, interpreter, JIT compiler, garbage collector,
JNI. `core-oj.jar` holds the classes of OpenJDK (`java.util`, `java.io`...), `core-libart.jar` those that
depend on ART, and `service-art.jar` the part that lives in `system_server`.

::: {.history title="From the 2014 course"}
The course described Dalvik: a register machine with a just-in-time compiler, DEX files produced by
`dx`, and optimized copies (`.odex`) in `/data/dalvik-cache`. Dalvik is gone; Android 5.0 replaced it
with ART. `dx` was replaced by D8. The DEX format, the names of the properties (`dalvik.vm.*`),
the directory `/data/dalvik-cache` and the label "Dalvik" in the output of many tools have survived.
Swap space, that the course said Android does not have, exists today as compressed memory
([chapter 32](#ch-memory)).
:::

## The DEX format in short {#sec-art-dex}

A `.class` file describes one class. A [DEX file]{.idx key="DEX!format"} holds many classes that share the same tables of
strings, types and methods. It is mapped in memory and used as it is: nothing is parsed twice. Its instructions name
registers, whereas those of the Java virtual machine work on a stack. Here is the method `min()` of the example `21-dex`,
`return a < b ? a : b`, as printed by `dexdump -d`:

```text
      registers     : 2
      insns size    : 4 16-bit code units
0002a0: 3510 0300                              |0000: if-ge v0, v1, 0003 // +0003
0002a4: 0f00                                   |0002: return v0
0002a6: 0f01                                   |0003: return v1
```

The arguments arrive in the last registers of the frame, here `v0` and `v1`. An instruction is a sequence of 16-bit
units, and its first byte is the operation (`35` is `if-ge`). An instruction that calls a method contains the index of
this method in a table, on 16 bits: one DEX can refer to 65,536 methods, and larger programs need several.

The [next chapter](#ch-dex) describes this format in detail with those that `dex2oat` produces, their evolution since the first
Android, and measurements of what each brings.

## Who executes a method {#sec-art-exec}

When a method is called, ART jumps to the *entry point* stored in its `ArtMethod`, a small C++ structure that
describes the method in memory. What this pointer designates changes during the life of the process:

![Execution of a method. A method starts at the best level that is available, and moves.](figures/ch21-tiers.pdf){#fig-art-tiers width=98%}

- **Precompiled code**, if dex2oat compiled the method and the result is valid.
- **[nterp]{.idx key="nterp (interpreter)"}**, the interpreter, written in assembly for each architecture
  (`runtime/interpreter/mterp/`). It uses the same stack layout as compiled code, so that a call between
  the two costs little. It starts at the first use, without any preparation, directly on the mapped DEX.
  A second interpreter, a large `switch` in C++, serves when a debugger or a tracer must see every instruction.
- **Baseline code** of the [JIT]{.idx key="JIT compiler"}: nterp counts the calls and the backward
  jumps; after 65535 of them (`kJitDefaultWarmupThreshold`), a thread of the pool compiles the method
  quickly, with counters and *inline caches* that record which classes are really met at each virtual call.
- **Optimized code** of the JIT: after 65535 more (`kJitDefaultOptimizeThreshold`), the same optimizing compiler
  as in dex2oat uses these records, for example to inline the only implementation ever seen. A method that loops
  without returning is replaced in the middle of its execution (*on-stack replacement*, OSR).

Optimized code rests on assumptions ("this class has no subclass"). When one becomes false, ART
*deoptimizes*: the frames are converted and the method continues in the interpreter. The compiled code lives
in the [JIT code cache]{.idx key="JIT compiler!code cache"}, at most 64 MB (`JitCodeCache::kMaxCapacity`),
collected like the heap. It is mapped twice from one memory file, once writable and once executable, so that no page is
both. The zygote has its own cache, shared by its children, for the hot methods of the framework:

```console
# grep jit /proc/$(pidof com.android.systemui)/maps | awk '{print $1, $2, $6}'
42020000-44020000 r--s /memfd:jit-zygote-cache
44020000-46020000 r-xs [anon_shmem:dalvik-zygote-jit-code-cache]
4835f000-4a35f000 r--s /memfd:jit-cache
4a35f000-4c35f000 r-xs [anon_shmem:dalvik-jit-code-cache]
```

Nothing of the JIT survives the end of the process. What survives is the
[profile]{.idx key="profile (ART)"}: every 40 seconds at most, a low-priority thread writes the names of the
startup classes and of the hot methods to `/data/misc/profiles/cur/<user>/<package>/primary.prof`.
The next section says who reads it.

## Ahead-of-time compilation {#sec-art-aot}

### Compiler filters and files {#sec-art-filters}

The argument that matters most for dex2oat is the
[compiler filter]{.idx key="compiler filter (dex2oat)"}, how much it must do. The source lists eight; ART Service
accepts three:

| Filter | Verifies | Compiles | Used for |
|---|---|---|---|
| `verify` | yes | nothing | first boot, applications without a profile |
| `speed-profile` | yes | the methods of the profile, initializes its classes | everything, when idle |
| `speed` | yes | every method | launcher or SystemUI of a product, benchmarks |

: Compiler filters in use {#tbl-art-filters}

*Verification* proves once that the bytecode is well formed and respects types; without its result, ART
verifies each class at its first use, in the middle of the startup. The output is up to three files. The
[.vdex]{.idx key="vdex file"} (version 027 here) holds the result of the verification, and the DEX itself if it was
compressed in the APK. The [.odex]{.idx key="odex and oat files"} is an ELF file with the machine code: `oatdump` prints
it, and calls its format OAT (version 281). The [.art]{.idx key="app image (.art file)"}, only with a profile, is an
image of classes already loaded and initialized, that ART maps directly in the heap.

Compiling everything is not free. The Dialer of AOSP, 11.7 MB of APK:

```console
# pm compile -m verify -f -v com.android.dialer
... actualCompilerFilter=verify, ... dex2oatCpuTimeMillis=240, sizeBytes=122564 ...
# pm compile -m speed -f -v com.android.dialer
... actualCompilerFilter=speed, ... dex2oatCpuTimeMillis=4220, sizeBytes=9865772 ...
```

From 120 KB to 9.9 MB, that must be read from flash and kept in the page cache. This is why
`speed-profile` is the default of a product: in most applications a small part of the methods does all
the work. The gain also depends on where the time goes. Some fifteen cold starts of Calendar in each state, interleaved,
gave medians of 1162 ms (`verify`) and 1112 ms (`speed`) on our virtual device: this start
is dominated by the framework, which is precompiled in both cases.

The code in an `.odex` file is only usable with the exact environment for which it was compiled: the boot class path, the
libraries of the application, the features of the processor, even the garbage collector. The header records
them:

```console
# oatdump --header-only --oat-file=/system/framework/oat/x86_64/services.odex
...
bootclasspath-checksums = i;14/1cf828c1:i;38/15ae4549
classpath = PCL[/system/framework/com.android.location.provider.jar*102999685]
compilation-reason = prebuilt
compiler-filter = speed-profile
concurrent-copying = false
```

When a check fails, `OatFileAssistant` (`runtime/oat/`) refuses the machine code and keeps the
verification: the state is then `verify`, with the reason `vdex`. A device that is slow after an update
of a module is often in this state.

### ART Service and artd {#sec-art-service}

Who runs dex2oat, and when? [ART Service]{.idx key="ART Service"}, Java code of the module that runs in `system_server`
(`art/libartservice/`). It has no right to write in the directories of the applications; it asks
[artd]{.idx key="artd (daemon)"}, a small native daemon started on demand, which opens the files, gives the descriptors to
dex2oat, and drops the privileges of that process before its execution.

```{.seq caption="Compilation of an application at its installation or when the device is idle" #fig-art-dexopt}
participants: PackageManager, ART Service, artd, dex2oat
PackageManager -> ART Service: dexoptPackage(), or JobScheduler starts the background job
ART Service: reason -> compiler filter (pm.dexopt.*)
ART Service -> artd: getDexoptNeeded(APK, filter)
artd --> ART Service: yes, and from which file
ART Service -> artd: mergeProfiles(), dexopt()
artd -> dex2oat: fork, exec with open descriptors
dex2oat --> artd: .odex, .vdex, .art (temporary names)
artd: rename() to the final names
artd --> ART Service: status, time, size
```

Each *reason* has a property that gives its filter, which is the main setting of a product:

| Reason (`pm.dexopt.<reason>`) | When | Value here |
|---|---|---|
| `first-boot`, `boot-after-ota` | the boot waits for it | `verify` |
| `install` | installation by the user | `speed-profile` |
| `install-fast` | the store asks for speed | `skip` |
| `bg-dexopt` | once a day, idle and charging | `speed-profile` |
| `ab-ota` | before the restart that applies an update | `speed-profile` |
| `inactive` | unused application, little space | `verify` |
| `cmdline` | `pm compile` without `-m` | `verify` |

: Compilation reasons and their filters on the reference device {#tbl-art-reasons}

At installation there is no profile of the user yet, so `speed-profile` only helps if the package brings one:
a *baseline profile* in the APK, or a `.dm` file next to it, sent by the store and built from other users. Without a
profile, the result is `verify`. Since Android 15, *Pre-reboot Dexopt* compiles the applications against the new
system in a chroot (`dexopt_chroot_setup`, `artd_pre_reboot`) while the old one runs, so that
an update is not followed by a slow day.

`pm art dump` shows the state, and a few commands change it:

```console
# pm art dump com.android.settings
[com.android.settings]
  path: /system_ext/priv-app/Settings/Settings.apk
    x86_64: [status=verify] [reason=prebuilt] [primary-abi]
      [location is /data/dalvik-cache/x86_64/system_ext@...@Settings.apk@classes.dex]
```

| Command | Effect |
|---|---|
| `pm compile -m speed -f PKG` | compile now with this filter |
| `pm compile -r bg-dexopt -a` | what the daily job would do, for all packages |
| `pm compile --reset PKG` | back to the state after installation, without profile |
| `pm bg-dexopt-job` | run the real job and wait; `--disable` for a benchmark |
| `pm dump-profiles --dump-classes-and-methods PKG` | profile as text, in `/data/misc/profman` |
| `pm art cancel ID` | stop a compilation |

: Commands of ART Service {#tbl-art-cmds}

In a product, `PRODUCT_DEXPREOPT_SPEED_APPS` compiles chosen applications at build time, a profile can be given to a
module in `Android.bp`, and `WITH_DEXPREOPT` controls the whole mechanism [@art-configure-doc].

### The boot image and odrefresh {#sec-art-bootimage}

The class path of every process begins with the [boot class path]{.idx key="boot class path"}, 52 JARs here: the core
libraries, the framework, and the JARs of the modules. Loading and initializing their classes in each process would take
seconds. The [boot image]{.idx key="boot image (ART)"} avoids it: `boot*.art` in `/system/framework/x86_64/` contains the
objects `Class`, `ArtMethod` and `String` as they are in memory, at the address where they will be mapped, and
`boot*.oat` the machine code. ART maps them, relocates them once at a random address, and the zygote gives them to all
its children ([chapter 29](#ch-zygote)). The numbers `i;14` and `i;38` in the header above are the two images of this
device: the 14 JARs of ART and of the platform, then an extension for the 38 JARs of the updatable modules.

A module may be updated without the system partition. Its precompiled code is then wrong. At each boot, before the zygote,
`init` starts `odsign`, which runs [odrefresh]{.idx key="odrefresh"}. This program compares the versions and checksums of the
APEXes and a list of properties with those used for the existing files. If something changed, it compiles the boot
image and the JARs of `system_server` again into `/data/misc/apexdata/com.android.art/dalvik-cache`.
[odsign]{.idx key="odsign"} then protects the result with `fs-verity` and signs the list of digests with a key of the
Keystore that can only be used early in the boot (`MAX_BOOT_LEVEL=30`): code on `/data` that will run in the zygote must
not be replaceable by a compromised process. When nothing changed, as here, only `cache-info.xml` is written and the files of `/system`
are used. Note the two properties that `init.rc` waits for: `odsign.key.done`, `odsign.verification.done`.

## The garbage collector {#sec-art-gc}

### Which collector runs {#sec-art-gc-which}

Books and web pages describe a *Concurrent Copying* collector with read barriers. Ask the device:

```console
# logcat -d | grep 'Using .* GC'
... I zygote64: Using generational CollectorTypeCMC GC.
```

The collector of today is [Concurrent Mark-Compact]{.idx key="garbage collector!Concurrent Mark-Compact"} (CMC),
built on the Linux system call `userfaultfd()`. The choice is made at the start of the runtime
(`ShouldUseUserfaultfd()` in `runtime/gc/collector/mark_compact.cc`): the kernel must support the feature, and a property must
allow it, `ro.dalvik.vm.enable_uffd_gc`, set by the build. Otherwise ART falls back on Concurrent Copying (CC). The code compiled by dex2oat is
not the same, because CC needs a *read barrier*, an additional test at each load of a reference: this is the
reason for the line `concurrent-copying = false` in the header of the OAT file.

| Collector | Compacts | Cost for the program | State in Android 17 |
|---|---|---|---|
| Mark-Sweep (MS, CMS) | no | short pauses, fragmentation | in the source, for tests |
| Semi-Space (SS) | yes | everything stops | in the source, for tests |
| Concurrent Copying (CC) | yes | read barrier at each load, second copy of the heap | when `userfaultfd` is missing |
| Concurrent Mark-Compact (CMC) | yes, in place | page faults during the compaction | default |

: Collectors in runtime/gc/collector {#tbl-art-gc}

### How CMC works {#sec-art-gc-cmc}

Objects of ordinary size are allocated in one region, the *moving space*, by incrementing a pointer in a buffer that
belongs to the thread (TLAB): no lock, a few instructions. Objects never move alone; from time to time the collector slides all the
living ones towards the start. The sequence is that of `MarkCompact::RunPhases()`:

1. **Marking**, concurrent. Starting from the roots (stacks, static fields, JNI references), the collector marks the reachable
   objects while the program runs. Writes made meanwhile are found with the [card table]{.idx key="card table"}: each write of a
   reference marks the 1 KB zone of the object as dirty.
2. **Marking pause.** All threads stop for the last dirty cards and the stacks.
3. **Reclaim**, concurrent: weak references, unused classes. The new address of each object is computed from the bitmap of living words.
4. **Compaction pause.** The pages of the moving space are moved aside with `mremap()`, the empty range is registered
   with [userfaultfd]{.idx key="userfaultfd()"}, and the roots receive the *new* addresses.
5. **Compaction**, concurrent. The threads run again and only know the new addresses. The collector fills the pages one
   by one: it copies the living objects and corrects their references. A thread that touches a page not yet filled receives a fault
   (`SIGBUS`), and compacts this page itself in the handler.

So the price of moving is paid by a fault on a few pages, during a short time, and not by a test at each read. The collector is also
*generational*: a *young* collection treats only the objects allocated since the last one, since most of them die
young; the others are collected by full collections, less often.

`kill -3` (`SIGQUIT`) asks a process for its state, stacks and statistics of the collector, in `/data/anr/`. Extract for `system_server` after 18 minutes:

```text
Zygote loaded classes=22394 post zygote classes=14069
JNI: CheckJNI is off; globals=1218 (plus 845 weak)
Heap: 24% free, 31MB/41MB
concurrent mark compact paused: Sum: 13.179ms ... Avg: 599.045us Max: 1622us
young concurrent mark compact paused: Sum: 17.987ms ... Avg: 817.590us Max: 3459us
Total time spent in GC: 1.321s
Total bytes allocated 305MB
Total blocking GC count: 0
```

Pauses below 4 ms, no thread ever blocked. When a frame is late, the collector is rarely the culprit; an
excessive number of allocations is, because it brings the collections closer.

### When it runs, and the settings {#sec-art-gc-heap}

The heap grows in steps. A concurrent collection begins when the allocations approach the current *footprint*; the
footprint is then set again according to the living bytes. Android 17 adds a trigger based on time (flag
`enable_time_based_gc_triggering`, class `TimeBasedGcTrigger`): it weighs the memory that is retained and for how long against the CPU cost of a
collection. When an application becomes cached, the system may ask for a collection before it freezes the process.
Native memory attached to Java objects (bitmaps) also counts, through `NativeAllocationRegistry`.

| Property | Meaning | Here |
|---|---|---|
| `dalvik.vm.heapstartsize` | first footprint | 8m |
| `dalvik.vm.heapgrowthlimit` | maximum of an ordinary application | 192m |
| `dalvik.vm.heapsize` | maximum with `android:largeHeap="true"`, and of `system_server` | 512m |
| `dalvik.vm.heaptargetutilization` | wanted ratio of living bytes to the footprint | 0.75 |
| `dalvik.vm.heapminfree`, `heapmaxfree` | bounds of the free space after a collection | 512k, 8m |

: Properties of the Java heap {#tbl-art-heap}

An allocation that fails after a full collection throws `OutOfMemoryError`. This limit concerns the Java heap of one process: it is unrelated to the
memory of the device, which [chapter 32](#ch-memory) treats.

## JNI: the border between Java and C {#sec-art-jni}

The [Java Native Interface]{.idx key="JNI (Java Native Interface)"} is how the framework reaches the native layer:
`frameworks/base/core/jni/` and `frameworks/base/services/core/jni/` contain hundreds of files such as `android_util_Binder.cpp`,
one per Java class with `native` methods. A class loads its library with `System.loadLibrary()`; the
function `JNI_OnLoad()` of the library gives the runtime a table of names, signatures and pointers:

```{.cpp include="21-jni/jni/bench.cpp" snippet="register"}
```

Without a table, ART searches a symbol named `Java_package_Class_method` at the first call. The table is faster and fails early. The
first argument of a native method is a `JNIEnv *`, valid for *this thread only*, the second is the object or the class.

A native function receives [references]{.idx key="JNI (Java Native Interface)!references"}, not addresses, since the collector moves the objects:

| Reference | Valid until | Limits |
|---|---|---|
| local | the return of the native method, or `DeleteLocalRef()` | grows as needed |
| global (`NewGlobalRef()`) | `DeleteGlobalRef()` | 51200 per process, then abort |
| weak global | the object is collected | 51200 per process |
| critical array access | the matching `Release` | blocks the moving collector: keep it short |

: References in native code {#tbl-art-refs}

```{.cpp include="21-jni/jni/bench.cpp" snippet="refs"}
```

The last line is `GetPrimitiveArrayCritical()`, which gives the address of the elements themselves. The two classic faults come from this table: a local reference kept in a static variable, which designates another object later, and a global
reference never deleted, until the 51200 are used. In `system_server`, that second fault restarts the framework; the dump of `SIGQUIT` gives the current count (`globals=1218`), and
`dumpsys meminfo` too. An exception raised by a JNI call does not interrupt the C code: it stays pending, and most JNI functions are forbidden
until the function returns or calls `ExceptionClear()`. [CheckJNI]{.idx key="CheckJNI"} verifies all this and aborts with an explanation; it is active for
debuggable applications, and for everything after `setprop dalvik.vm.checkjni true` and a restart of the framework.

Each call changes the state of the thread from *Runnable* to *Native*, so that a collection does not wait for a thread blocked in `read()`. For a function that lasts some nanoseconds this
transition is the largest part of the cost. Two annotations remove it, public since Android 14:

```{.java include="21-jni/src/org/example/jnibench/Main.java" snippet="natives"}
```

The example `21-jni` measures two million calls of the same addition:

| Method | Per call | What is skipped |
|---|---|---|
| ordinary `native` | 18.8 ns | |
| `@FastNative` | 4.5 ns | the change of state of the thread |
| `@CriticalNative` | 1.8 ns | also `JNIEnv`, the class, and the frame of references |

: Cost of a native call, measured by examples/21-jni in the virtual device {#tbl-art-jni}

During a fast or critical method the collector cannot suspend the thread, hence *every* thread waits if the method lasts. The rule: no lock, no input or output, no loop of
unknown length.

A last detail surprises those who come from Linux: an application cannot open any library. [libnativeloader]{.idx key="libnativeloader"} creates for each class loader a namespace of the
dynamic linker ([chapter 22](#ch-bionic)) that contains the libraries of the APK and those of `/system/etc/public.libraries.txt`, and nothing else.

## Hidden interfaces {#sec-art-hidden}

The framework contains far more public classes and methods, in the sense of Java, than the SDK documents. Those marked `@hide` are absent from `android.jar`, but an application could reach them by
reflection. ART refuses it since Android 9 [@android-nonsdk]. During the build, the tool `hiddenapi` writes a flag for each member of the boot class path in its DEX file (section
`hiddenapi_class_data`): `sdk`, `unsupported` (allowed), `blocked`, or `max-target-o`, `p`, `q`, `r`, `s` (blocked for applications that target a later version). The lists are in
`frameworks/base/boot/hiddenapi/`. At the resolution of a member by reflection, JNI or linking, `hiddenapi::ShouldDenyAccessToMember()` compares the *domains* of the caller and of the
member: core platform, platform, application. A caller of the domain *platform* passes; code of an application gets the error of a member that does not exist, such as `NoSuchMethodException`.

Three things follow for a platform developer:

- The check is enabled by zygote, for applications. Applications signed with the platform key are exempted, and those of the system partitions that ask for it (`android:usesNonSdkApi`, or an entry in `hiddenapi-package-allowlist.xml`).
- `settings put global hidden_api_policy 1` only warns, for tests; delete the setting afterwards.
- Code that `app_process` starts is not checked at all.

## Java without an application: app_process {#sec-art-appprocess}

[app_process]{.idx key="app_process"} is a small native program (`frameworks/base/cmds/app_process/app_main.cpp`) that creates a runtime and calls either
`ZygoteInit` (this is how the zygote starts), or `RuntimeInit`, which calls the `main()` of a class. The class is found through the variable `CLASSPATH`. Several commands of Android are such programs:

```bash
#!/system/bin/sh
export CLASSPATH=/system/framework/abx.jar
exec app_process /system/bin com.android.commands.abx.Abx "$0" "$@"
```

The example `21-app-process` builds one: no manifest is read, no component exists, nothing is installed. It is the best way to try an interface of the framework, since the process has the identity and the permissions of
its caller, `shell` for `adb`:

```{.java include="21-app-process/src/org/example/apptool/Main.java" snippet="binder"}
```

The command `watch` registers a callback in ActivityManager and prints what it receives on its Binder threads. This is a complete daemon in Java, that `init` could start with a `service` line:

```console
$ /data/local/tmp/apptool watch 12
watching
  2147 ms    6537 com.android.calendar         started, uid 10069
  2172 ms    6537 com.android.calendar         has the foreground
  7448 ms    6537 com.android.calendar         died
```

::: {.history title="From the 2014 course"}
`am`, `pm` and `input` were Java programs of this kind, and each call paid for the start of a runtime: about 0.4 s today still. They are now
scripts that call `cmd activity`, `cmd package`..., a native program that passes its arguments and descriptors to the service through one Binder transaction
([chapter 30](#ch-system-server)): 10 ms. `svc`, `content`, `sm`, `bmgr`, `uiautomator` and `am instrument` still use `app_process`.
:::

::: exercises
1. Run `examples/21-dex/dexread.py -m` on the sample and find the methods that it calls but does not define. Which index would an `invoke-virtual` to `println` contain?
2. Pull `framework.jar` and add up the `file_size` of its logical DEX. Which part is larger than the others, and why?
3. Choose an application, note `pm art dump`, start it, use it for a minute, then run `pm compile -r bg-dexopt PKG`. Which files appeared, and what does the state say? Give it back its first state.
4. Send `SIGQUIT` to SystemUI and find in the trace: the number of classes that it owes to the zygote, the longest pause, and the number of global references.
5. Add to `21-jni` a native method that keeps a local reference in a static variable and uses it at the next call. What happens without, then with `-Xcheck:jni`?
6. Write with `21-app-process` a command that prints the state of the battery with `ServiceManager` and `IBatteryPropertiesRegistrar`, without a `Context`.
7. A product ships SystemUI with the filter `speed` and its users complain after each update of a Mainline module. Explain what happens to the machine code, and the two mechanisms that repair it.
:::

## Going further {#sec-art-further}

`art/libartservice/service/README.md` and `art/artd/README.md` describe the current design better than any web page. The comments of `mark_compact.h` explain the collector. The specification of DEX [@art-dex-format]
and of the bytecode [@art-bytecode] are complete. To look at the machine code of a method, use `oatdump --oat-file=... --class-filter=... --method-filter=...`.
