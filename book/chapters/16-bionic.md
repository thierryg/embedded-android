# Bionic: the C Library and the Linker {#ch-bionic}

Every native program of Android, and every application through its runtime, uses the same few libraries: `libc`, `libm`, `libdl`, and the program
that assembles them, the dynamic linker. Together they are called [Bionic]{.idx key="Bionic"}. They are not the GNU libraries, and the differences
explain why a program written for a Linux distribution does not start, why a library that exists is "not found", and why a bug that went unnoticed
elsewhere stops the process here. This chapter shows these differences on the device.

## One library for the whole system {#sec-bionic-overview}

Bionic was written for Android for three reasons: a license without obligations for the applications (BSD, not LGPL), a small size, and
fast threads for a system in which each process has dozens. The size matters less today; the control does not. The
team of Android can add a check to `malloc()` and be sure that the whole system uses it.

```{.stack caption="The parts of Bionic and what is above and below" #fig-bionic-stack}
Applications [blue]: Java and Kotlin | NDK libraries of the application
Native programs [green]: HALs, daemons, `app_process64`, `toybox`
Bionic [orange]: `libc.so` | `libm.so` | `libdl.so` | `linker64`
-- system calls --
Kernel [gray]: Linux
```

The libraries are not in `/system`. They are in an [APEX]{.idx key="APEX!com.android.runtime"}, `com.android.runtime`, and `/system` contains links:

```console
$ adb shell ls -l /system/lib64/libc.so /system/bin/linker64
/system/lib64/libc.so -> /apex/com.android.runtime/lib64/bionic/libc.so
/system/bin/linker64 -> /apex/com.android.runtime/bin/linker64
```

