# Performance and Benchmarks {#ch-performance}

"The new version feels slower." It is perhaps true. Before you change a line, you need a number, and before you believe the number, you need to know how much it
varies when nothing changes. This chapter is about this: how to measure on a system where a hundred processes do what they want, what a benchmark can and cannot tell, and
then, layer by layer, the settings of Android that really have an effect. The tool that explains a slowness is in [the preceding chapter](#ch-tracing).

## Measuring without fooling yourself {#sec-perf-method}

The same application, started three times in a row on our virtual device, needed 667, 1039, and 1561 ms. No code had changed. Whoever compares *one* start before and *one* after a modification
can prove anything. The causes of this variation are known:

| Cause | Effect | Remedy |
|---|---|---|
| Caches: page cache, code compiled by ART, compiled shaders | the first run is slow | throw it away, or empty the caches each time; say which |
| Other processes | rare, large delays | many runs, median; stop what you can |
| Frequencies and temperature | drift during the test | interleave the variants; pause; fixed frequencies |
| The position of a program in memory | small shift, constant for one build | several builds |
| The state of the device: battery, days since the installation | large shift | same device, same state |

: Why two equal measurements differ {#tbl-perf-noise}

The remedies fit in five rules.

1. **Define the event.** "Start" can end at the first frame, or when the list has its data. `am start -W` measures the first one; the application reports the second one with `reportFullyDrawn()`.
2. **Repeat, and publish the dispersion.** Use the [median]{.idx key="statistics!median"}: one accident of 4 seconds moves the mean, not the median.
3. **Interleave.** A B A B A B, never AAA BBB: the device warms up, the CI machine starts a backup, and the difference that you find is the hour. Then compare *inside each round*.
4. **Compare A with A first.** If your method finds a difference between two identical variants, correct the method.
5. **Predict before you measure.** A result that contradicts the prediction is an error in the measurement or something to learn; without a prediction you notice neither.

`examples/51-cold-start` applies them. The measuring part is short:

```{.bash include="51-cold-start/coldstart.sh" snippet="rounds"}
```

The analysis needs no statistics package. How far can the median of 24 measurements be from the true one? Each measurement is below the true median with a probability of one half, like a coin. The binomial law says how many can be ignored at both
ends, and the limits are two of the measurements. No hypothesis on the shape of the distribution is necessary, which is good since start times are never normal:

```{.python include="51-cold-start/stats.py" snippet="interval"}
```

We asked first whether the compilation filter `speed` (all code compiled in advance, [chapter 27](#ch-art)) makes the application of the last chapter start faster than `verify`. The third variant is identical to the second, for rule 4:

```
$ ./coldstart.sh -n 24 org.example.opal.trace/.SlowActivity \
    'verify=cmd package compile -m verify -f org.example.opal.trace' \
    'speed=cmd package compile -m speed -f org.example.opal.trace' \
    'speed-again=cmd package compile -m speed -f org.example.opal.trace' > filters.txt
$ ./stats.py filters.txt
               n     min  median   mean     max     IQR   95% interval of the median
verify        24     715     986   1150    4419     222   903 to 1116
speed         24     758     939   1005    1898     194   868 to 1044
speed-again   24     712     952    977    1586     253   819 to 1068
speed - verify: -12 in 24 rounds, 95% interval -151 to +75: no conclusion
speed-again - verify: +20 in 24 rounds, 95% interval -197 to +53: no conclusion
```

It is a typical result, and an honest one: the medians differ by 5%, and it means nothing. The means differ by 13%, because of a single start of 4.4 seconds.
Is the experiment able to detect anything at all? We verified it with a known cause: the application sleeps 150 ms, or not.

```
$ ./stats.py data/wait.txt                                          # 16 rounds
without - with-wait: -158 in 16 rounds, 95% interval -254 to +74: no conclusion
$ ./stats.py data/wait60.txt                                        # 57 rounds
               n     min  median   mean     max     IQR   95% interval of the median
with-wait     56     545    1106   1182    2155     368   1033 to 1173
without       57     566    1006   1078    3169     321   914 to 1084
without - with-wait: -170 in 54 rounds, 95% interval -213 to -113: a real difference
```

This table contains two lessons. Sixteen rounds are not enough, on this noisy machine, to see an effect of 150 ms: "no conclusion" does not mean "no difference". And with fifty-seven rounds, the two
intervals of the medians still overlap, while the [comparison by pairs]{.idx key="statistics!paired comparison"} is clear, and finds the right size. Both starts of a round had the same neighbors; their difference no longer contains the
noise that they share. It is the real benefit of interleaving.

```{.plot caption="The starts of the table, sorted: both curves have the same shape, 0.1 to 0.2 s apart, and an end that no median shows" x="0 100 20 percentage of the starts" y="0 3.5 0.5 seconds" height="5.5" #fig-perf-quantiles}
with the wait of 150 ms: 0,0.545 5,0.816 10,0.858 15,0.884 20,0.917 25,0.936 30,1.000 35,1.030 40,1.057 45,1.072 50,1.107 55,1.125 60,1.147 65,1.181 70,1.263 75,1.303 80,1.323 85,1.409 90,1.651 95,2.083 100,2.155
without it: 0,0.566 5,0.687 10,0.719 15,0.751 20,0.784 25,0.791 30,0.839 35,0.898 40,0.940 45,0.969 50,1.006 55,1.053 60,1.070 65,1.087 70,1.098 75,1.112 80,1.159 85,1.283 90,1.564 95,1.959 100,3.169
```

[The figure](#fig-perf-quantiles) shows what a table hides. One start in ten lasts longer than 1.6 seconds, with or without the wait. If the user complains about *these* starts, 150 ms are not the answer.

The number of runs depends on the dispersion. If the interval is too large by a factor of two, you need four times more runs. The script `app-launcher` of AOSP (`system/extras/app-launcher`) says it in its manual: "Must be >= 100 to get statistically
valid data". When you cannot repeat a hundred times, reduce the noise instead: count instructions or processor time, which vary less than the clock on the wall, or measure one section of the trace and not the whole start.

## The start of an application {#sec-perf-start}

[Chapter 31](#ch-am) follows the launch through the system. Three kinds exist, and the [difference]{.idx key="cold start!measuring"} is what must be created:

| Kind | What exists already | How to provoke it | Our example |
|---|---|---|---:|
| Cold | nothing | `am start -W -S` | 667-1561 ms |
| Warm | the process | `am start -W -f 0x10008000` | 841 ms |
| Hot | the process and the activity | HOME, then `am start -W` | 51 ms |

: The three starts, one measurement of each on our device {#tbl-perf-starts}

Always look at `LaunchState` in the answer: it is `COLD`, `WARM`, `HOT`, or `UNKNOWN` when another application came between. Our script rejects these runs.

For the platform, each launch is also in the event log (`wm_activity_launch_time`) and in `statsd`. The hot start of our example is
more than ten times faster than its cold start, and this explains the efforts of Android to keep dead applications in memory ([chapter 32](#ch-memory)): the best optimization of a start is to avoid it.

What reduces a cold start, from the most to the least effective in general:

- **Do less in `onCreate()`.** Content providers of libraries start before your code; the trace shows them. Move the rest after the first frame.
- **A [Baseline Profile]{.idx}**: a list of methods in the APK, which ART compiles at the installation. Without it, the methods of a new application are interpreted, or compiled in memory at each start, until its own profile exists, one night later. [Chapter 28](#ch-dex) builds one and measures it.
- **R8** in full mode: less code to load.
- **A splash screen** does not accelerate anything. It hides the wait, which the user appreciates, but the numbers do not change.
- For the applications of your image: the filter `speed-profile` with a profile in the build, and the code of the framework in the boot image.

## Frames that miss their date {#sec-perf-jank}

At 60 Hz a frame has 16.7 ms, at 120 Hz 8.3 ms. *[Jank]{.idx}* is a frame that arrives after its deadline: the preceding one is shown twice. [The figure](#fig-perf-jank) shows one.

```{.gantt caption="A frame at 60 Hz in ideal conditions, then a frame whose main thread worked 14 ms too long: the display has nothing new at 50 ms. Times in milliseconds" end="80" step="10" #fig-perf-jank}
VSYNC: 0-1 16-17 33-34 50-51 66-67
Main thread: 1-6 17-37
RenderThread: 6-12 37-43
SurfaceFlinger: 17-21 51-55
Display: 33-66b 66-80
```

An average of 58 frames per second can contain a pause of 100 ms that everybody sees, so never use an average here. Count the late frames, and look at the high percentiles:

```
$ adb shell dumpsys gfxinfo com.android.settings | grep -E 'Janky|percentile'
$ adb shell dumpsys gfxinfo com.android.settings framestats | ./framestats.py
```

[Chapter 40](#ch-graphics) explains the phases of a frame and the program `framestats.py`. The source `frametimeline` of Perfetto also says *whose* fault it is: the application, SurfaceFlinger, or the display HAL. The usual
causes in an application are work in the main thread, too many views to measure, and a garbage collection started by allocations in `onDraw()`.

## What an operation costs {#sec-perf-costs}

Whoever knows the price of the elementary operations finds most errors of design by reading. `examples/51-costs` measures thirteen of them:

```{.cpp include="51-costs/costs.cpp" snippet="measure"}
```

| Operation | Time | How many in a frame of 16.7 ms |
|---|---:|---:|
| Mutex, without waiting | 29 ns | 576,000 |
| `malloc()` and `free()` of 64 bytes | 50 ns | 334,000 |
| System call | 136 ns | 123,000 |
| Read 4 KB that are in the page cache | 0.3 us | 53,000 |
| Read a property | 0.4 us | 43,000 |
| Write a line in the log | 1.5 us | 11,000 |
| First use of a page of memory | 1.6 us | 10,000 |
| Wake another thread, and wait for its answer | 16 us | 1,070 |
| [Binder call]{.idx key="Binder!cost of a call"}, empty | 22 us | 767 |
| Create a thread | 55 us | 305 |
| Write 4 KB and `fsync()` | 4.4 ms | 4 |
| Start a program | 9.8 ms | 2 |

: Orders of magnitude on our virtual device; the values vary by a factor of two between two runs {#tbl-perf-costs}

The absolute values belong to our virtual machine. The ratios are similar everywhere, and give the rules that you find in all advice for Android: do not call Binder in a loop, keep the answer; do not write a preference per element of a
list; do not start `sh` from a service to read a file; use a pool of threads. A Binder call costs as much as waking a thread, because this is what it does ([chapter 24](#ch-binder)).

## Processor, memory, storage: who is missing? {#sec-perf-resources}

When the whole device is slow, ask the kernel which resource is missing. [PSI]{.idx key="PSI!diagnosis"} gives it directly: the percentage of time during which at least one task (`some`), or all of them (`full`), waited for the resource.

```
$ adb shell 'cat /proc/pressure/cpu /proc/pressure/io /proc/pressure/memory'
some avg10=14.51 avg60=21.51 avg300=16.78 total=934124664
full avg10=0.00 avg60=0.00 avg300=0.00 total=0
some avg10=0.33 avg60=0.46 avg300=0.48 total=156401146
full avg10=0.23 avg60=0.22 avg300=0.27 total=105471740
some avg10=0.00 avg60=0.00 avg300=0.00 total=18769026
full avg10=0.00 avg60=0.00 avg300=0.00 total=13528636
```

Our device lacks processor time (a task waits 17% of the time over 5 minutes), nearly nothing else. The next step depends on the line:

| High value | Look at | Then |
|---|---|---|
| `cpu some` | `top -H`, then a trace | `simpleperf`, priorities, cpusets of the background |
| `memory some`, `full` | `dumpsys meminfo`, `vmstat`, kills of `lmkd` | [chapter 32](#ch-memory): zram, fewer persistent processes |
| `io full` | `iotop`, `dumpsys storaged` | [chapter 59](#ch-flash): `fsync()`, a full disk, an old eMMC |

: From the pressure to the cause {#tbl-perf-psi}

A lack of memory often looks like a lack of storage: the kernel throws away pages of code and reads them again. If `io` and `memory` rise together, treat the memory.

**Heat.** A phone or a tablet can run at its maximal frequency for one or two minutes. After this, the thermal HAL limits it, and your benchmark measures the case of the device. Record the state with each result:

```
$ adb shell dumpsys thermalservice | grep -E 'Thermal Status|mName=skin'
Thermal Status: 0
	Temperature{mValue=30.1, mType=3, mName=skin, mStatus=0}
```

`cmd power set-fixed-performance-mode-enabled true` asks for a frequency that the device can hold for ever, if the power HAL implements it. `cmd thermalservice override-status 3` simulates the heat, to test how your application reacts. A serious application adapts itself before the
limit: the interfaces of [ADPF]{.idx} (thermal headroom, *performance hint sessions*) exist for this [@android-adpf].

## Benchmarks: thirty names, and what remains {#sec-perf-benchmarks}

A benchmark answers the question of its author. A total score mixes the processor, the GPU, the memory and the storage with weights that nobody chose for your product. For a board, use separate and simple programs, whose source you can read:

| What | Today | Remarks |
|---|---|---|
| Processor, small functions | [`google-benchmark`]{.idx key="Google Benchmark"} (`external/google-benchmark`), `simpleperf stat` | `atest bionic-benchmarks` compares versions of the C library |
| Binder | `binderThroughputTest`, `binderRpcBenchmark` in `frameworks/native/libs/binder/tests` | latency and percentiles |
| Storage | `fio` with a job that imitates SQLite ([chapter 59](#ch-flash)) | on the real partition, 80% full |
| GPU | the replay of a real scene; 3DMark | with the final resolution |
| Java, Kotlin functions | [Microbenchmark]{.idx} (Jetpack) | handles warm-up, frequencies |
| Starts, scrolling | [Macrobenchmark]{.idx} (Jetpack) [@perf-macro] | uses Perfetto, creates Baseline Profiles |
| Web | Speedometer, JetStream, MotionMark | measures the WebView, too |
| Comparison with the market | Geekbench 6, AnTuTu, 3DMark | what the journalists will do |

: Benchmarks of 2026 {#tbl-perf-benchmarks}

Macrobenchmark follows the rules of the first section: it resets the compilation state, starts the application many times, records a trace of each run, and gives the minimum, the median and the maximum. Use it for an application with Gradle. For the platform, a script such as ours, or the
tests of `platform_testing`, are enough.

**Cheating** is as old as the scores. In 2013, AnandTech published the list of the phones that recognized the name of a benchmark and set all cores to the maximal frequency [@perf-anandtech]. In April 2026, UL removed two phones from the ranking of 3DMark
after the same kind of discovery: the behavior did not comply with its rules [@perf-ul]. If a supplier shows you a score, ask for the same test with the program renamed, and after ten minutes.

::: {.history title="From the 2014 course"}
One slide listed about thirty benchmarks: 0xbench, Quadrant, Vellamo, NenaMark, Linpack, CaffeineMark, SunSpider, AnTuTu, Geekbench 2... Four of the names have a current version (AnTuTu, Geekbench, 3DMark, PassMark). SunSpider was replaced by JetStream; its page has disappeared. We found no
current version of the others. The lesson for a report is practical: a score without its version, its date and its raw data is worth nothing after five years.
:::

## The settings, layer by layer {#sec-perf-knobs}

Change one at a time, with a measurement of *your* use case. A setting copied from a forum was right for another device.

| Layer | Setting | Effect, and its price |
|---|---|---|
| Kernel | governor `schedutil`, `uclamp` per task profile | latency against energy ([chapter 57](#ch-android-kernel)) |
| Kernel | size and algorithm of zram | more processes in memory against processor time |
| Storage | read-ahead (`read_ahead_kb`), scheduler of the queue | faster sequential reads against memory ([chapter 59](#ch-flash)) |
| `init` | `task_profiles`, `ioprio`, start order | [chapter 21](#ch-boottime) |
| ART | `pm.dexopt.*` properties: filter per reason | start time against disk and installation time |
| ART | `dalvik.vm.heapgrowthlimit`, `heapsize` | fewer collections against memory |
| Zygote | preloaded classes, USAP pool (off on our device) | faster starts against memory at the boot |
| Framework | `ro.config.low_ram`, limit of cached processes | for devices with 1 or 2 GB ([chapter 32](#ch-memory)) |
| SurfaceFlinger | phase offsets, refresh rates | latency against energy ([chapter 40](#ch-graphics)) |
| Power HAL | hints `LAUNCH`, `INTERACTION`, hint sessions | where the vendors gain most ([chapter 35](#ch-power)) |
| Product | number of preinstalled applications and persistent processes | the most effective of all, and free |

: Settings with a real effect {#tbl-perf-knobs}

The filters of dexopt show how these settings are chosen on our device: `verify` at the first boot and after an update, because the user waits; `speed-profile` at the installation and during the night (`bg-dexopt`), when nobody waits:

```
$ adb shell getprop | grep pm.dexopt
[pm.dexopt.bg-dexopt]: [speed-profile]
[pm.dexopt.boot-after-ota]: [verify]
[pm.dexopt.first-boot]: [verify]
[pm.dexopt.install]: [speed-profile]
...
```

This suggests the last rule. Performance is not a number, it is *who waits, and when*. Moving a work to a moment when nobody waits is often better than making it twice as fast.

## Keeping it fast {#sec-perf-ci}

A product becomes slow by 1% per week, never at once. Three habits prevent it:

- **A budget**, written before the development: "cold start of the main application below 900 ms on the final board, 95th percentile". A number without a device is not a budget.
- **A measurement each night**, on a real board, always the same, with the raw values stored. The method of this chapter gives the threshold of the alarm: not "more than 5%", but "the interval of the differences does not contain 0, two nights in a row".
- **A trace with each measurement.** When the alarm rings, the answer to "why" was recorded at the same time ([chapter 62](#ch-tracing)).

::: exercises
1. Run `coldstart.sh` with two *identical* variants, 10 rounds, three times. How often does `stats.py` announce a difference? How often should it?
2. Start your favorite application of the virtual device 30 times, in blocks (AAA BBB) and interleaved, with the variants `verify` and `speed`. Do both methods give the same answer?
3. Correct one of the three defects of `SlowActivity`, and predict the median before you measure it.
4. After 54 rounds, the interval of the difference is 100 ms wide. How many rounds do you need to detect a gain of 5% of a start of 1 second?
5. Write a job for `fio`, or use the program of [chapter 59](#ch-flash), and find the free space at which the storage of the virtual device becomes slower.
6. With `cmd thermalservice override-status`, find an application that reacts to the heat. What does it change?
7. A supplier shows a score of AnTuTu that is 20% higher than that of the competitor. Write five questions.
:::
