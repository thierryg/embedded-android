---
title: Native code and crashes
subtitle: NDK, lldb, ndk-stack, debuggerd, sanitizers
version: Android 17, December 2026
number: 12
size: 8.2
---

## Compile with the NDK

| Command | Meaning |
|---|---|
| `$N/bin/aarch64-linux-android29-clang -o x x.c` | `N=$NDK/toolchains/llvm/prebuilt/linux-x86_64` |
| `clang --target=aarch64-linux-android29` | the same, with the target as an option |
| `aarch64 armv7a i686 x86_64 riscv64` | first word; for `armv7a`: `-linux-androideabi29` |
| `29` | `minSdkVersion`: functions that exist from this version |
| `-static-libstdc++`, `-lc++_shared` | C++ library: inside, or packed with the application |
| `-llog`, `-landroid`, `-lbinder_ndk` | libraries of the system |
| `-Wl,-z,max-page-size=16384` | 16 KB pages: default since r28 |
| `-Wl,--build-id=sha1`, `-g` | identify the file; symbols |

```
T=$NDK/build/cmake/android.toolchain.cmake
cmake -B build -G Ninja -DCMAKE_TOOLCHAIN_FILE=$T \
  -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-29 \
  -DANDROID_STL=c++_static
```

| Command | Meaning |
|---|---|
| `ndk-build NDK_PROJECT_PATH=.` | `jni/Android.mk`, `jni/Application.mk` |
| `make CC=$N/bin/aarch64-linux-android29-clang` | also `AR=llvm-ar`, `STRIP=llvm-strip` |
| `./configure --host=aarch64-linux-android` | with the same variables |
| `cargo ndk -t arm64-v8a build` | Rust |

## Look at a file

| Command | Meaning |
|---|---|
| `llvm-readelf -d F` | libraries it needs, `SONAME`, `RUNPATH` |
| `llvm-readelf -lW F \| grep LOAD` | alignment: `0x4000` for 16 KB pages |
| `llvm-readelf -n F` | build ID, version of Android and of the NDK |
| `llvm-nm -D --undefined-only F` | functions it needs |
| `llvm-objdump -d F`, `llvm-size F` | code; sizes |
| `llvm-strip --strip-unneeded F` | remove the symbols: keep a copy |

## Run it

| Command | Meaning |
|---|---|
| `adb push x /data/local/tmp/` | the only directory where the shell may execute |
| `LD_LIBRARY_PATH=/data/local/tmp ./x` | your libraries |
| `linker64 --list ./x` | libraries, as `ldd` |
| `LD_DEBUG=1 ./x` | what the linker does (`logcat -s linker`) |
| `/linkerconfig/ld.config.txt` | what each namespace may load |

## Read a tombstone

```
signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0x0
    #00 pc 0000000000001a2c  /vendor/bin/opald (Opal::set+28)
        (BuildId: 9c1f...)
```

| Element | Meaning |
|---|---|
| `SIGSEGV` | `MAPERR`: no memory there; `ACCERR`: no right; near 0: null pointer |
| `SIGABRT` | the program stopped itself: read `Abort message` |
| `SIGILL`, `SIGTRAP` | `__builtin_trap()`, sanitizer; `SIGSYS`: seccomp |
| `SEGV_MTESERR`, `SEGV_MTEAERR` | memory tagging: synchronous, asynchronous |
| `pc` | offset in the file: this is what the tools want |
| `BuildId` | the file with symbols must have the same |

| Command | Meaning |
|---|---|
| `ls /data/tombstones` | also in a bug report, and `dumpsys dropbox` (root) |
| `ndk-stack -sym DIR < logcat.txt` | names and lines; DIR has the files with symbols |
| `stack < tombstone` | the same, in the tree, after `lunch` |
| `llvm-symbolizer --obj=F 0x1a2c` | one address; also `llvm-addr2line -Cfe F` |
| `pbtombstone F.pb` | text of a tombstone in protobuf |

## A living process

| Command | Meaning |
|---|---|
| `debuggerd -b PID` | stacks of all threads (root) |
| `debuggerd PID` | complete tombstone, without a crash |
| `debuggerd -j PID`, `kill -3 PID` | stacks of the Java threads, in `/data/anr` |
| `cat /proc/PID/task/*/wchan` | where the threads wait in the kernel (root) |
| `strace -f -p PID` | system calls (root) |

## lldb

| Command | Meaning |
|---|---|
| `ndk-lldb` | for a debuggable application, from its project |
| `lldbclient.py -n opald` | in the tree: starts the server, finds the symbols |
| `lldbclient.py -r /vendor/bin/opald ARGS` | starts the program |

```
adb push lldb-server /data/local/tmp/       # from the NDK
adb shell /data/local/tmp/lldb-server platform \
    --listen 'unix-abstract:///tmp/dbg' --server
lldb -o 'platform select remote-android' \
  -o 'platform connect unix-abstract-connect:///tmp/dbg'
```

| Command | Meaning |
|---|---|
| `file ./x`, `run`, `attach -p PID` | start or attach |
| `b file.cpp:42`, `b func`, `br list` | breakpoints |
| `c`, `n`, `s`, `finish` | continue, next, step, leave the function |
| `bt`, `bt all`, `f 3` | stack; all threads; choose a frame |
| `p x`, `fr v`, `x/8gx ADDR`, `re r` | variable, all locals, memory, registers |
| `w s v x` | stop when a variable changes |
| `image lookup -a ADDR` | what is at this address |
| `settings append target.source-map /old /new` | place of the sources |
| `process handle SIGSEGV -s false -p true` | ART uses this signal |

`setprop ctl.sigstop_on opald; start opald` stops a service before its first instruction: attach, then `c`.

## Find memory errors

| Tool | Meaning |
|---|---|
| HWASan | product `*_hwasan`; `sanitize: { hwaddress: true }`; NDK `-fsanitize=hwaddress` |
| MTE | Armv9: `setprop arm64.memtag.process.NAME sync`; `android:memtagMode="sync"` |
| GWP-ASan | samples allocations; `android:gwpAsanMode="always"` |
| UBSan | `-fsanitize=undefined`, `integer_overflow` |
| malloc debug | `setprop libc.debug.malloc.options "guard fill"` and `...program NAME` |
| `wrap.sh`, `setprop wrap.PKG "..."` | start an application with a tool |
| `cc_fuzz`, `-fsanitize=fuzzer` | give random data to a parser |

## Logs of the crash machinery

| Element | Meaning |
|---|---|
| `F DEBUG :` | text of the tombstone in logcat; `-b crash` |
| `setprop debug.debuggerd.wait_for_debugger 1` | crashing processes wait for a debugger |
| `tombstoned.max_tombstone_count` | how many files are kept |
