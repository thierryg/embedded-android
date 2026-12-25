# Testing and Compatibility {#ch-testing}

A product on Android has two examiners. The first is you: does the device do what its specification says? The second is the ecosystem: does an application written by a stranger, for another device, behave here
as it does everywhere? The second examiner has written its questions already, more than three million of them, and publishes most of them. This chapter explains how both kinds of test are built, runs them on
our device, ours and the official ones with the same harness, and ends with a nightly job that decides alone whether an image is good.

## Which test catches what {#sec-test-suites}

A test is worth the time that it saves. The same error, found by a test on the workstation, costs a minute; found by the compatibility tests two weeks before the delivery, it costs the delivery. This gives the
order: many small tests without a device, fewer tests on a virtual device, a few on the real board, and the official suites as a confirmation.

| Level | Tools | One run | Only this level finds |
|---|---|---|---|
| Workstation | GoogleTest, Robolectric, Ravenwood | seconds | errors of logic, in all branches |
| Virtual device | acceptance tests, some CTS modules | minutes | errors of boot, SELinux, Binder, permissions |
| Real board | VTS, updates, power, performance | hours | errors of drivers, HALs, timing, heat |
| Final image | complete CTS and VTS, CTS Verifier | days | differences with the other devices |

: From the fastest to the most complete {#tbl-test-levels}

The official suites have confusing names. They answer different questions, for different authorities:

| Suite | Question | Source | Runs on |
|---|---|---|---|
| [CTS]{.idx key="CTS (Compatibility Test Suite)"} | do the public APIs and the rules of the CDD work? | AOSP `cts/`, binaries [@test-cts-dl] | `user` build |
| CTS Verifier | the same, where a human or an instrument is necessary: camera, audio, sensors | AOSP | `user` build |
| [VTS]{.idx key="VTS (Vendor Test Suite)"} | do the kernel and the HALs respect their contract? | AOSP `test/vts`, `hardware/interfaces/*/vts` | root needed |
| CTS-on-GSI | is the vendor partition independent of its system? | the CTS, with the image of Google | GSI ([chapter 60](#ch-porting)) |
| STS | are the known vulnerabilities corrected? | for partners; the tools are public [@test-sts] | |
| GTS | do the Google applications and their conditions work? | for partners of Google only | |

: The families of official tests {#tbl-test-suites}

The first three are free, and useful even for a product that will never have the Play Store. The Compatibility Definition Document ([CDD]{.idx}) says it itself: compatibility is optional, but necessary for the name "Android" and
for the services of Google [@test-faq]. What the partners test, and the conditions of their contract, is not public: this book does not describe it.

## Without a device {#sec-test-host}

Three techniques run on the workstation, in seconds.

- **Native code**: a `cc_test` with `host_supported: true` compiles the GoogleTest for Linux, too. This decides the architecture of a daemon: put the logic (a parser, a state machine) in a library that does not know Binder or `ioctl()`, and the
  rest in a thin layer. All of the first part can be tested on the host, with the sanitizers.
- **Applications**: local unit tests on the JVM, with Robolectric for the classes of Android.
- **The framework**: *[Ravenwood]{.idx}* is the environment of the platform itself for this purpose, in `frameworks/base/ravenwood`. It takes the *real* code of the framework, transforms its bytecode at build time, and runs it on the
  JVM of the host. Methods that were not declared as supported throw an exception instead of returning a false value. An `android_ravenwood_test` can also exist as an `android_test`: the same source verifies on a device that the imitation is right.

```{.java}
android_ravenwood_test {                 // frameworks/base/ravenwood/tests/minimum-test
    name: "RavenwoodMinimumTest",
    defaults: ["RavenwoodMinimumTest-defaults"],
}
```

Your system service of [chapter 37](#ch-new-service) is a candidate: its rules (who may do what, which state follows) do not need a device.

## A test of your own product {#sec-test-own}

The tests that are missing most often in projects are not about code. They verify *decisions*: the build type, the keys, SELinux, which services must exist. Someone changed one of them "for a moment", and it reached the customer.
`examples/52-product-test` is such a list, in C++ with GoogleTest:

```{.cpp include="52-product-test/OpalProductTest.cpp" snippet="tests"}
```

Each test has one subject, and its message says why the rule exists: the person who reads it at night did not write it. A parameterized test makes one case for each service, so the report names the missing one:

```{.cpp include="52-product-test/OpalProductTest.cpp" snippet="services"}
```

The comment in this code was paid for. Our first version called each service with `AIBinder_ping()`, and reported that the power HAL of a healthy device "does not answer". The log had the explanation: SELinux forbids
the domain `shell` to call `hal_power_default`. A test that fails for a reason of its own is worse than no test: after two false alarms, nobody reads the third one.

::: tip
See each test fail once, before you trust it. We ran ours on a `userdebug` image signed with the public keys: two tests must fail, and they do.
:::

## Trade Federation, the harness {#sec-test-tradefed}

The program knows what to verify, but someone must copy it to the device, start it, take the log if it crashes, and clean. *[Trade Federation]{.idx key="Trade Federation (tradefed)"}* (`tools/tradefederation`, *Tradefed*) is this someone. It is a Java program for the workstation; `atest`, the CTS, the VTS and the
infrastructure of Google are different faces of it. A *module* is a directory with a program or an APK, and a configuration:

```{.xml include="52-product-test/OpalProductTest.config"}
```

```{.seq caption="The life of one module: the device is prepared, tested, and cleaned, also after a failure" #fig-test-tradefed}
participants: Tradefed, Preparer, Runner, Device
Tradefed -> Preparer: setUp()
Preparer -> Device: push the program, install the APK
Tradefed -> Runner: run()
Runner -> Device: OpalProductTest64, am instrument
Device --> Runner: one result per test
Runner --> Tradefed: events: started, failed, ended
Tradefed -> Preparer: tearDown()
Preparer -> Device: remove, uninstall
Tradefed: test_result.xml, logs, the next module
```

In the source tree you rarely write this file: Soong generates it (`AndroidTest.xml`) for a `cc_test` or an `android_test`. Two other tools use the modules:

- [`atest`]{.idx} is for the developer: `atest OpalProductTest` builds the module and what it needs, installs, runs, and prints. `atest OpalProductTest:OpalBuild#IsForUsers` selects one test; `--iterations 20` looks for a test that fails sometimes;
  `--host` runs without a device [@test-atest].
- [`TEST_MAPPING`]{.idx key="TEST\_MAPPING"} is for the server: this JSON file in a directory says which modules to run when a file of this directory changes, before (`presubmit`) or after (`postsubmit`) the submission. `atest` without a name reads it, too.

```{.javascript include="52-product-test/aosp/TEST_MAPPING"}
```

## The CTS, really {#sec-test-cts}

The CTS 17.2 has about 1,246 modules and 3.1 million test cases for one ABI [@test-cts-notes]. The archive weighs 30 GB, and this size frightens many projects away. It is not necessary: a ZIP archive has its table of contents at the end, the server of Google
accepts requests for a range of bytes, and each module is a directory. `zipget.py` and `zipget.sh` extract what you want from the archive on its server. The module `zipfile` of Python only needs an object with `seek()` and `read()`; this function fetches a block of it:

```{.python include="52-cts/zipget.py" snippet="remote"}
```

With the harness, its Java and a few modules, half a gigabyte is enough to run the official tests on our device:

```
$ ./cts.sh fetch
$ ./cts.sh list Binder
     5.9 CtsNdkBinderTestCases
    55.1 CtsBinderStatsAtomHostTestCases
...
$ ./cts.sh get CtsNdkBinderTestCases; ./cts.sh get CtsKernelConfigTestCases ...
$ ./cts.sh run CtsKernelConfigTestCases CtsNdkBinderTestCases CtsSampleDeviceTestCases ...
    x86_64 CtsNdkBinderTestCases: 9s
    x86_64 CtsSelinuxTargetSdkCurrentTestCases: 5s
    x86_64 CtsSampleDeviceTestCases: 5s
    x86_64 CtsKernelConfigTestCases: 475 ms
...
4/4 modules completed
Total Tests       : 744
PASSED            : 744
FAILED            : 0
```

This changes the use of the CTS. It is no longer the examination at the end, but a library of tests that others wrote: you modified `servicemanager`? Run the Binder modules tonight. The script `cts.sh` is a thin layer over `cts-tradefed`, and its content is what we learned with it:

```{.bash include="52-cts/cts.sh" snippet="run"}
```

- Several modules need several `--include-filter`. If you repeat `-m`, only the last one counts, and nothing warns you.
- **A module may restart the device.** `CtsKernelConfigTestCases` asks for it before its tests. On a shared device, `--disable-reboot` is a politeness; for a certification, it is forbidden.
- **The harness changes the device.** After our runs, the lock screen was disabled, and two settings of the package verifier existed that did not exist before.
- The status of the command is 0 when the harness refuses it, and also when tests fail. A script must read the report.
- `retry` runs again what failed or did not run in a session, with its options: `./cts.sh retry 3`. It needs the fingerprint of the device, which `--skip-device-info` omits from the report.

::: note
Trade Federation sends statistics of its use to Google (class `ClearcutClient`); it even reads the mail address in the configuration of git to recognize its own employees. `DISABLE_CLEARCUT=1` in the environment stops it. The CTS also downloads a public configuration from
`androidpartner.googleapis.com` at each run: without the network, it stops before the first module.
:::

::: {.history title="From the 2014 course"}
The CTS was started with `./cts start --plan CTS`, and had 8 plans: Signature, RefApp, VM, Performance, AppSecurity, Android, Java, CTS. The report was sent by mail to Google. This was the first harness; Trade Federation replaced it, and its README still presents it as "the next generation test harness". Today a plan is an XML file, such as `cts`,
`cts-on-gsi`, `cts-virtual-device`, or `high-roi-cts-normal`; the command is `run cts`. The course knew neither a VTS nor a GSI.
:::

## Reading a report, and accepting a failure {#sec-test-report}

A session leaves `test_result.html` for you and `test_result.xml` for programs. The web page shows the number of failures in the first line, and this is the trap. We asked for three modules, one of them with an error in its preparation:

```
2/3 modules completed
...
Total Tests       : 39
PASSED            : 34
FAILED            : 3
```

The third module does not appear among the failures. If the two others had been perfect, the result would be "FAILED: 0". **Look at the modules that were completed before the tests that failed**: the attribute `done` of each module in the XML. A run that found no module at all has zero failures as well.

Then come the failures that you accept. A real project always has some: a chip with an error, a test that is wrong. This exists in the CTS itself: `cts-known-failures.xml`, in the harness, excludes about 300 tests, each group with the number of its bug.
An exception must have an owner, a reason and *an end*. `report.py` (and `report.sh`, same output) applies these rules:

```
$ ./report.py -w data/waivers.txt -d 2026-12-24 data/test_result.xml
CTS 17.2_r1, plan cts
module                            tests   pass  fail  skip  seconds
CtsGestureTestCases                  29     29     0     0      1.6
OpalProductTest                       9      5     3     1      0.5
OpalUpdateTest                        0      0     0     0      0.0
waived   OpalProductTest OpalBuild#IsForUsers until 2027-03-31: the build for users...
EXPIRED  OpalProductTest OpalBuild#IsSignedWithOurKeys on 2026-11-30: OpalProductTest.cpp...
USELESS  OpalProductTest OpalStorage#DataIsNotFull: it passes, remove the waiver
FAIL     OpalProductTest Product/OpalService#IsRegistered/3: OpalProductTest.cpp:60:...
NOT RUN  OpalUpdateTest: com.android.tradefed.targetprep.TargetSetupError[...
34 pass, 2 fail, 1 waived, 1 skipped; 4 problems
```

```{.python include="52-cts/report.py" snippet="decide"}
```

A [waiver]{.idx} here is a line of a text file, reviewed like code. For a certification it is another thing: Google decides which failure it accepts, and the procedure is not public.

When a test fails, ask three questions in this order. *Is it the test?* Run it alone, ten times: a result that changes is an instability, not a verdict. *Is it the environment?* No Wi-Fi with IPv6, no SIM card, a wrong hour: the page about the
preparation of the CTS is long for a reason. *Is it our change?* Run the same module on the reference: Cuttlefish with the same version of AOSP. If it fails there too, look for its number in the issue tracker of Android.

## The HALs and the kernel: VTS {#sec-test-vts}

The VTS uses the same harness from the other side of the interface. For each HAL, a GoogleTest finds the instances that are declared in VINTF, and verifies each function against the documentation of the interface. [Chapter 26](#ch-hal) writes one for the HAL `opal`, and runs it without the
harness. The rest is in `test/vts-testcase/hal/treble`, for the manifests and matrices, and in `test/vts-testcase/kernel`: the configuration, dynamic partitions, f2fs, encryption, `ltp`, and the ABI of the GKI ([chapter 56](#ch-kernel)).

Three practical points for a port:

- Run the module of a HAL on the first day, before you write the driver. It is a specification that executes itself. The placeholder service of `aidl/default/` should pass; if it does not, the environment is wrong.
- The VTS needs root, and also a `user` system image: the *debug ramdisk* (`boot-debug.img`, `vendor_boot-debug.img`) solves the contradiction on an unlocked device [@test-vts-gsi].
- When you write your own test, avoid `sleep()`. Wait for an event with a limit of time. Most unstable tests are a `sleep()` that was long enough on the machine of its author.

## Several devices {#sec-test-multi}

A Bluetooth headset, a Wi-Fi Aware message, a call: one device is not enough. Here a program on the *workstation* directs two devices, and the framework is [Mobly]{.idx}, in Python: the test takes two `AndroidDevice` objects, starts an action on the first, and expects an event on the second. On each
device, a small APK (*snippet*) exposes the functions of the API to Python. The CTS contains such modules (`packages/modules/Wifi/tests/hostsidetests/multidevices`), as a `python_test_host` that Trade Federation starts with several devices [@test-multi].

Cuttlefish can do this without a radio: the instances that share one `wmediumd` see each other over a virtual Wi-Fi, and those that share one Rootcanal over a virtual Bluetooth [@test-cf-net]. The two devices of `cvd.sh` do not, because each lives in its own container.
We did not run a multi-device test for this book.

## A night of work for the machine {#sec-test-ci}

![The levels of a CI for a product: each step is slower, and sees a smaller number of images](figures/ch52-ci.pdf){#fig-test-ci}

The [CI]{.idx key="continuous integration"} of a product joins all of this. The order of [the figure](#fig-test-ci) comes from the prices: what fails in a minute must run first. The virtual device is the center. It boots in half a minute, exists as many times as
the machine has memory, and has no cable that someone pulls out. `night.sh` is the job for the night, complete:

```{.bash include="52-product-test/night.sh" snippet="night"}
```

```
$ time ./night.sh CtsGestureTestCases
Android 17, CP4A.261205.010, is ready
CTS 17.2_r1, plan cts
module                            tests   pass  fail  skip  seconds
CtsGestureTestCases                  29     29     0     0      1.7
OpalProductTest                       9      5     3     1      0.5
waived   OpalProductTest OpalBuild#IsForUsers until 2099-12-31: the virtual device exists ...
waived   OpalProductTest OpalBuild#IsSignedWithOurKeys until 2099-12-31: the virtual device ...
waived   OpalProductTest Product/OpalService#IsRegistered/3 until 2099-12-31: the HAL ...
34 pass, 0 fail, 3 waived, 1 skipped; ready
real    1m13.6s
```

Three details make the difference between this job and a job that is ignored after a month. The device is *always* stopped, also after an error (`trap`). The logs are saved *before* it disappears. And the device is new each night: a virtual device that lives for weeks accumulates the remains of all preceding tests,
as ours did with its lock screen.

What the virtual device cannot tell stays for the real board, in a rack with a relay for its power supply: the drivers, the update with a power cut ([chapter 54](#ch-ota)), the suspend, the heat, the duration of the battery. Fewer tests, but every night, and always the same ones. Before a delivery,
the complete CTS and VTS run on the final `user` image; several devices share the work with `--shard-count`.

::: exercises
1. Fetch `CtsGestureTestCases` and run it. Which files did the harness leave on the device, and which settings did it change? Compare `settings list global` before and after.
2. Add a test to `OpalProductTest`: the device has finished its boot in less than 60 seconds. Where do you read the duration ([chapter 21](#ch-boottime))?
3. Write a waiver that ends yesterday for a test that passes. What does `report.py` print, and why is it a problem?
4. Find, with `cts.sh list`, the modules that you would run after a change in `lmkd`, in `system/sepolicy`, in the Wi-Fi HAL.
5. Give `OpalProductTest.config` a wrong file name. What are the status of `cts.sh`, the number of failures, and the decision of `report.sh`?
6. Run `night.sh` in the crontab of your machine for a week. How many nights fail for a reason that is not the image? Correct these first.
7. A module fails only when it runs after another one. How do you find which one, in a suite of 1,246 modules?
:::
