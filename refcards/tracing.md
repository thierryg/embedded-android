---
title: Performance and memory
subtitle: Perfetto, atrace, simpleperf, heap and memory tools
version: Android 17, December 2026
number: 11
size: 8.2
---

## Which tool

| Question | Meaning |
|---|---|
| Why is it slow, who waits for whom? | Perfetto |
| Where is the processor time spent? | `simpleperf` |
| Who uses the memory? | `dumpsys meminfo`, `procrank`, then a heap profile |
| Why is a frame late? | `dumpsys gfxinfo PKG`, Perfetto with `gfx view` |
| Why does it block? | `debuggerd -b PID`, `strace`, Perfetto with `sched` |

## Perfetto

| Command | Meaning |
|---|---|
| `perfetto -t 10s -o F sched freq idle am wm gfx view binder_driver` | short form: ftrace events and categories |
| `-a PKG`, `-b 64mb`, `-s 500mb` | sections of this application; buffer; long trace in a file |
| `perfetto -c CONFIG --txt -o F` | complete configuration; `-c -` reads stdin |
| `perfetto -d` | in the background; prints its PID, `kill` ends the trace |
| `perfetto --query` | data sources and sessions |

`F` must be in `/data/misc/perfetto-traces/`. Then `adb pull`, and open it in `ui.perfetto.dev` (the file stays in the browser).

```
adb shell perfetto -c - --txt \
  -o /data/misc/perfetto-traces/a.pftrace <<EOF
duration_ms: 10000
buffers { size_kb: 65536 }
data_sources { config { name: "linux.ftrace"
  ftrace_config { ftrace_events: "sched/sched_switch"
    ftrace_events: "sched/sched_waking"
    atrace_categories: "am" atrace_apps: "*" } } }
data_sources { config { name: "linux.process_stats" } }
EOF
```

| Tool of the PC | Meaning |
|---|---|
| `record_android_trace -t 10s -o F sched gfx` | records, pulls, opens the browser |
| `heap_profile -n NAME` | native allocations with their stacks |
| `java_heap_dump -n NAME` | graph of the Java heap |
| `cpu_profile -n NAME` | samples of the stacks |
| `trace_processor_shell F` | SQL: `select ts, dur, name from slice` |

## atrace

| Command | Meaning |
|---|---|
| `atrace --list_categories` | `gfx view wm am ss sched freq binder_driver`... |
| `atrace -t 5 -b 32768 -z -o F sched am` | compressed; also opens in Perfetto |
| `atrace -a PKG`, `atrace -a '*'` | with the sections of applications |
| `--async_start`, `--async_dump`, `--async_stop` | wait for the problem, then write |

| In the code | Meaning |
|---|---|
| `Trace.beginSection("x")`, `endSection()` | Java and Kotlin; `Trace.setCounter()` |
| `ATRACE_NAME("x")`, `ATRACE_INT("n", n)` | platform C++, `<utils/Trace.h>` |
| `ATrace_beginSection("x")` | NDK, `<android/trace.h>` |

## simpleperf

| Command | Meaning |
|---|---|
| `simpleperf stat -p PID --duration 5` | counters |
| `simpleperf record -p PID -g --duration 10` | samples with stacks (DWARF) |
| `--call-graph fp` | faster, needs frame pointers: arm64 |
| `--app PKG`, `-a`, `-f 1000`, `-e cpu-clock` | an application; everything; frequency; event |
| `--trace-offcpu` | also the time spent waiting |
| `simpleperf report --sort dso,symbol` | `-g`: call graph |
| `simpleperf list` | events; without a PMU: `cpu-clock`, `task-clock` |

| Tool of the NDK (`simpleperf/`) | Meaning |
|---|---|
| `app_profiler.py -p PKG -r "-g --duration 10"` | records, pulls, takes the libraries |
| `binary_cache_builder.py -lib DIR` | symbols of the platform |
| `report_html.py`, `inferno.sh -sc` | report with flame graph |

## Java methods

| Command | Meaning |
|---|---|
| `am profile start --sampling 1000 PROC F` | then `am profile stop PROC`; opens in Android Studio |
| `am start --start-profiler F --sampling 1000 -n C` | from the start of the application |

## Memory: the numbers

| Name | Meaning |
|---|---|
| VSS, RSS | reserved addresses; pages in memory, shared ones included |
| PSS | shared pages divided by the number of users: they can be added |
| USS | private pages: what is given back at the end of the process |

| Command | Meaning |
|---|---|
| `dumpsys meminfo` | all processes, by category, and `--oom` |
| `dumpsys meminfo -d PKG` | one application, with ART details; `--unreachable` |
| `procrank`, `librank` | PSS and USS by process, by library (root) |
| `showmap PID`, `/proc/PID/smaps_rollup` | by mapping (root) |
| `cat /proc/meminfo`, `free -m` | system |
| `dumpsys procstats --hours 3` | average of the last hours |
| `dmabuf_dump`, `dumpsys SurfaceFlinger` | graphics buffers |
| `cat /proc/pressure/memory` | time lost for lack of memory |
| `/sys/block/zram0/mm_stat` | data, compressed size, memory used |
| `logcat -s lowmemorykiller` | who was killed |

## Memory: leaks

| Command | Meaning |
|---|---|
| `am dumpheap -g PROC F.hprof` | Java heap; `hprof-conv F G` for MAT |
| `am dumpheap -n PROC F` | native heap, with malloc debug |
| `setprop libc.debug.malloc.program NAME` | with `libc.debug.malloc.options backtrace` (root) |
| `setprop libc.debug.hooks.enable 1` | your own hooks on `malloc` |

## Processor and disk

| Command | Meaning |
|---|---|
| `top -H -p PID`, `top -b -n 1 -s 6` | threads; once, without a terminal |
| `dumpsys cpuinfo` | since the last minutes |
| `vmstat 1`, `iotop` | system; readings and writings by process |
| `taskset -p PID`, `chrt -p PID` | processors; scheduling policy |
| `/dev/cpuset/top-app/cpus` | processors of each group |
| `/sys/devices/system/cpu/cpufreq/policy*/` | frequencies |
| `strace -f -tt -T -p PID` | system calls (root) |

## Applications

| Command | Meaning |
|---|---|
| `am start -W -S -n COMP` | `TotalTime`: time to the first image |
| `dumpsys gfxinfo PKG reset` | then use, then `gfxinfo PKG`: late frames |
| `dumpsys gfxinfo PKG framestats` | dates of each step of the frames |
| `cmd package compile -m speed-profile -f PKG` | compile, to compare |
| `cmd package compile --reset PKG` | as after the installation |
