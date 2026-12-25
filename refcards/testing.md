---
title: Tests
subtitle: atest, CTS, VTS, GoogleTest, instrumentation
version: Android 17, December 2026
number: 15
size: 8.2
---

## Which suite

| Name | Meaning |
|---|---|
| CTS | is the device compatible for applications; required for the name Android |
| CTS Verifier | the same, by hand: camera, sensors, audio |
| VTS, CTS-on-GSI | does the vendor keep the contract of the framework: HAL, kernel, VINTF |
| STS | are the security patches there (for partners) |
| GTS, BTS | Google services (only with a license) |
| your tests | `TEST_MAPPING` in each project, run by `atest` |

The CTS version must be that of the platform: `android-cts-17.2_r1` for Android 17 QPR2.

## atest

| Command | Meaning |
|---|---|
| `atest MODULE` | build, install, run |
| `atest MODULE:Class#method1,method2` | the class with or without its package |
| `atest PATH`, `atest .` | tests of a file, of a directory |
| `atest com.android.server.wm` | tests of a package |
| `atest` | `presubmit` of the `TEST_MAPPING` files here and above, unit tests of the PC |
| `atest :postsubmit`, `atest :all` | other groups; `-p DIR:GROUP`, `--include-subdirs` |
| `atest -b X`, `-t X`, `-it X` | build only; run only; install and run |
| `atest --host X` | on the PC, without a device |
| `atest --test-filter 'REGEX' X` | choose by name |
| `atest -s SERIAL X`, `--sharding 2` | device; on two devices |
| `atest -w X` | wait for a debugger |
| `--iterations 20`, `--rerun-until-failure 20` | find an unstable test |
| `--retry-any-failure 3` | hide one: use with care |
| `atest -d X`, then `-t X` | do not clean the device |
| `atest --annotation-filter ANNOTATION X` | for example `androidx.test.filters.SmallTest` |
| `atest --history 5`, `--latest-result` | old results |
| `atest -c`, `-m` | clear the cache; new module list: after `repo sync` |
| `atest X -- --module-arg ...` | options for Tradefed |

## A test module

```
cc_test {
    name: "libopal_test",
    srcs: ["*_test.cpp"],
    static_libs: ["libopal"],
    test_suites: ["device-tests"],
}
android_test {
    name: "OpalPanelTests",
    srcs: ["src/**/*.kt"],
    static_libs: ["androidx.test.rules", "truth"],
    instrumentation_for: "OpalPanel",
    certificate: "platform",
}
```

| Element | Meaning |
|---|---|
| `java_test_host`, `python_test_host`, `sh_test_host` | run on the PC, drive the device |
| `android_ravenwood_test` | framework code on the PC |
| `rust_test`, `cc_fuzz`, `cc_benchmark` | other kinds |
| `test_suites: ["general-tests"]` | `device-tests cts vts mts-*` |
| `AndroidTest.xml` | how to prepare the device; generated if absent |
| `data: ["x.bin"]` | files copied with the test |
| `require_root: true` | run as root |

```
{ "presubmit":  [ { "name": "libopal_test" } ],
  "postsubmit": [ { "name": "OpalPanelTests",
      "options": [ { "exclude-annotation":
        "androidx.test.filters.FlakyTest" } ] } ] }
```

## By hand

| Command | Meaning |
|---|---|
| `am instrument -w PKG/androidx.test.runner.AndroidJUnitRunner` | `-r` raw output |
| `-e class a.b.C#m`, `-e package a.b` | choose; `-e size small` |
| `-e debug true` | wait for a debugger |
| `pm list instrumentation` | what is installed |
| `./x_test --gtest_list_tests` | names |
| `--gtest_filter='A.*:B.*-B.slow'` | choose; after `-`: exclude |
| `--gtest_repeat=100 --gtest_shuffle` | find dependencies between tests |
| `--gtest_break_on_failure`, `--gtest_output=xml:F` | debugger; report |

## CTS

```
unzip android-cts-17.2_r1-linux_x86-arm.zip
cd android-cts/tools && ./cts-tradefed
cts-tf > run cts
```

| Command | Meaning |
|---|---|
| `run cts -m CtsMediaTestCases` | one module; `-t Class#method` |
| `run cts --include-filter "MODULE TEST"` | also `--exclude-filter`; repeat |
| `run cts --plan PLAN`, `list plans` | also `run cts-on-gsi`, `run cts-dev` |
| `-s SERIAL`, `--shard-count 4` | device; several devices |
| `--abi arm64-v8a` | only one ABI |
| `--skip-preconditions` | faster, not for a report |
| `list results`, `run retry --retry 3` | run again what failed or was not run |
| `add subplan --session 3 -n S --result-type failed` | then `run cts --subplan S` |
| `list modules`, `list devices`, `list invocations` | state |
| `--logcat-on-failure`, `--bugreport-on-failure` | more material |

Results: `android-cts/results/DATE/test_result.html`, and the zip to send. Logs: `android-cts/logs/`.

## Prepare a device for CTS

| Setting | Meaning |
|---|---|
| `user` build, signed with your keys | `userdebug` for VTS and development |
| `cmd testharness enable` | **erases**, then sets everything a test needs |
| by hand | language en-US, Wi-Fi with IPv6, no screen lock, stay awake |
| `copy_media.sh`, `copy_images.sh` | test files for media, if there is no network |
| SIM, microphone, camera chart | for the modules that need them |

## VTS

| Command | Meaning |
|---|---|
| `m vts` | `out/host/linux-x86/vts/android-vts/` |
| `vts-tradefed run vts` | everything; `-m VtsHalLightTargetTest` |
| `run vts -m vts_treble_vintf_vendor_test` | manifests, versions, declared HALs |
| `run vts -m vts_ltp_test_arm64` | system calls; also `vts_kernel_encryption_test`, `vts_virtual_ab_test` |
| `PER_INSTANCE`, `/default` in a name | a test runs for each instance of the HAL |

## Read a failure

| Question | Meaning |
|---|---|
| Does it fail alone? | `-m MODULE -t TEST`: if not, a test before it is guilty |
| Does it fail on Cuttlefish or on a GSI? | then it is not your code |
| `INCOMPLETE`, `not_executed` | the device disappeared: logcat, tombstones, power |
| `ASSUMPTION_FAILED` | the function is absent: is that what your device declares? |
| source of the test | `cs.android.com`: the Javadoc often says what is required |