This creates a problem at boot: which linker starts the program that mounts the APEXes? A second copy, called
[*bootstrap*]{.idx key="Bionic!bootstrap"}, waits in `/system/bin/bootstrap` and `/system/lib64/bootstrap`. `init` starts the first services with it, as [chapter 18](#ch-init)
describes. When a program fails before `apexd` is ready, look for this difference first.

Three properties are particular:

- **One file for threads.** There is no `libpthread`, `librt`, or `libresolv`: everything is in `libc.so`. The option `-lpthread` of an old Makefile fails
  with the NDK: *"unable to find library -lpthread"*. Remove it.
- **Symbols with versions by API level.** A program compiled for level 35 can use the functions that level 35 has. The headers contain `__INTRODUCED_IN(36)`, and the
  compiler refuses a call that is too new. The file `libc/libc.map.txt` lists all of them.
- **The kernel interface is part of it.** The headers of Bionic contain a cleaned copy of the headers of Linux.

::: {.history title="From the 2014 course"}
The course devoted about fifteen slides to glibc, uClibc, and BusyBox, the usual pieces of an embedded Linux, and one to "Bionic, the libc from BSD", which it described as a library outside POSIX, with limited support for threads.
Large parts of it still come from the BSD systems, but the list of what is missing is short today. uClibc has been succeeded by uClibc-ng, and small systems now use
musl more often [@musl-diff]. BusyBox had never been part of Android: [chapter 23](#ch-daemons) presents toybox, which plays the same role.
The build variable `BUILD_TINY_ANDROID`, with which the course produced a system of 3 MB, no longer exists. The smallest
system that Android builds today is Microdroid, for virtual machines ([chapter 52](#ch-avf)).
:::

## Bionic, glibc, and musl {#sec-bionic-compare}

The interface between a program and the kernel does not depend on the C library. A static program, compiled on a PC with glibc or musl for the right processor,
therefore *runs* on Android. What it can do is another question. The program `libc.c` of `examples/16-bionic` is compiled three times and executed on the
same device:

| Question | Bionic | glibc 2.35, static | musl 1.2.6, static |
|:-------------------------------------|:--------------------|:--------------------|:--------------------|
| `getpwuid(1000)` | `system` | unknown | unknown |
| `getpwuid(1010123)` | `u10_a123` | unknown | unknown |
| address of a name of the Internet | yes | *Temporary failure* | *Try again*, after 5 s |
| default stack of a thread | 992 KB | 8192 KB | 128 KB |
| `BUFSIZ` | 1024 | 8192 | 1024 |
| `setlocale(LC_ALL, "fr_FR.UTF-8")` | refused | refused, no file | accepted |
| time zone | the system property | UTC | UTC |
| static "hello" | 412 KB | 820 KB | 14 KB |

: The same source with three C libraries, on Android 17 {#tbl-bionic-compare}

The reasons are more instructive than the results:

- **Users.** Android has no `/etc/passwd` (the file is empty). Bionic contains the table of `android_filesystem_config.h`, and *computes* the names of the
  applications: 1010123 is the user 10 and the application 123.
- **Names.** There is no `/etc/resolv.conf`. `getaddrinfo()` of Bionic sends its question to `netd` through the socket `/dev/socket/dnsproxyd`, because the answer
  depends on the network that the application uses, on the VPN, and on the private DNS ([chapter 44](#ch-connectivity)).
- **Time.** `/etc/localtime` is missing. The zone is the property `persist.sys.timezone`, and the data are in an APEX.
- **Files at other places.** `/bin` is a link to `/system/bin`, there is no `/lib64` and thus no `ld-linux-x86-64.so.2`: a *dynamic* glibc program fails with
  *"No such file or directory"*, a message that speaks of its interpreter, not of the program.

What does Bionic lack? The file `docs/status.md` gives the list: `<aio.h>`, `<wordexp.h>`, `pthread_cancel()`, robust mutexes, the locales, and what SELinux would forbid anyway, such as `shm_open()`.
The replacements are `memfd_create()` for shared memory, a flag for the end of threads, and ICU for the languages. The same file lists what each version added: `qsort_r()` and
`mseal()` in level 36, `sched_setattr()` in level 37.

::: tip
To use a Linux tool on a device for an hour, compile it statically with musl or with the NDK. To *deliver* it, compile it with the NDK or in the source tree. Only then does it use the network of the user, the accounts,
and the protections of the memory, and only then does `debuggerd` show its functions.
:::

## Before main() {#sec-bionic-start}

A program is not started by its own code. The kernel maps the file, finds in it the name of an interpreter, and starts this one:

```console
$ llvm-readelf -l bin/libc
  INTERP         0x0002a8 ... [Requesting program interpreter: /system/bin/linker64]
  LOAD           0x000000 0x0000000000000000 ... R   0x4000
  LOAD           0x0009a0 0x00000000000049a0 ... R E 0x4000
  LOAD           0x000df0 0x0000000000008df0 ... RW  0x4000
  GNU_RELRO      0x000df0 0x0000000000008df0 ... R   0x1
```

The [linker]{.idx key="Linker"} (`bionic/linker/linker_main.cpp`) then makes the process, in this order: it reads its configuration, loads the libraries that the program needs and the ones
that these need, writes the addresses in their tables (*relocation*), protects the tables, calls the constructors, and jumps to `_start`. The variable `LD_DEBUG` shows it:

```console
$ adb shell LD_DEBUG=statistics,timing /system/bin/true
[ Android dynamic linker (x86_64) ]
[ Linking executable "/system/bin/toybox" ]
[ Reading linker config "/linkerconfig/ld.config.txt" ]
[ Using config section "system" ]
[ opening libcrypto.so from namespace (default) ]
...
LINKER TIME: /system/bin/true: 18860 microseconds
RELO STATS: /system/bin/true: 4009 abs, 1100 rel, 4009 symbol (489 cached)
[ Jumping to _start (0x5e7d02124000)... ]
```

Even the command `true` loads ten libraries and looks up 4009 symbols, because `toybox` contains all the commands. (The time includes the writing of this trace.) `ldd` gives the list, and
`LD_SHOW_AUXV=1` prints what the kernel told the program: the size of the pages, the processor, the address of the vDSO. The configuration has details that differ from other systems:

- The binding is always immediate (`BIND_NOW`): there is no lazy resolution of functions. A missing symbol is an error at the start, not a surprise in the middle of the night.
- The relocations are compressed (section `.relr.dyn`), since they were a visible part of the size of the libraries.
- `libc.so` loads one more library, `libnetd_client.so`, which redirects `connect()` and `getaddrinfo()` towards `netd`.
- The C++ library is `libc++`, from LLVM. The one of the system is private: an application packs its own copy, `libc++_shared.so`, or links it statically.

This work costs time in each process. It explains why `zygote` does it once for all applications ([chapter 29](#ch-zygote)), and why a script that calls 500 small programs is slow.

### When a program does not start {#sec-bionic-errors}

The linker gives short messages. We provoked each of these on the device:

| Message | Cause | Remedy |
|:-----------------------------------------------|:---------------------------|:-----------------------------|
| `No such file or directory`, but the file exists | its interpreter does not exist: a glibc program | compile with the NDK, or statically |
| `Android only supports position-independent executables (-fPIE)` | option `-no-pie`, or a very old program | remove the option |
| `CANNOT LINK EXECUTABLE ...: library "libextra.so" not found: needed by main executable` | not in the search path of the namespace | install it with the program, or link it statically |
| `cannot locate symbol "extra" referenced by ...` | library found, but of another version | check the API level, the order of the directories |

: The messages of the linker {#tbl-bionic-errors}

For a test, `LD_LIBRARY_PATH` adds a directory. It is ignored when the program changes its rights at start (`AT_SECURE`), which is the case of all the services that `init` starts in a new SELinux domain.

## System properties {#sec-bionic-properties}

[Properties]{.idx key="System properties!in Bionic"} are the configuration mechanism of Android; [chapter 19](#ch-initrc) explains their use and their rules. Their *reading* is a function of
Bionic, and it is remarkable: it makes no system call.

`init` creates in `/dev/__properties__` one file for each SELinux label (about 400 on our device), and every process maps them in read-only memory. A property is a structure `prop_info`: a serial number of
32 bits, a value of up to 91 characters, and the name. The writer copies the old value to a reserve area, makes the serial number odd, changes the value, and makes the number even again. A reader that finds an odd number reads the
reserve; one that sees the number change begins again. Reading therefore costs some accesses to memory, and never blocks.

```c
#include <sys/system_properties.h>

const prop_info *info = __system_property_find("sys.boot_completed");
__system_property_read_callback(info, print, NULL);     /* any length, no copy limit */
__system_property_wait(info, serial, &serial, NULL);    /* sleeps in a futex until a change */
__system_property_set("debug.opal.level", "3");         /* a message to init on a socket */
```

Only `init` can write in these files. `__system_property_set()` sends a request on `/dev/socket/property_service`, and `init` checks the label of the
sender. A property that starts with `ro.` can be longer than 91 characters: use the callback, not the old `__system_property_get()`.

## The linker and its namespaces {#sec-bionic-namespaces}

On a Linux distribution, a library is found if it is in one of the directories of the configuration. On Android the answer also depends on *who asks*. Two reasons make this
necessary. The system and the vendor image are updated separately and may both contain a `libutils.so`, in two incompatible versions. And an application must not use
the private libraries of the system, since the next version will change them.

The linker therefore supports [namespaces]{.idx key="Linker!namespace"}: groups of libraries, each with its search paths, and *links* to other groups that let some names pass. The file
`/linkerconfig/ld.config.txt` describes them. It is not in an image: at boot, the program [`linkerconfig`]{.idx} generates it from the APEXes and
partitions that it finds. On our device it has 3577 lines.

Its first part associates the *directory of the executable* with a section:

```
dir.system = /system/bin/
dir.vendor = /vendor/bin/
dir.vendor = /data/local/tests/vendor
dir.unrestricted = /data/local/tmp
```

Each section then describes its namespaces. For a vendor process (the list of libraries is cut):

```
[vendor]
additional.namespaces = com_android_adbd,com_android_art,com_android_compos,...
namespace.default.isolated = true
namespace.default.search.paths = /odm/${LIB}
namespace.default.search.paths += /vendor/${LIB}
namespace.default.links = rs,system,com_android_virt,com_android_tethering,...
namespace.default.link.system.shared_libs = libEGL.so:libGLESv2.so:libbinder_ndk.so:libc.so:...
```

`isolated` means that the linker refuses a file outside of the permitted directories, even if `dlopen()` receives its complete path.

![Two processes, two views of the libraries. An arrow lets only the names on its label pass](figures/ch16-namespaces.pdf){#fig-bionic-namespaces width=98%}

The test copies the same program into three directories and executes it. It tries to load ten libraries:

```{.c include="16-bionic/namespaces.c" snippet="load"}
```

| `dlopen()` of | in `/data/local/tests/system` | in `/data/local/tests/vendor` |
|:-----------------------|:-------------------------------|:------------------------------|
| `libc.so` | APEX `com.android.runtime` | APEX `com.android.runtime` |
| `libbinder_ndk.so`, `liblog.so`, `libselinux.so` | `/system/lib64` | `/system/lib64` |
| `libbinder.so`, `libutils.so` | `/system/lib64` | `/vendor/lib64` |
| `libdrm.so` | `/system/lib64` | `/vendor/lib64` |
| `libandroid.so` | `/system/lib64` | not found |
| `libnetd_resolv.so` | APEX `com.android.tethering` | not found |

: The same call, two results {#tbl-bionic-dlopen}

The libraries of the second line are the [LLNDK]{.idx}: the short list with a stable interface that the vendor image may take from the
system. `libbinder.so` has the same name on both sides, but the vendor process loads its own copy.

::: note
Until Android 14, a third set existed, the [VNDK]{.idx}: about a hundred system libraries that were kept in several versions for older vendor images. It is deprecated since
Android 15 [@aosp-vndk]: a vendor library that is not in the LLNDK is now simply installed in `/vendor`. The APEXes `com.android.vndk.v31` to
`v34` that you see in `/apex` serve the vendor images of these versions, and only them.
:::

**Applications.** Each application receives a namespace of its own, created by `libnativeloader`, with its directory and links to the public libraries: the list
`/system/etc/public.libraries.txt`, plus the ones that a vendor adds in `public.libraries-*.txt`. Another name gives the message that every NDK developer
knows, *"library "libutils.so" not found"* or *"is not accessible for the namespace"*, although the file exists.

**The GPU.** An application must load the library of the graphics driver, which is in `/vendor`. The namespace `sphal` exists for this. The loaders of EGL and Vulkan call
`android_load_sphal_library()`, so the driver finds its own dependencies in `/vendor` while the application keeps the ones of the system in the same process.

To diagnose: `ldd` works on the device; the property `debug.ld.app.NAME`, with the value `dlopen,dlerror`, traces the linker for an application, and
`LD_DEBUG` does the same for a native program. Look for the *section* first: the program that worked in `/data/local/tmp` is in the section `unrestricted`, and the one in
`/vendor/bin` in the section `vendor`.

### Sharing relocated data {#sec-bionic-relro}

After it loads a library, the linker writes the real addresses in some tables, then protects these pages: this is the segment [RELRO]{.idx}. As the pages are modified, each process has
its own copy. For most libraries, `zygote` solves the problem: the libraries are loaded once, and the children share the pages ([chapter 29](#ch-zygote)). WebView
is too large for this method, and it is updated independently. Its library is loaded at an address that `zygote` has reserved in all processes; a special process relocates it once and writes the
result in a file, which the others map with `android_dlopen_ext()` and the flag `ANDROID_DLEXT_USE_RELRO`:

```console
$ adb shell su root ls -l /data/misc/shared_relro
-r--r--r--  1 shared_relro shared_relro 5218304 2026-12-24 16:17 libwebviewchromium64.relro
```

Five megabytes are thus shared by all the applications that show a web page.

## A memory allocator that suspects {#sec-bionic-memory}

`malloc()` is implemented by [Scudo]{.idx}, an allocator that comes from the LLVM project and is designed to resist attacks [@aosp-scudo]. Each block has
a header with a checksum, blocks of different sizes live in different regions, and the order of the addresses is random. It finds errors only when the block is freed, but it costs little enough to be active everywhere.

```{.c include="16-bionic/mistakes.c" snippet="heap"}
```

The two functions stop the process, with these messages in the log:

```
Scudo ERROR: invalid chunk state when deallocating address 0x...
Scudo ERROR: corrupted chunk header at address 0x...: most likely due to memory corruption
```

With glibc, the second program often continues, with a corrupted heap. Scudo is the first of several tools, from the cheapest to the most precise:

| Tool | Finds | Cost | Where |
|:-------------------|:---------------------------------|:------------------------|:-----------------------------|
| Scudo | corruption, seen by `free()` | small | always active |
| GWP-ASan | overflow, use after free, at the exact instruction | very small: 1 allocation in 2500 | 1 process in 128, at random |
| [MTE]{.idx}, asynchronous | the same, for every block, without the exact place | small | arm64 with the hardware |
| MTE, synchronous | the same, with the exact place | moderate | the same, for sensitive processes |
| [HWASan]{.idx} | the same, and the stack | CPU × 2, memory + 10 to 35% | special arm64 builds |

: The detection of memory errors {#tbl-bionic-memory-tools}

MTE (Memory Tagging Extension) is a function of recent Arm processors: the memory has a tag of 4 bits for each 16 bytes, a pointer carries the same tag in its high bits, and the processor compares them at each access.
Scudo changes the tag at each `malloc()` and `free()`. An application asks for it with `android:memtagMode` in its manifest. Our virtual device is an x86-64: it has neither MTE nor HWASan, and we could not
test the last three lines. The memory of the system as a whole is the subject of [chapter 32](#ch-memory).

::: warning
Scudo keeps freed memory for a while to serve the next requests. A program that is measured by its RSS seems to leak. `mallopt(M_PURGE, 0)` gives the pages back, and `M_DECAY_TIME` sets how long
they wait. For large blocks, `malloc()` calls `mmap()` each time: [chapter 24](#ch-binder) measures the effect on large Binder calls.
:::

### Descriptors and strings {#sec-bionic-fdsan}

Closing a file descriptor twice is worse than it seems. Between the two calls, another thread may have received the same number: the second call closes *its* file. The [fdsan]{.idx} of Bionic gives
an owner to each descriptor. `fopen()`, `opendir()`, and the `unique_fd` of C++ mark theirs, and a `close()` from someone else stops the process since API level 30:

```{.c include="16-bionic/mistakes.c" snippet="fdsan"}
```

```
fdsan: attempted to close file descriptor 3, expected to be unowned, actually owned by
FILE* 0x73c4fea0a0e8
```

In your own classes, use `android_fdsan_exchange_owner_tag()` and `android_fdsan_close_with_tag()`. [FORTIFY]{.idx} works at compile time and at run time: the compiler gives the size of the destination to functions such as
`memcpy()` when it knows it.

```
FORTIFY: memcpy: prevented 25-byte write into 8-byte buffer
```

### From the signal to the list of calls {#sec-bionic-unwind}

All these errors end in `abort()`, and a wrong pointer ends in `SIGSEGV`. The linker has installed a handler for these signals before `main()`. It starts another program, `crash_dump64`,
which attaches to the process with `ptrace()` and rebuilds the list of calls of each thread. This operation, the [unwinding]{.idx key="Stack!unwinding"}, is the work of `libunwindstack`:

- For C++ and Rust, the tables `.eh_frame` of each library say, for each address, where the registers of the caller were saved. The compiler generates them even without debugging
  information; they make about a tenth of the size of a library, and `strip` keeps them.
- For the code that ART compiles while an application runs, there is no file. ART keeps a list of small ELF images in memory (`JitDebug.h`), and the library reads it.
- For interpreted Java code, it finds the `.dex` file and the instruction (`DexFile.h`).

A stack can thus mix native, compiled, and interpreted frames. The names of the functions need the symbols: the libraries of a product contain a compressed table, `.gnu_debugdata`, or only the
addresses, which `llvm-symbolizer` translates on the PC. The result is a [tombstone]{.idx} ([chapter 61](#ch-debugging)).

## Pages of 16 KB {#sec-bionic-pages}

Arm processors can manage the memory by pages of 4, 16, or 64 KB. With [16 KB pages]{.idx key="Page size!16 KB"}, the processor needs four times fewer entries for the same memory, and the documentation announces
applications that start 3% faster on average under memory pressure and a boot 8% shorter, for a little more memory [@android-page-sizes]. Since Android 15 the same system image works on both kinds of kernel:

```console
$ adb shell getconf PAGE_SIZE; adb shell getprop ro.product.cpu.pagesize.max
4096
16384
```

The property says that the programs of the system are *aligned* for 16 KB, although our kernel uses 4 KB. What must change in your code?

1. The constant `PAGE_SIZE` does not exist any more in such a build. Ask `getpagesize()`.
2. The segments of each ELF file must be aligned on 16 KB: `-Wl,-z,max-page-size=16384`, the default of the NDK since r28 and of the platform.
3. Libraries that an APK stores without compression must be aligned in the ZIP file: `zipalign -P 16`.
4. Offsets given to `mmap()`, sizes of shared memory, and guard pages are multiples of the real size.

The tool `elfalign` of the example, in Python and in shell, checks the second point:

```console
$ ./elfalign.sh bin/libc bin/libc-4k
 16384  bin/libc: 16 KB pages: yes
  4096  bin/libc-4k: 16 KB pages: NO
```

A kernel with 16 KB pages cannot map the second file, because the end of a segment and the beginning of the next one, with different permissions, are in the same page. For old applications, the
linker has a compatibility mode (`linker_phdr_16kib_compat.cpp`), which copies the file into anonymous memory; the user sees a warning. It wastes memory, and it is meant for applications, not for the
vendor image. On a kernel with 4 KB pages, the alignment leaves holes in the address space, which `/proc/PID/maps` shows as `[page size compat]`.

::: exercises
1. Compile `hello.c` dynamically with the compiler of your PC, copy it to the device, and execute it. Explain the message, then make the program work without recompiling it.
2. Create the directory `/data/local/tmp/isolated` and execute a copy of `namespaces` there. Which libraries does it still find? Find the reason in `ld.config.txt`.
3. A vendor program that loads `libgui.so` works when started by hand from `/data/local/tmp`, and fails as a service from `/vendor/bin`. Why?
4. Write a program that waits for the change of a property with `__system_property_wait()`. Compare the system calls that it makes, seen by `strace`, with a loop that reads the property every 100 ms.
5. Modify `heap_overflow()` so that it writes one byte after 100. Does Scudo see it? Explain with the sizes of the blocks.
6. Check with `elfalign.sh` all the libraries of an APK that you use. What must its author do?
7. Give two reasons to not install a static glibc program in a product.
:::
