# Tracing and Profiling {#ch-tracing}

An application takes 900 ms to start. The log says nothing, the debugger would change everything, `top` shows a processor at 40%.
What did the main thread do during these 900 ms, and if it did nothing, whom did it wait for? A *trace* answers, because it
records events of the whole system with one clock. This chapter explains Perfetto, the tool of Android for that, uses it on an application that is slow for three
known reasons, and then presents its neighbors: profilers for the processor and for the memory, uprobes, Winscope.

## Trace, profile, count {#sec-trace-kinds}

Three families of tools exist, and an investigation that begins with the wrong one loses days:

| Family | Records | Answers | Cost | On Android |
|---|---|---|---|---|
| Trace | each event, with its date | why was *this* operation slow? | proportional to the events | Perfetto, ftrace |
| Profile | a sample every millisecond, or every 4 KB | where do the time and the memory go *on average*? | constant, chosen | `simpleperf`, `heapprofd` |
| Counters, metrics | totals | how often, on how many devices? | nearly nothing | `statsd`, `dumpsys`, `/proc` |

: Three families of observation {#tbl-trace-kinds}

A profile of a waiting thread is empty: it samples what *runs*. As most problems of the user are waits, begin with a trace.

## Perfetto {#sec-trace-perfetto}

[Perfetto]{.idx} is a project of its own, used by Android and by Chrome [@trace-perfetto]. On the device it consists of small processes.

![Producers write, `traced` keeps, consumers read](figures/ch50-perfetto.pdf){#fig-trace-perfetto width=96%}

- A *producer* offers data sources. `traced_probes` reads the kernel ([ftrace]{.idx}, `/proc`); SurfaceFlinger, `system_server` and any program with
  the Perfetto library are producers too.
- `traced` owns the buffers. A producer writes in shared memory, without a system call per event, and is never blocked by a slow reader.
- A *consumer* sends a configuration and receives a file.

Our device has 43 data sources, and `perfetto --query` lists them. The important ones:

| Data source | Contents |
|---|---|
| `linux.ftrace` | events of the scheduler, Binder, disks, power, and the sections *atrace* |
| `linux.process_stats` | names of the processes, memory |
| `android.surfaceflinger.frametimeline` | expected and real date of each frame |
| `android.log` | the log, in the same time line |
| `android.heapprofd`, `android.java_hprof` | native and Java memory |
| `linux.perf` | samples of stacks |
| `android.windowmanager`, `.layers`, `.transactions`, `android.protolog` | states for Winscope |

: Main data sources of Perfetto on Android 17 {#tbl-trace-sources}

### The configuration {#sec-trace-config}

A trace that records everything is useless: its buffer covers half a second. A configuration selects the events, and the size and policy of the buffers. This one is for the start of an application:

```{.default include="50-perfetto/start.pbtxt"}
```

`DISCARD` stops when the buffer is full and keeps the beginning. `RING_BUFFER` forgets the beginning and keeps the end; it is the choice when you wait for a rare
event, with a trigger that stops the recording. For long traces, `write_into_file: true` empties the buffers regularly into the file.
The names of the processes have their own buffer, so that the flood of the scheduler cannot push them out: a trace without names is a frequent beginner's result.

For a quick look, the short form suffices, with *atrace* categories and ftrace events: `perfetto -t 5s -o /data/misc/perfetto-traces/t sched freq binder_driver am wm`. The
script `record.sh` of `examples/50-perfetto` starts a recording, waits until the data sources are ready, and runs a command:

```{.bash include="50-perfetto/record.sh" snippet="record"}
```

The directory is not free: SELinux lets `perfetto` write only into `/data/misc/perfetto-traces`.

### Sections in your code {#sec-trace-sections}

The kernel knows threads, not intentions. A *section* gives a name to a period of a thread:

```{.java include="50-perfetto/src/org/example/opal/trace/SlowActivity.java" snippet="sections"}
```

| Language | API |
|---|---|
| Java, Kotlin | `Trace.beginSection()`, `endSection()`; `beginAsyncSection()` for a work that changes thread; `setCounter()` |
| C, C++ (NDK) | `ATrace_beginSection()`, `ATrace_setCounter()`, in `<android/trace.h>` |
| C, C++ (platform) | `ATRACE_CALL()`, `ATRACE_NAME()`, `ATRACE_INT()` with `#define ATRACE_TAG`, in `<utils/Trace.h>` |
| Rust (platform) | the crate `libatrace_rust` |

: The API of sections {#tbl-trace-api}

These calls are the interface [*atrace*]{.idx key="atrace"}, which existed before Perfetto and became one of its sources. The framework contains thousands of
them, in *categories* (`am`, `wm`, `gfx`, `view`, `dalvik`, `aidl`...: `atrace --list_categories`). Do they cost? We measured one pair of calls on the virtual device: 4 ns when nobody
traces, 735 ns when the application is traced. Leave them in the product, and do not put one in a loop that runs a million times.

## A slow start, explained {#sec-trace-start}

The application of the example starts in 894 ms. This is the picture of the two important threads, as the interface <https://ui.perfetto.dev>
shows it, redrawn from the data:

```{.gantt caption="Start of the application in milliseconds: main thread and RenderThread" #fig-trace-start end=900 step=100}
system_server: 0-85
main bindApplication: 129-212
main decode: 218-370
main waitForDevice: 370-520b
main readSettings: 520-569
main traversal: 608-620 620-891b
RenderThread: 215-294 620-890
```

The dashed boxes are waits. A picture is the best instrument for *one* trace; for a hundred, ask questions in SQL.

### trace_processor {#sec-trace-sql}

[`trace_processor`]{.idx key="trace\_processor"} loads a file and presents it as tables: `slice` (everything that has a duration), `thread_state`, `sched`, `counter`, `process`, `thread`. It is a program without
dependency, for the PC; `get-tools.sh` of the example downloads it and verifies its checksum. Its *standard library* contains the frequent questions already solved: application starts, Binder transactions, frames, ANRs. Our file of
questions begins with it, then asks for the state of the main thread:

```{.sql include="50-perfetto/startup.sql" snippet="states"}
```

The column `state` is that of the scheduler. The difference between `S` and `R` changes the whole investigation: a thread in `S` waits for somebody, a thread in `R` is ready and *finds no processor*. The second
question is who ended each long wait. The kernel records it: when a thread becomes ready, `sched_waking` tells which thread woke it.

```{.sql include="50-perfetto/startup.sql" snippet="waits"}
```

`startup.py` (and `startup.sh`) runs the file and prints the answer:

```
$ ./record.sh start.pbtxt start.pftrace am start -W -S -n org.example.opal.trace/.SlowActivity
$ ./startup.py start.pftrace
org.example.opal.trace: cold start, 894.2 ms
State of the main thread:
    488.7 ms  55%  254 x  S
    171.0 ms  19%  401 x  Running
     92.8 ms  10%  357 x  R
     35.3 ms   4%    3 x  D
     21.9 ms   2%   44 x  R+
Sections of the application:
    151.9 ms  17%    1 x  opal:decode
    150.2 ms  17%    1 x  opal:waitForDevice
     48.7 ms   5%    1 x  opal:readSettings
Longest waits:
    269.5 ms  30%    1 x  traversal woken by RenderThread of org.example.opal.trace
    150.0 ms  17%    1 x  opal:waitForDevice woken by swapper of the kernel
     21.8 ms   2%    1 x  binder transaction woken by binder:885_18 of system_server
...
Binder calls of the main thread:
     28.3 ms   3%    1 x  IDisplayManager::getPreferredWideGamutColorSpaceId in system_server
     21.9 ms   2%    1 x  IActivityManager::attachApplication in system_server
     19.4 ms   2%  103 x  IContentProvider::#21 in system_server
...
      7.2 ms   1%  100 x  IPackageManager::hasSystemFeature in system_server
```

Read it as a detective would:

- The processor worked only 171 ms for this thread. Optimizing the calculation, the first idea of every developer, can gain 150 ms of 894.
- The largest item is not in our code. The main thread waited 270 ms for its `RenderThread`, which drew the first frame. The virtual device has no GPU: SwiftShader compiles and executes the shaders on the
  processor. On a real device this line nearly disappears. *A trace of the emulator proves nothing about graphics.*
- `waitForDevice` was woken by `swapper`, the idle thread: this means a timer interrupt. Nobody worked for us during this time; the wait is a decision of the code.
- 115 ms in `R` and `R+`: this machine is shared with other tests. On a phone, look at who occupied the processors.
- The 200 small questions of `readSettings` cost 27 ms of Binder calls. Each one is cheap, and they are invisible in a profile. Ask once, for all.
- The first 85 ms are before the first instruction of the process: activity manager, zygote.

The sum of the states is 810 ms and not 894, for this last reason.

Save such a question file next to the source of your application, and run it in the CI: a trace per night, one number per question, and a curve. `trace_processor` also has a *summary* mode with metrics for this
use [@trace-sql].

::: tip
When the trace contains few events, check its health before you believe it: `SELECT name, value FROM stats WHERE severity = 'data_loss' AND value > 0`.
:::

## The processor: simpleperf {#sec-trace-simpleperf}

When the state is `Running`, the question becomes *which function?* [`simpleperf`]{.idx key="simpleperf"} is the profiler of Android, a relative of `perf`: it interrupts the
threads at a fixed rate and records the stack. It understands native code, code compiled by ART and interpreted Java.

```
$ adb shell simpleperf record -e cpu-clock:u -f 1000 --call-graph fp -o hot.data ./hot 3
$ adb shell simpleperf report -i hot.data
Overhead  Command  Shared Object        Symbol
16.27%    hot      /data/local/tmp/hot  void std::__ndk1::__introsort<...
16.00%    hot      /data/local/tmp/hot  checksum(std::__ndk1::vector<...
15.70%    hot      /data/local/tmp/hot  darker(int, int)
11.45%    hot      /data/local/tmp/hot  read_values(int)
```

On a real device, leave out `-e cpu-clock:u`: the default is the cycle counter of the processor, which our virtual machine does not have. For an application, `--app PACKAGE`; it must be `debuggable`, or contain
`<profileable android:shell="true"/>`, which costs nothing and should be in all your applications. `--call-graph fp` follows the frame pointers, quickly; `dwarf` works with programs that do not have them, and records much more data.

This list says that `std::sort` is expensive. It does not say who calls it. A [flame graph]{.idx} does: each rectangle stands on its caller, and its width is the number of samples in which the function was on the stack.

![Flame graph of the program `hot`, drawn by `flame.py` from 1,854 samples](figures/ch50-flame.png){#fig-trace-flame width=100%}

`examples/50-flame` draws it from the text of `simpleperf report-sample`. The whole principle is to count identical stacks, sort them, and merge their common beginnings:

```{.python include="50-flame/flame.py" snippet="fold"}
```

Look for wide *plateaus*: large rectangles with little above them. Here `read_values` takes half of the time, and a quarter of it is copying and searching in strings. Note
also that `checksum` seems to be called by `main`, although `update()` calls it: a tail call again, as in [chapter 61](#ch-debugging). For daily work, use the scripts of the NDK (`app_profiler.py`, `report_html.py`) or open the file
in the Perfetto interface.

`simpleperf record --trace-offcpu` also records the stacks of the threads that *leave* the processor, a good complement when a trace shows many short waits.

## The memory: heapprofd {#sec-trace-heap}

A process that grows for days has a leak, or a cache without a limit. [`heapprofd`]{.idx} samples the allocations: one every 4 KB on average here, with its stack, and the corresponding `free()`. It
works on a running process, without restarting it, if the process is debuggable or profileable:

```
data_sources { config { name: "android.heapprofd" heapprofd_config {
    sampling_interval_bytes: 4096   process_cmdline: "/data/local/tests/unrestricted/leak" } } }
```

We tested it with a program that allocates 20 KB for each request and releases it, and forgets 4 KB in one request of ten. After five seconds:

```
SELECT name, cumulative_size FROM android_heap_profile_summary_tree ORDER BY 2 DESC;
| malloc             | 6897664 |
| keep_history(int)  | 6897664 |
| main               | 6897664 |
```

(The module `android.memory.heap_profile.summary_tree` contains this table.) The memory that is still allocated has one address: `keep_history`. The large allocations of the requests are not there, since they were released. Compare two moments, not two columns: what
grows between the first and the tenth minute is the leak.

For Java objects, the question is different: the garbage collector frees everything that nobody references, so ask *who keeps* the object. `am dumpheap`, or the data source `android.java_hprof`, records the graph of the objects; Android Studio or Perfetto
finds the shortest path from a root ([chapter 32](#ch-memory)).

In the field, the application can ask for these recordings itself: the class [`ProfilingManager`]{.idx} (Android 15) delivers traces, heap dumps and stack samples of the devices of your users, with limits on their number, and since Android 16 the system can start them
when an event occurs, an ANR for example [@trace-profiling].

## Inside the kernel, and without changing the code {#sec-trace-bpf}

**ftrace** is always there, at `/sys/kernel/tracing` ([chapter 56](#ch-kernel)). Perfetto uses it, so do not write there while a trace runs. The *function* tracer of a distribution is not compiled
in the GKI (`CONFIG_FUNCTION_TRACER` is not set); `kprobe` and `uprobe` events are. [Chapter 57](#ch-android-kernel) shows how the last events survive a panic, in a buffer that the source `linux.frozen_ftrace` reads after the restart.

**eBPF** runs small verified programs in the kernel. Android uses it permanently for the traffic of the network, the time of each user per frequency, the memory of the GPU: `ls /sys/fs/bpf`. The tools of a
distribution, `bpftrace` and BCC, are not in the images. The programs are written in C or Rust, compiled with the platform, and loaded at the start by `bpfloader`; `bpftool` is there to inspect them.

**uprobes** attach such a program to a *function of a process*. The module [UprobeStats]{.idx} (`/apex/com.android.uprobestats`) does it with a configuration received from a server:
Google can count the calls of a Java method of `system_server`, with its arguments, on millions of devices, without a new version. Its limits are documented in its `ARCHITECTURE.md`: no local variable, no return value. It is a tool for the
owner of the platform; on your own fleet, a `statsd` atom is simpler.

**[LTTng]{.idx}**, frequent on embedded Linux, is not part of Android. Its kernel modules are not in the GKI, and Perfetto covers its usage.

## Windows: Winscope {#sec-trace-winscope}

A window flickers for one frame during a rotation. No duration is wrong: a *state* is. [Winscope]{.idx} records the successive states of the window manager, of SurfaceFlinger (every layer, each frame), of the
transitions, of the input, and replays them step by step next to a video of the screen [@trace-winscope]. Since the states are data sources of Perfetto, one file contains everything:

```
data_sources { config { name: "android.surfaceflinger.layers"
    surfaceflinger_layers_config { mode: MODE_ACTIVE trace_flags: TRACE_FLAG_COMPOSITION } } }
data_sources { config { name: "android.windowmanager" } }
```

The viewer is a web page in the source tree, `development/tools/winscope`; build it once. The old commands (`cmd window tracing start`) answer that everything goes through Perfetto now.

## Which tool? {#sec-trace-choice}

| Question | Tool | On a `user` build |
|---|---|---|
| Why is this operation slow? | Perfetto: scheduler, Binder, sections | yes |
| Why does the screen miss frames? | Perfetto: frame timeline ([chapter 40](#ch-graphics)) | yes |
| Which function uses the processor? | `simpleperf` | applications that are profileable |
| Who allocates, who keeps? | `heapprofd`; `java_hprof` | applications that are profileable |
| What does the device do at the start? | Perfetto with `boottrace` ([chapter 21](#ch-boottime)) | no |
| Which window, which layer, when? | Winscope | reduced |
| Which system calls? | `strace` | no |
| Which energy? | `batterystats`, power rails in Perfetto ([chapter 35](#ch-power)) | yes |
| How often in the field? | `statsd` atoms, `ProfilingManager` | yes |

: From the question to the tool {#tbl-trace-choice}

The last row is the one that engineers forget. [`statsd`]{.idx key="statsd!compared with Perfetto"} counts events on all devices for months, with a few bytes per day, and does not explain any of them; Perfetto explains one case completely. They work together: `statsd` detects that a metric is abnormal and
*triggers* the recording of the buffer that Perfetto was filling in silence.

::: {.history title="From the 2014 course"}
`systrace.py` ran on the PC, called `atrace` by ADB, and produced a page of HTML. The author wrote on a slide "I can't get it to work!!": the kernel of the emulator had no ftrace, and he compiled another one. `systrace`
was removed from the SDK, and Perfetto took over the format and the categories. The program `atrace` is still there, with nearly the same list of categories, twelve years later; the emulator traces without any preparation. The
course advised `perf`, with a warning about missing symbols; `simpleperf` replaced it.
:::

::: exercises
1. Run `make check` in `examples/50-perfetto`, open `bin/start.pftrace` in the browser, and find the three sections. Which process ran on the other processors during `opal:decode`?
2. Correct the application: `decode()` in another thread, one Binder call instead of 200. Predict the gain with the report, then measure it.
3. Write the SQL query that lists the threads that used the processor most during the start, all processes included.
4. Record 30 seconds with `RING_BUFFER` and 1 MB, then with 64 MB. Which period does each file cover?
5. Add `ATRACE` sections to the HAL of [chapter 26](#ch-hal), and follow one call from the application to the HAL in one trace. How do you know which client called?
6. Profile `hot` with 100 Hz and with 4000 Hz. Compare the percentages of `parse_line`, and compute the uncertainty with the number of samples.
7. Give the program `leak` of the text a limit of 100 blocks. How do the two heap profiles differ, after 5 s and after 60 s?
:::
