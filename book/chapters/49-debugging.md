# Debugging: Logs, Crashes, Debuggers {#ch-debugging}

A device comes back from a customer with the words "it stopped". Yours is on the desk, connected, and an application closes without
a message. Both cases need the same two answers before any tool: *what died, and where is the evidence?* Android is rather generous with
evidence, but it overwrites it: some of it lives two minutes. This chapter gives the method, then the
instruments: the log, the tombstones, the detectors of memory errors, the debuggers, the bugreport, and what remains of a kernel that panicked.

## What died, and where? {#sec-dbg-method}

![The first four questions](figures/ch49-method.pdf){#fig-dbg-method width=88%}

Ask the questions of the [figure](#fig-dbg-method) in this order. The later ones make no sense if an earlier one has the answer yes: an application
that "crashed" at the moment when the zygote restarted is a victim. One command per question:

```
$ adb shell uptime                                    # shorter than expected?
$ adb shell getprop sys.boot.reason                   # why did the device start?
$ adb shell su root ps -o PID,ETIME,NAME -p $(adb shell pidof system_server)
$ adb shell dumpsys activity exit-info                # why did each application end?
$ adb shell 'ls -lt /data/anr /data/tombstones'       # stacks of blocked and dead processes
```

If `system_server` is younger than the kernel by more than a minute, the framework restarted. The dates are important in all
that follows, and they are in the [table](#tbl-dbg-evidence): collect first what disappears first.

| Evidence | Where | Limit | After a reboot |
|---|---|---|---|
| Log buffers | memory of `logd` | 256 KB each on our device | lost |
| Tombstones | `/data/tombstones` | 32 files; 100 here | kept |
| Stacks of ANRs | `/data/anr` | 64 files | kept |
| DropBox: crashes, ANRs, `wtf` | `/data/system/dropbox` | 1000 entries, 3 days | kept |
| Ends of processes | `dumpsys activity exit-info` | 16 per package | kept |
| Log of the kernel and of `liblog` | memory zone, `/sys/fs/pstore` | 2 MB here | only after a *warm* restart |
| Serial console | your computer | none | yours |

: Evidence, and how long it lives {#tbl-dbg-evidence}

The [DropBox]{.idx key="DropBox (DropBoxManager)"} deserves to be better known. It is a directory of dated files with a *tag*, in which the framework places each abnormal event:
`data_app_crash`, `data_app_anr`, `system_server_wtf`, `SYSTEM_TOMBSTONE`, `SYSTEM_LAST_KMSG`. It is the first thing to read on a device that has run for a week:

```
$ adb shell dumpsys dropbox | awk '/^20/ {print $3}' | sort | uniq -c | sort -rn
     43 system_server_strictmode
     24 SYSTEM_TOMBSTONE
      6 data_app_native_crash
      3 data_app_anr
...
$ adb shell dumpsys dropbox --print data_app_native_crash
```

Then reduce the problem. Does it exist on Cuttlefish? Then it is not the hardware. With `opal_soft`, the product with software HALs of
[chapter 60](#ch-porting)? With the preceding build? The last question has a mechanical answer, a binary search in the builds, and it is
often quicker than any debugger.

## Reading the log {#sec-dbg-log}

[Chapter 23](#ch-daemons) explains `logd`. For a diagnosis, know three things about it.

**A buffer covers a period, and each has its own.** The buffers have the same size and not the same traffic. On our device, a report
contained the radio messages of two hours, the events of seven minutes, and the *main* buffer of two and a half
minutes. A missing message in `main` proves nothing. Before a test, make it larger: `adb logcat -G 16M`; and record during the test, not
afterwards.

**The buffer `events` is better than the text.** The [events]{.idx key="logcat!events buffer"} are defined in files `.logtags`, with typed
fields. Nobody rewrites their text between two versions, a script can read them, and the buffer lives longer:

```
$ adb logcat -d -b events | grep -E 'am_(crash|anr|kill|proc_died)'
18:01:38.982  885 27228 I am_kill : [0,30030,org.example.journal,700,kill background,182144]
18:05:07.824  885  7620 I am_anr  : [0,6878,org.example.states,816430660,Broadcast of ...
```

**The filters are in the tool.** `--pid`, `--uid`, `-e REGEX`, `-T '12-24 18:05:00.000'`, and `TAG:LEVEL`; `-b crash` contains only the
crashes, Java and native. `logcat -v uid -v usec` adds the user and the microseconds.

The first reading is always the same work, so it is a program. `examples/49-triage/triage.py` reads a bugreport or a log and prints one page:

```
$ adb logcat -d -b all | ./triage.py
period    12-24 16:17:53 to 12-24 18:14:45  radio
period    12-24 18:04:09 to 12-24 18:14:45  events
period    12-24 18:13:19 to 12-24 18:14:45  system
period    12-24 18:14:07 to 12-24 18:14:45  main
watchdog  none
native    none
java        1 x org.example.opal.meter: ...RemoteServiceException$CrashedByAdbException: ...
anr         1 x org.example.states: Broadcast of Intent { flg=0x.. cmp=org.example.states/...
kill       99 x stop ... due to from pid N
           19 x isolated not needed
...
```

It counts the equal causes together: a service that dies every five seconds is one problem, not 700 lines. The central function shows how little is needed when the format is stable:

```{.python include="49-triage/triage.py" snippet="events"}
```

After the log comes the state. `dumpsys SERVICE` ([chapter 30](#ch-system-server)) gives the view of the framework, `cmd` and `wm` change it, `dumpsys --pid SERVICE` finds the process
behind a service.

::: warning
Do not trust `dumpsys --clients` and `dumpsys --thread` on a kernel with the Rust Binder driver, the default of our device: the first prints an empty list, the second
shows all threads as busy. They parse a text file whose format changed. [Chapter 24](#ch-binder) explains it.
:::

## A native crash {#sec-dbg-native}

When a native process receives a fatal signal, `crash_dump64` writes a [tombstone]{.idx key="tombstone!reading"} ([chapter 23](#ch-daemons) shows the exchange of messages). Our example
`49-crash` dies in six ways. The first three:

```{.cpp include="49-crash/crash.cpp" snippet="bugs"}
```

This is the tombstone of the first one, without the registers:

```
Build fingerprint: 'generic/aosp_cf_x86_64_only_phone/vsoc_x86_64_only:17/CP4A.261205.010/...
Kernel Release: '6.18.32-android17-5-g7db742ad9d16-ab16041044'
Timestamp: 2026-12-24 18:06:52.957587082+0000
Process uptime: 1s
Executable: /data/local/tests/unrestricted/h49/crash
Cmdline: ./crash null
pid: 10135, ppid: 10131, tid: 10135, name: crash  >>> ./crash <<<
uid: 2000
signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0x0000000000000018 (read)
Cause: null pointer dereference
...
backtrace:
  #00 pc 0000000000004bc0  /data/.../crash (BuildId: ff16704bdf4b9df5e5b8d02e70ed3d914b42c9b8)
  #01 pc 00000000000c314a  /apex/com.android.runtime/lib64/bionic/libc.so (__libc_init+106) ...
```

Read it from the top. *Process uptime* separates an error of initialization from an error of usage. The thread name tells which activity died: a Binder thread
executes the request of somebody else. Then the signal, which has few variants:

| Signal, code | Meaning | First hypothesis |
|---|---|---|
| `SIGSEGV`, `SEGV_MAPERR`, small address | null pointer; the address is the offset of the field | a missing test |
| `SIGSEGV`, `SEGV_MAPERR`, other address | wild pointer | use after free, or an overwritten pointer |
| `SIGSEGV`, `SEGV_ACCERR` | the page exists, access forbidden | write to constant data; a guard page of GWP-ASan |
| `SIGSEGV`, `SEGV_MTESERR` | tag mismatch (MTE) | the message says which error |
| `SIGABRT` | the program stopped itself | read `Abort message` |
| `SIGBUS`, `BUS_ADRERR` | page of a mapped file that does not exist | file truncated, storage error |
| `SIGSYS` | forbidden system call | seccomp filter ([chapter 48](#ch-security)) |
| `SIGILL` | illegal instruction | wrong CPU option; `__builtin_trap()` |

: Signals in a tombstone {#tbl-dbg-signals}

[An abort]{.idx key="abort message"} is the best case: somebody detected the problem and wrote a sentence. Write such sentences yourself:
`LOG(FATAL)`, `CHECK_EQ()`, `android_set_abort_message()`. The case `fdsan` of our example shows a detector of bionic: a file
descriptor had an *owner*, another part of the program closed it, and the message names both.

### From addresses to lines {#sec-dbg-symbols}

The device has no symbols, because they would make the images much larger. The build keeps them, in `out/target/product/opal/symbols`; keep this directory for each version that you
deliver, because it cannot be rebuilt later with certainty. The key between both worlds is the [build identifier]{.idx key="BuildId"},
a number that the linker places in each file and that `strip` does not remove. The tools:

```
$ ndk-stack -sym symbols/ < log.txt               # NDK: reads the output of logcat
$ development/scripts/stack tombstone_07          # AOSP: finds out/ by itself
$ llvm-symbolizer --obj symbols/system/bin/foo 0x4bc0
```

`examples/49-crash/tombstone.py` does the essential part in 80 lines. It ignores the names of the files and compares the identifiers, which is safer:

```{.python include="49-crash/tombstone.py" snippet="symbols"}
```

```
$ ./tombstone.py bin/tombstones/uaf.txt bin
Cmdline: ./crash uaf
signal 11 (SIGSEGV), code 2 (SEGV_ACCERR), fault addr 0x00007881eeb81ff8 (read)
Cause: [GWP-ASan]: Use After Free, 24 bytes into a 28-byte allocation at 0x7881eeb81fe0
  #00 brightness_of at crash.cpp:26
  #01 read_after_free at crash.cpp:44
  #02 main at crash.cpp:79
  #03 __libc_init+106 (libc.so)
```

Two traps that we met in this example. A function called in a `return` has no frame, because the compiler replaces the call by a jump: the caller is
missing in the list and it is not an error of the tool. And a program in `/data/local/tmp` gives a tombstone without
identifiers, since SELinux forbids this directory to `crash_dump`; the text says so, `Unreadable libraries`. Use `/data/local/tests` for your tests.

The tombstone also contains the other threads, the memory near the registers, the open files, and the last messages of the process. The same data
in a binary form (`tombstone_07.pb`, a protobuf) is easier for a program, and `pbtombstone` converts it. For a process that is alive
and does not answer, `debuggerd -b PID` prints the stacks and kills nothing.

## Memory errors {#sec-dbg-memory}

The errors `overflow` and `uaf` of our example have a property that makes them expensive: without help, *the program ends normally*. The
memory of the neighbor is damaged, and somebody else crashes an hour later, with a tombstone that accuses an innocent. When the tombstones of a process are all
different, suspect this. Four detectors exist:

| | [GWP-ASan]{.idx} | [`malloc_debug`]{.idx key="malloc\_debug"} | [HWASan]{.idx} | [MTE]{.idx} |
|---|---|---|---|---|
| Principle | a few allocations, each on its own page | guard bytes around each block | a tag of 8 bits per pointer, checks added by the compiler | a tag of 4 bits, checked by the CPU |
| Finds | heap: overflow, use after free | heap: overflow, double free, leaks | heap, stack, globals | heap, stack |
| When | immediately, with probability | at `free()`, or later | immediately | immediately, or at the next system call |
| Cost | invisible | large | CPU x 2, memory + 10-35% | small |
| Needs | nothing: already active | a property | a special build, ARM64 | ARMv8.5 and later |
| Use | production | one process on the desk | daily test build | tests; production on some devices |

: Detectors of memory errors {#tbl-dbg-memory}

**GWP-ASan** is the one that you already have. In each system process, one start in 128 is chosen, and in this process one allocation in 2500 (`gwp_asan_wrappers.cpp`). Ridiculous for one
device; for a fleet of 100,000, a real error arrives in the reports within days, with *three* stacks: the access, the `free()`, the `malloc()`. In
Android 17 the default mode is *recoverable*: the process writes a tombstone and continues. We learned it by surprise: our first test printed "still
alive", and produced 54 tombstones. The environment, or properties, change the rates:

```
$ GWP_ASAN_PROCESS_SAMPLING=1 GWP_ASAN_SAMPLE_RATE=2 GWP_ASAN_RECOVERABLE=false \
      ./crash overflow
$ adb shell su root setprop libc.debug.gwp_asan.process_sampling.cameraserver 1
```

**`malloc_debug`** replaces the allocator of one process. It finds the error later, but always:

```
$ LIBC_DEBUG_MALLOC_OPTIONS="guard backtrace free_track" ./crash overflow
E malloc_debug: +++ ALLOCATION 0x77029c004390 SIZE 64 HAS A CORRUPTED REAR GUARD
E malloc_debug:   allocation[64] = 0xff (expected 0xbb)
E malloc_debug: Backtrace at time of failure:
E malloc_debug:           #00  pc 0000000000004e01  /data/local/tmp/h49
```

For a daemon, set `libc.debug.malloc.program` and `libc.debug.malloc.options`, then restart it.

**HWASan and MTE** need an ARM64 processor, so we could not run them on our device. For a product, a build `aosp_opal_hwasan` that the CI tests each night is the
best investment in this chapter [@dbg-hwasan]. MTE is the same idea in the hardware, usable by
customers [@dbg-mte]; `memtag_heap: true` in `Android.bp` activates it for an executable. A tombstone of MTE has the same three stacks as GWP-ASan.

For the memory that is not wrong but lost, see `heapprofd` in [chapter 62](#ch-tracing). The other solution is to stop writing these errors: the
new native code of the platform is in Rust ([chapter 25](#ch-aidl)).

## Java: exceptions and silence {#sec-dbg-java}

An uncaught exception writes its stack in the buffer `crash`, in the DropBox, and the event `am_crash`. Read the *last* `Caused by:` first, and search the first
line that belongs to you. For a release build of an application, the names are replaced by R8: keep `mapping.txt`, and `retrace` gives the names back.

A process that does not answer is the subject of [chapter 31](#ch-am) for the applications and of [chapter 30](#ch-system-server) for `system_server`. The method for reading the
stacks is the same: find the thread that should answer (`main`), see what it waits for, continue with the owner of the lock or with the process at the
other end of the Binder call. To take the stacks of a living process without waiting for an ANR:

```
$ adb shell su root debuggerd -j $(adb shell pidof com.android.systemui)
"main" prio=5 tid=1 Native
  | sysTid=2782 nice=-10 cgrp=top-app sched=0/0 handle=0x7bb9c003e038
  | state=S schedstat=( 28615489725 56337122886 141545 ) utm=2411 stm=450 core=1 HZ=100
  native: #00 pc 0005d79a  /apex/com.android.runtime/lib64/bionic/libc.so (__epoll_pwait+10)
  at android.os.MessageQueue.nativePollOnce(Native method)
  at android.os.MessageQueue.nextDeliQueue(MessageQueue.java:790)
  ...
```

This thread is idle: it waits for a message. The numbers of `schedstat` say more: 28 seconds of execution, and 56 seconds during which the thread was *ready* and had
no processor. This system is overloaded, and the code is perhaps innocent.

Two commands of `am` provoke the failures, to test your own collection of reports: `am crash PACKAGE` and `am hang --allow-restart`.

## Debuggers {#sec-dbg-debuggers}

A log answers the questions that you had when you wrote it. A debugger answers the next one. Two protocols exist, because there are two kinds
of code.

```{.seq caption="jdb and lldb reach the same process by two ways" #fig-dbg-paths}
participants: jdb or Studio, lldb, adbd, lldb-server, application
== Java and Kotlin: JDWP ==
jdb or Studio -> adbd: adb forward tcp:8700 jdwp:PID
adbd -> application: socket given to the JDWP thread
application --> jdb or Studio: breakpoints, fields, threads
== C, C++, Rust: remote protocol ==
lldb -> adbd: adb forward tcp:5039 tcp:5039
adbd -> lldb-server: socket
lldb-server -> application: ptrace
lldb-server --> lldb: registers, memory
```

**Java.** The virtual machine contains the debug agent, a thread that speaks [JDWP]{.idx}. It exists if the application is `debuggable`, on an `eng` build, or on a
`userdebug` build with `persist.debug.dalvik.vm.jdwp.enabled=1`. In all other cases there is nothing to connect to. `examples/49-debugger` starts an application that waits, and connects:

```{.bash include="49-debugger/jdb.sh" snippet="jdb"}
```

```
$ jdb -attach localhost:8700 -sourcepath src
> stop in org.example.opal.meter.MeterActivity.add
> resume
Breakpoint hit: "thread=main", org.example.opal.meter.MeterActivity.add(), line=17 bci=0
main[1] where
  [1] org.example.opal.meter.MeterActivity.add (MeterActivity.java:17)
  [2] org.example.opal.meter.MeterActivity.average (MeterActivity.java:24)
  [3] org.example.opal.meter.MeterActivity.onCreate (MeterActivity.java:34)
main[1] print this.samples[0]
 this.samples[0] = 100
main[1] step up
main[1] print this.sum
 this.sum = 120
```

The first value is 100 and the sum begins with 120: the loop starts at 1. Android Studio does the same with a mouse. `am set-debug-app -w PACKAGE` makes the next
start wait, whoever starts it. `system_server` is debugged in the same way, with one danger: a breakpoint in it stops the clock of nobody. After
some seconds, all applications appear blocked, and the Watchdog finally kills it.

**Native code.** [`lldb-server`]{.idx key="lldb"} controls the process with `ptrace()`, and `lldb` on the computer has the sources and the symbols. The one of the NDK is enough for a program that you push:

```{.bash include="49-debugger/lldb.sh" snippet="lldb"}
```

```
(lldb) target create bin/meter
(lldb) gdb-remote 127.0.0.1:5039
(lldb) breakpoint set --file meter.cpp --source-pattern-regexp 'the breakpoint'
(lldb) continue
* thread #1, name = 'meter', stop reason = breakpoint 1.1
    frame #0: 0x00005555555644b8 meter`Meter::average(this=0x...) at meter.cpp:24:16
(lldb) frame variable *this
  sum = 420
  count = 3
(lldb) expression sum / (count + 1)
(int) $0 = 105
```

In a platform tree, `lldbclient.py` does the preparation: it finds the process, forwards the port and gives the paths of the symbols [@dbg-lldb].

```
$ lldbclient.py -p $(adb shell pidof cameraserver)     # a process that runs
$ lldbclient.py -r /system/bin/ls /bin                 # from its first instruction
$ adb shell su root setprop debug.debuggerd.wait_for_debugger 1    # stop instead of dying
```

With the last line, a process that crashes waits: `logcat` prints the command to connect. It is the way to look at a failure that arrives once a day.

**An IDE for the platform.** [Android Studio for Platform]{.idx} opens a source tree with its Soong modules, builds a module, and debugs Java, C++ and Rust, in applications, in `system_server` and in HALs, from one window. It
runs only on Linux [@asfp].

**No debugger at all.** [`strace`]{.idx} shows the system calls of a process, and often suffices: a file that does not exist, a permission, an `ioctl()` that fails.

```
$ adb shell su root strace -c -p $(adb shell pidof servicemanager)
% time     seconds  usecs/call     calls    errors syscall
 64.59    0.000259           6        41           ioctl
 33.42    0.000134           7        18           epoll_pwait
```

It needs root, or a debuggable application, and slows the process down. When the timing matters, use a trace ([chapter 62](#ch-tracing)).

::: {.history title="From the 2014 course"}
Nine slides explained how to import AOSP into Eclipse: a class path file to correct, projects to compile by hand, DDMS to be started before Eclipse. `gdbserver`
was next, with `add-symbol-file` and addresses read in `/proc/PID/maps`; one slide had the title *Multi-threaded = #FAIL*. Nothing remains of it. Google ended the Eclipse plug-in in 2015 [@dbg-eclipse], `gdb`
left the platform for LLDB, and the threads work. What the course judged "works relatively well" in 2014, `logcat` and the dumps of the framework, still answers most questions.
:::

## Reading a bugreport {#sec-dbg-bugreport}

A [bugreport]{.idx} is a photograph of the device: `dumpstate` runs about 240 commands and puts the result in a zip. The one of our
device took 45 seconds, has 7 MB compressed, and a text of 57 MB and 617,000 lines. Nobody reads that. Use the
sections as an index, and begin with `triage.py report.zip`.

| Question | Section, or file in the zip |
|---|---|
| Which build, which kernel, why did it start? | first 40 lines; `SYSTEM PROPERTIES` |
| What happened, when? | `EVENT LOG`, `SYSTEM LOG`; also `LAST LOGCAT` |
| Who was blocked at the time of the report? | `VM TRACES JUST NOW`, `BLOCKED PROCESS WAIT-CHANNELS` |
| Who had been blocked before? | `ANR FILES`, `FS/data/anr/` |
| Which native crashes? | `FS/data/tombstones/` |
| Is memory missing? | `PSI memory`, `PROCRANK`, `DUMP OF SERVICE meminfo` |
| Is the processor busy? | `CPU INFO`, `PROCESS TIMES`; load in the first lines |
| Is the storage slow or full? | `PSI io`, `FILESYSTEMS & FREE SPACE` |
| Who calls whom? | `BINDER STATE`, `BINDER TRANSACTIONS` |
| Which screen was visible? | `DUMPSYS CRITICAL`: window, activity, SurfaceFlinger; the screenshot |
| Which versions of modules and flags? | `CHECKIN PACKAGE`, `ACONFIG FLAGS DUMP` |

: Index of a bugreport {#tbl-dbg-bugreport}

A recipe that works: note the time given by the user, convert it to the time zone of the log, find this minute in the `EVENT LOG`, go backwards until the first abnormal event. The most
frequent error is to explain the *last* one.

Each section ends with its duration, and this is a diagnosis too: `dumpsys meminfo` needed 2.6 seconds here; a service that needs its whole limit of 10 seconds is
blocked. On your product, add what you will miss: `dumpstate_board`, the HAL `IDumpstateDevice`, has a function to write the state of
your hardware in the report. Your own service appears by itself if it implements `dump()` ([chapter 37](#ch-new-service)).

::: tip
A bugreport contains names of networks, phone numbers, accounts, and texts of notifications. Treat it as personal data: do not attach it to a public bug.
:::

## When the kernel dies {#sec-dbg-kernel}

A [panic]{.idx key="kernel panic"} leaves no process to write a file. The kernel writes its last messages in a zone of memory that the boot loader does not erase, and reads it at the next start: `pstore`, with the driver `ramoops` ([chapter
44](#ch-android-kernel)).

We provoked one on a second virtual device. Do the same once on your product, before it leaves the laboratory: it verifies the whole chain, from the kernel to the report.

```
$ adb shell su root sh -c "'echo c > /proc/sysrq-trigger'"    # a real panic
$ adb shell getprop ro.boot.bootreason
kernel_panic,sysrq
$ adb shell su root ls -la /sys/fs/pstore
-r--r-----  1 system log  4084 2026-12-24 19:00 console-ramoops-0
-r--r--r--  1 root   root 6726 2026-12-24 19:00 dmesg-ramoops-0
-r--r-----  1 system log  4084 2026-12-24 19:00 pmsg-ramoops-0
$ adb shell su root cat /sys/fs/pstore/console-ramoops-0
...
[   18.672769][ T4121] sysrq: Trigger a crash
[   18.672849][ T4121] Kernel panic - not syncing: sysrq triggered crash
[   18.672901][ T4121] CPU: 2 UID: 0 PID: 4121 Comm: sh Tainted: G ... 6.18.32-android17-5-...
[   18.673108][ T4121] Call Trace:
[   18.673200][ T4121]  panic+0x4a/0x50
[   18.673240][ T4121]  sysrq_handle_crash+0x22/0x30
...
[   18.681138][ T4121] pstore: backend (ramoops) writing error (-28)
```

Three files, three questions. `console` says *what* the kernel printed. `dmesg` contains the same messages with their priority. [`pmsg`]{.idx key="pstore!pmsg"} is the end of
logcat: `liblog` writes each line in `/dev/pmsg0`, too, and so you know what the *applications* did before the panic. In ours, the last lines contained the command that we had typed.

The last line of the console teaches something: error 28 is "no space". The zone of this device keeps 4 KB of console, which is 1.3 seconds of messages here. On your
board, reserve more in the device tree (`console-size`, `record-size`): a panic is often the consequence of something that was printed a minute before.

At the next boot, `BootReceiver` copies the file in the dropbox under the tag `SYSTEM_LAST_KMSG`, where it survives the following restarts:

```
$ adb shell dumpsys dropbox --print SYSTEM_LAST_KMSG
```

The boot reason has a precise syntax, `REASON,SUBREASON` [@dbg-bootreason], and the properties `sys.boot.reason` and `ro.boot.bootreason` separate what the framework
concluded from what the boot loader said. A product whose devices restart without explanation should send this property first: `cold,powerkey` is a customer, `shutdown,undervoltage`
is your power supply, `kernel_panic` and `watchdog` are your work.

The stack of a panic is read as in user space, with the `vmlinux` of exactly this build, which the CI of the kernel provides next to the image:

```
$ scripts/decode_stacktrace.sh vmlinux < console-ramoops-0
```

If nothing is in pstore, the memory was not kept: power loss, a reset by the hardware watchdog which cleans the DRAM, or a zone that is not reserved in the device tree. Then only the serial console
remains, the reason why a laboratory leaves it connected.

::: exercises
1. Run `make check` in `examples/49-crash`. Add a seventh crash: a write to a string constant. Predict the signal and its code before you look.
2. Take a bugreport of the virtual device. Which period does each buffer cover? Compute the size that `main` needs to cover one hour.
3. Remove `GWP_ASAN_RECOVERABLE=false` in the test of `49-crash`, and count the tombstones. What does it cost for `/data/tombstones`, and why is this mode acceptable in
   production?
4. With `jdb`, stop the application of `49-debugger` in `average()`, change `this.sum` with `set`, and continue. What does the screen show?
5. Write a HAL that aborts with a message when a command is out of range ([chapter 26](#ch-hal)). Where does the message appear: log, tombstone, DropBox, `exit-info`?
6. A customer sends a bugreport taken one day after the failure. Which rows of the [table](#tbl-dbg-evidence) can still help you?
7. Add to `triage.py` the section `PSI memory` of a bugreport, and a sentence when the value `full avg300` is above 5.
:::
