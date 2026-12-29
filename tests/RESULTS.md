# Results of the last complete run

December 24, 2026, on Cuttlefish, Android 17 QPR2, build 17174557, kernel `android17-6.18`: 101 examples and
16 longer tests, 1,104 checks, nothing failed.

The examples were compiled from zero, then checked by `tests/run.sh -j 4` in one series. Several tests ran at the same
time, so the durations are not measurements. A star marks a test that failed among the others and passed when it ran again:
alone, because two tests had used the same application or the same screen, or after the correction of a script.
The first of these cases was also a defect of the example `33-audio-hal`: `halplay` waited for ever when another program
was playing. It now stops and says why.

Added after this run, and not in the totals: `04-screen`, December 25, 2026, 27 checks, nothing failed. It needs no device.

## Examples (`make check`)

| Test | Result | Checks | Time |
|---|---|---|---|
| `02-journey` | ok | 8 | 19 s |
| `03-notice` | ok | 6 | 5 s |
| `04-apk` | ok | 8 | 5 s |
| `04-app` | ok | 8 | 90 s |
| `04b-apk-inspect` | ok | 25 | 13 s |
| `04b-shared-library` | ok | 11 | 219 s |
| `04c-languages` | ok | 8 | 17 s |
| `04d-flutter` | ok | 11 | 24 s |
| `04e-kotlin` | ok | 13 | 24 s |
| `05-manifest` | ok | 14 | 3 s |
| `06-incremental` | ok | 22 | 2 s |
| `07-androidbp` | ok | 15 | 10 s |
| `08-products` | ok | 18 | 23 s |
| `09-images` | ok | 22 | 14 s |
| `10-adb-protocol` | ok | 14 | 4 s |
| `10-hello` | ok | 3 | 1 s |
| `10b-adb` | ok | 21 | 10 s |
| `10c-ndkstub` | ok | 13 | 7 s |
| `10c-sdk` | ok | 19 | 33 s |
| `11-boot-timeline` | ok | 4 | 2 s |
| `11-misc` | ok | 6 | 1 s |
| `13-init-rc` | ok | 11 | 13 s |
| `13-properties` | ok | 6 | 7 s |
| `13-service` | ok | 12 | 113 s |
| `13-uevents` | ok | 3 | 4 s |
| `14-server-timing` | ok | 5 | 1 s |
| `15-bootchart` | ok | 5 | 0 s |
| `16-bionic` | ok | 11 | 6 s |
| `17-daemons` | ok | 6 | 5 s |
| `18-raw-binder` | ok | 7 | 7 s |
| `19-aidl-service` | ok | 13 | 13 s |
| `20-opal-hal` | ok | 9 | 16 s |
| `21-app-process` | ok | 8 | 19 s |
| `21-dex` | ok | 19 | 21 s |
| `21-java-bench` | ok | 11 | 22 s |
| `21-jni` | ok | 5 | 3 s |
| `22-cow` | ok | 4 | 2 s |
| `22-zygote-client` | ok | 2 | 1 s |
| `22-zygote-species` | ok | 9 | 7 s |
| `23-lock-chain` | ok | 3 | 9 s |
| `23-minidumpsys` | ok | 4 | 3 s |
| `24-exit-info` | ok | 6 | 1 s |
| `24-process-states` | ok | 7 | 51 s |
| `25-memhog` | ok | 8 | 4 s |
| `25-procmem` | ok | 3 | 14 s |
| `26-abx` | ok | 8 | 6 s |
| `26-splits` | ok | 8 | 11 s |
| `27-input` | ok | 5 | 16 s |
| `28-power` | ok | 10 | 16 s |
| `29-service-map` | ok | 13 | 25 s |
| `30-system-service` | ok | 10 | 8 s |
| `31-bootanimation` | ok | 9 | 9 s |
| `31-kiosk` | ok | 4 | 6 s |
| `31-product` | ok | 5 | 1 s |
| `31b-appmanager` | ok | 11 | 205 s |
| `31b-updater` | ok | 15 | 116 s |
| `32-framestats` | ok | 4 | 5 s |
| `32-surface` | ok | 5 | 21 s |
| `33-aaudio-tone` | ok | 6 | 4 s |
| `33-audio-hal` | ok (*) | 5 | 7 s |
| `34-clearkey` | ok | 5 | 5 s |
| `34-mediacodec` | ok | 7 | 4 s |
| `35-camera-burst` | ok | 6 | 3 s |
| `35-v4l2-check` | ok (*) | 5 | 14 s |
| `36-bpf-maps` | ok | 13 | 11 s |
| `36-ethernet` | ok | 10 | 16 s |
| `37-modem-at` | ok | 10 | 13 s |
| `38-sensors` | ok | 9 | 15 s |
| `38-usb-gadget` | ok | 9 | 5 s |
| `39-fuse-cost` | ok | 6 | 7 s |
| `39-power-cut` | ok | 8 | 8 s |
| `39-scoped-storage` | ok | 10 | 2 s |
| `40-sandbox` | ok | 17 | 6 s |
| `41-sepolicy` | ok | 19 | 46 s |
| `41b-confine` | ok | 25 | 17 s |
| `42-attestation` | ok | 11 | 4 s |
| `42-avb` | ok | 8 | 17 s |
| `42-locked` | ok | 5 | 2 s |
| `43-vm` | ok | 6 | 1 s |
| `44-ota` | ok | 19 | 15 s |
| `44-payload` | ok | 19 | 3 s |
| `44b-apex` | ok | 10 | 3 s |
| `45-gki-module` | ok | 11 | 6 s |
| `45-kernel-config` | ok | 6 | 1 s |
| `45b-android-kernel` | ok | 7 | 4 s |
| `46-char-driver` | ok | 11 | 7 s |
| `47-filesystems` | ok | 5 | 17 s |
| `48-bringup` | ok | 16 | 3 s |
| `49-crash` | ok | 18 | 14 s |
| `49-debugger` | ok | 8 | 32 s |
| `49-triage` | ok | 9 | 2 s |
| `50-flame` | ok | 6 | 5 s |
| `50-perfetto` | ok | 7 | 13 s |
| `51-cold-start` | ok | 9 | 19 s |
| `51-costs` | ok | 5 | 6 s |
| `52-cts` | ok | 13 | 61 s |
| `52-product-test` | ok | 7 | 31 s |
| `53b-repos` | ok | 18 | 3 s |
| `54-floor` | ok | 2 | 4 s |
| `54-meld` | ok | 3 | 5 s |
| `91-java` | ok | 11 | 3 s |

## Longer tests (`tests/run.sh --only-slow`)

| Test | Result | Checks | Time |
|---|---|---|---|
| `04b-apk-inspect-test-bundle` | ok (*) | 9 | 8 s |
| `04b-shared-library-check-aosp` | ok | - | 24 s |
| `04b-shared-library-check-gradle` | ok | - | 26 s |
| `04b-shared-library-test-system` | ok | 11 | 402 s |
| `09-images-test-boot` | ok | 2 | 517 s |
| `10-adb-protocol-test-modes` | ok | 12 | 120 s |
| `30-system-service-check-aosp` | ok (*) | 3 | 0 s |
| `30-system-service-check-system` | ok | 14 | 131 s |
| `31-product-check-product` | ok | 25 | 137 s |
| `41-sepolicy-live` | ok | 8 | 148 s |
| `41b-confine-test-limits` | ok | 14 | 124 s |
| `42-avb-verity` | ok | 3 | 262 s |
| `42-locked-locked` | ok | 2 | 233 s |
| `43-vm-microdroid` | ok | 6 | 126 s |
| `44-ota-whole-cycle` | ok | 13 | 119 s |
| `44b-apex-module-cycle` | ok | 9 | 77 s |
