---
title: SDK tools and emulator
subtitle: sdkmanager, avdmanager, emulator, apkanalyzer, Gradle
version: Android 17, December 2026
number: 13
size: 8.2
---

## Places

| Path | Meaning |
|---|---|
| `ANDROID_HOME` | the SDK; `ANDROID_USER_HOME`: `~/.android`, keys and virtual devices |
| `cmdline-tools/latest/bin` | the tools of this card |
| `platforms/android-37.2/android.jar` | what an application is compiled with |
| `build-tools/37.0.0/` | `aapt2 d8 apksigner zipalign aidl dexdump` |
| `platform-tools/` | `adb fastboot` |
| `ndk/VERSION/`, `cmake/VERSION/` | native code |
| `system-images/`, `emulator/` | virtual devices |
| `licenses/` | what you have accepted |

## sdkmanager

| Command | Meaning |
|---|---|
| `sdkmanager --list` | installed and available; `--newer`, `--channel=3` (canary) |
| `sdkmanager 'platforms;android-37.2'` | install; the quotes are necessary because of `;` |
| `sdkmanager 'ndk;30.0.16248370'` | also `'build-tools;37.0.0'`, `emulator`, `platform-tools` |
| `--package_file=F` | list of packages: the same for a whole team |
| `--update`, `--uninstall P` | all packages; one |
| `--licenses` | read and accept; needed once, before a CI build |
| `--sdk_root=DIR` | another SDK |
| `~/.android/repositories.cfg` | other sources, for add-ons |

> `sdkmanager` is deprecated since version 23 of the command-line tools. Its successor is `android`, below.

## android (Android CLI)

| Command | Meaning |
|---|---|
| `android sdk install\|list\|update\|remove` | packages |
| `android create`, `build`, `install`, `run` | an application from a model; start it |
| `android emulator create\|start\|stop\|list` | virtual devices |
| `android screen capture`, `layout` | image; tree of what is displayed |
| `android input tap\|swipe\|text\|key` | act on the screen |
| `android docs search`, `fetch` | documentation, as text |
| `android profiler systemtrace\|heapdump` | measures |
| `android update`, `--no-metrics` | new version; no statistics |

## avdmanager

| Command | Meaning |
|---|---|
| `avdmanager list device`, `list avd` | models of hardware; your devices |
| `avdmanager create avd -n T -k IMAGE -d pixel_9` | IMAGE: `'system-images;android-37.2;default;x86_64'` |
| `avdmanager delete avd -n T`, `move avd` | `-r NEW`: rename |
| `~/.android/avd/T.avd/config.ini` | memory, screen, sensors |

Images: `default` is AOSP with root; `google_apis` adds the services of Google, with root; `google_apis_playstore` is a `user` build.

## emulator

| Command | Meaning |
|---|---|
| `emulator -list-avds`, `emulator -avd T` | start; also `@T` |
| `-no-window -no-audio -no-boot-anim` | on a server |
| `-no-snapshot`, `-no-snapshot-load` | cold start |
| `-wipe-data` | as new |
| `-writable-system` | allows `adb root; adb remount` |
| `-gpu host\|swiftshader_indirect` | graphics of the PC, or software |
| `-accel-check`, `-accel on` | is KVM available |
| `-memory 4096 -cores 4 -partition-size 8192` | size |
| `-port 5556` | console 5556, adb 5557: `emulator-5556` |
| `-kernel F`, `-show-kernel`, `-logcat '*:W'` | your kernel; messages on the terminal |
| `-prop NAME=VALUE`, `-selinux permissive` | parameters of the boot |
| `-http-proxy`, `-dns-server`, `-tcpdump F` | network; `10.0.2.2` is the PC |
| `-qemu ARGS` | the rest goes to QEMU |

`emulator` without a virtual device starts the images of `$ANDROID_PRODUCT_OUT` in a tree, after `lunch sdk_phone64_x86_64`.

## Console: adb emu

| Command | Meaning |
|---|---|
| `adb emu geo fix 2.35 48.85` | longitude, then latitude |
| `adb emu power capacity 10` | also `power ac off` |
| `adb emu sms send 5551234 text` | also `gsm call 5551234` |
| `adb emu network delay edge` | also `network speed` |
| `adb emu avd snapshot save X`, `load X` | state of the machine |
| `adb emu rotate`, `sensor set light 5` | screen; sensors |
| `adb emu kill` | stop |

## Look at an APK

| Command | Meaning |
|---|---|
| `apkanalyzer apk summary F` | package, versions; `apk file-size`, `apk compare A B` |
| `apkanalyzer manifest print F` | also `manifest permissions`, `target-sdk` |
| `apkanalyzer dex packages F` | classes and sizes; `dex code --class C` |
| `apkanalyzer files list F` | `files cat --file /x F` |
| `apkanalyzer resources value` | `--config default --name app_name --type string F` |
| `retrace mapping.txt stack.txt` | names of before R8 |
| `lint --check NewApi DIR` | errors that the compiler does not see |

## Gradle

| Command | Meaning |
|---|---|
| `./gradlew tasks` | what can be done |
| `./gradlew assembleDebug` | `app/build/outputs/apk/debug/` |
| `./gradlew installDebug` | build and install; `ANDROID_SERIAL` |
| `./gradlew bundleRelease` | `.aab` for a store |
| `./gradlew test`, `connectedAndroidTest` | on the PC; on the device |
| `./gradlew lint`, `signingReport` | analysis; certificates |
| `./gradlew :app:dependencies` | tree; `--configuration releaseRuntimeClasspath` |
| `./gradlew clean`, `--stop` | outputs; processes of Gradle |
| `--info`, `--stacktrace`, `--scan` | understand; `--scan` sends data to a server |
| `--offline`, `--refresh-dependencies` | network |
| `-Pandroid.injected.signing.store.file=F` | key given on the command line |

```
android {
    namespace = "org.example.opal"
    compileSdk { version = release(37) { minorApiLevel = 2 } }
    defaultConfig { minSdk = 29; targetSdk = 37 }
    ndkVersion = "30.0.16248370"
}
dependencies { compileOnly(files("libs/opal-stubs.jar")) }
```

| File | Meaning |
|---|---|
| `settings.gradle.kts` | modules, repositories (`google()`, `mavenCentral()`) |
| `gradle/libs.versions.toml` | versions of the libraries |
| `local.properties` | `sdk.dir`: never in Git |
| `gradle/wrapper/gradle-wrapper.properties` | version of Gradle |
