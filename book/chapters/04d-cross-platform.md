# Cross-Platform Frameworks: Flutter and the Others {#ch-cross-platform}

One application for Android, iOS, the desktop, and perhaps the panel of a machine: this is the promise of the frameworks
described here. For Android each of them is an ordinary package with large native libraries. What differs is the place where the common code stops, and
this place decides the size, the start time, the accessibility, and what happens when Android changes. This chapter opens a Flutter application built by hand, follows one
frame and one call through it, compares the other families, and ends with the questions of somebody who builds the system image.

Three kinds of statements are separated. **Measured** means: by the example `04d-flutter`, or read in the published packages. **Published** means:
by somebody else, with a citation. The opinions are in the last section, and say so. The versions are those of December 24, 2026; the [table of the previous chapter](#tbl-lang-frameworks) lists them all.

## Where the common code stops {#sec-cross-families}

![Four families of frameworks, according to what is shared and to who draws](figures/ch04d-families.pdf){#fig-cross-families width=98%}

- **Own renderer.** The framework draws every pixel in a surface. Android sees one view, and the
  application looks the same everywhere. Its widgets imitate those of the system, or do not try.
- **Native widgets.** The program, in JavaScript or C#, creates objects `TextView` and `Button`. The look, the
  keyboard and the accessibility are those of the device, with their differences from one version to the next.
- **Web view.** The application is a page, and Chromium draws it. A bridge gives access to the device.
- **Shared logic.** Only the part without a screen is common: network, storage, rules. Each system has its own interface.

| Date | Event |
|:-----------------|:---------------------------------------------------------------------------|
| September 2015 | React Native, first on iOS, arrives on Android [@rn-android-2015] |
| December 2018 | Flutter 1.0 [@flutter-10] |
| November 2023 | Kotlin Multiplatform is declared stable [@kmp-stable] |
| May 2025 | Compose Multiplatform is stable on iOS [@cmp-ios] |
| October 2025 | React Native 0.82 runs only on its new architecture [@rn-082] |
| February 2026 | React and React Native leave Meta for a foundation [@react-foundation] |
| November 2026 | .NET 11: CoreCLR replaces Mono for MAUI on Android [@dotnet-maui-coreclr] |

: Some dates {#tbl-cross-dates}

::: {.history title="From the 2014 course"}
The course knew two ways to share an application: a page in a WebKit object, with PhoneGap, today Cordova, and C# with Mono for Android. Flutter, React Native and
Kotlin did not exist. The two ways of 2014 are alive under new names. What has changed is the expectation: a framework is now judged on
its respect of the frame deadline and of the obligations of each Android version.
:::

## Flutter: an engine that draws {#sec-cross-flutter}

[Flutter]{.idx} is an open-source project (BSD) led by Google. The program is written in [Dart]{.idx key="Dart"}: a tree of *widgets*, objects that describe the screen for the present state. When the state changes, the
program describes the screen again, and the framework finds the differences.

```{.java include="04d-flutter/lib/main.dart" snippet="state"}
```

![The pieces of a Flutter application inside one Android process](figures/ch04d-flutter.pdf){#fig-cross-flutter width=80%}

The *framework* (widgets, layout, gestures) is written in Dart. The [*engine*]{.idx key="Flutter!engine"}, in C++, contains the Dart runtime, the text layout and the renderer Impeller. The *embedder* connects
the engine to a system; for Android it is a set of Java classes, among them `FlutterActivity` [@flutter-arch].

### What is in the package {#sec-cross-flutter-apk}

The example calls the tools one by one, as `flutter build apk --release` does. Dart is compiled in two steps, to an intermediate form called *kernel*, then to machine code in an ELF file:

```{.bash include="04d-flutter/build.sh" snippet="dart"}
```

| File, x86-64 | Bytes | Content |
|:----------------------------|---------:|:------------------------------------------------------|
| `lib/x86_64/libflutter.so` | 12467312 | the engine, stripped (167 MB with its symbols) |
| `lib/x86_64/libapp.so` | 3343320 | the program and the used part of the framework |
| `classes.dex` | 685352 | the embedder in Java, after R8 (307 KB compressed) |
| `assets/flutter_assets/` | 4 | lists of images and fonts, empty here |

: Content of `cross.apk`, 16 MB for one processor family, measured {#tbl-cross-apk}

ART has nothing to do with `libapp.so`: `dex2oat`, profiles and the JIT do not concern it. A tool that reads
DEX files sees only the embedder. A package for two processor families contains two copies of both libraries.

### One frame {#sec-cross-flutter-frame}

[Impeller]{.idx key="Impeller (renderer)"} is the renderer of Flutter. Its shaders are compiled with the engine, not at the first use on the device, which removes a class of late frames of its predecessor, Skia.
On Android it is the default since API level 29, on Vulkan, with OpenGL ES when Vulkan is missing [@flutter-impeller]. The engine drives the surface alone:

```{.seq caption="One frame of a Flutter application on Android" #fig-cross-frame}
participants: Main thread, 1.raster, SurfaceFlinger
SurfaceFlinger --> Main thread: vsync, through Choreographer
Main thread: Dart: animations, build, layout, paint
Main thread -> 1.raster: a scene (tree of layers)
1.raster: Impeller: commands for Vulkan, text atlas
1.raster -> SurfaceFlinger: queue the buffer, with a fence
Main thread: may prepare the next frame
SurfaceFlinger: compose with the other layers at the next vsync
```

The threads of the process confirm it: `1.raster` draws, `1.io` decodes images, `IplrVkFenceWait` waits for the GPU. There is **no thread `1.ui`**, which older descriptions of Flutter mention: in this version
Dart runs on the main thread of Android. Two consequences follow. A call from Dart to Java needs no change of thread. And a long calculation in Dart blocks the main thread, hence can cause an ANR
(see the [chapter on the activity manager](#ch-am)): it belongs in an *isolate*, the thread of Dart, which has its own memory.

The drawing arrives in a surface of its own, a `SurfaceView`, under the window of the activity. `RenderThread` of HWUI drew one frame, the transparent window, and never works again:

```console
$ adb shell dumpsys SurfaceFlinger --list | grep example.cross
...
RequestedLayerState{VRI-org.example.cross/org.example.cross.MainActivity#7849 parentId=7848}
RequestedLayerState{... SurfaceView[org.example.cross/...MainActivity](BLAST)#7854 parentId=7853}
$ adb shell dumpsys gfxinfo org.example.cross
Total frames rendered: 1
Janky frames: 0 (0.00%)
```

Tools that observe HWUI therefore say nothing useful of a Flutter application. Use the timeline of Flutter, or Perfetto with the layer of the surface (see the [chapter on graphics](#ch-graphics)).

### One call to the platform {#sec-cross-flutter-call}

Dart does not see the classes of Android. A [platform channel]{.idx key="Flutter!platform channel"} carries messages to a handler written in Java or Kotlin:

```{.java include="04d-flutter/src/org/example/cross/MainActivity.java" snippet="handler"}
```

```{.seq caption="One call of a platform channel. Everything happens on the main thread, but in several steps." #fig-cross-channel}
participants: Dart code, engine (C++), handler (Java), system service
Dart code -> engine (C++): invokeMethod: name and arguments, in bytes
engine (C++) -> handler (Java): JNI, direct ByteBuffer
handler (Java): decode, choose the method
handler (Java) -> system service: Binder, if necessary
system service --> handler (Java): result
handler (Java) --> engine (C++): result.success(), encoded
engine (C++) --> Dart code: a message completes the Future
```

The second way is [`dart:ffi`]{.idx key="Flutter!dart:ffi"}, which calls a C function directly, as JNI does for Java. The program measures both:

```{.java include="04d-flutter/lib/main.dart" snippet="channel"}
```

```console
$ adb logcat -d -v raw -s flutter:I
[IMPORTANT:...(74)] Using the Impeller rendering backend (Vulkan).
cross: channel 60.5 us, ffi 15.9 ns
```

**Measured**: from 60 to 250 us for a message, according to the load of the machine, and 16 to 36 ns for a direct call, on a virtual device. A
channel suits events and commands. It does not suit an image for each frame, nor a value read ten thousand times.

### Views, accessibility, and tools {#sec-cross-flutter-rest}

- **[Platform views]{.idx key="Flutter!platform views"}.** A map or a web page is a view of Android that must appear in the middle of the drawing. Flutter has three
  methods: copy the view to a texture, which loses the accessibility of a `SurfaceView`; insert it between two surfaces (*hybrid composition*); or let SurfaceFlinger
  compose everything with synchronized transactions, which needs API level 34 and Vulkan, and is still experimental [@flutter-platform-views].
- **Accessibility.** There is no `Button` object for TalkBack to read. Flutter maintains a second tree, the *semantics*, and the Java side presents it to Android as virtual nodes. The test of the example
  presses the button with this information alone: `uiautomator` finds a node of class `android.widget.Button` with the description "Add". A widget that you draw yourself has no semantics until you add them.
- **Development.** In debug mode the package contains a virtual machine instead of machine code. [Hot reload]{.idx} sends the modified classes to it and keeps the state of the application [@flutter-hotreload]. A debug build is slow and
  large: never measure it. A profile build is machine code with the services of measurement.
- **Crashes.** A Dart exception goes to the log and does not stop the process. An error in the engine or through `ffi` gives a tombstone; the symbols of `libflutter.so` can be downloaded for each engine version.

**State and governance.** Version 3.50.4 dates from December 21, 2026, and supports API levels 24 to 37
on ARM and x86-64 [@flutter-platforms]. Google announces for 2026 the end of Skia on Android 10 and later, and the separation of the Material and Cupertino widgets from the framework [@flutter-roadmap].
A fork, Flock, was announced in October 2024 to accept contributions faster [@flock]; its repository received commits in November 2026.

## Native widgets: React Native, MAUI, NativeScript {#sec-cross-native}

### React Native {#sec-cross-rn}

[React Native]{.idx} executes a JavaScript program written with React, and creates the corresponding Android views.

![The pieces of a React Native application](figures/ch04d-rn.pdf){#fig-cross-rn width=70%}

Until 2024 the two sides exchanged JSON messages through an asynchronous "bridge", the usual reproach made to this framework. The [new architecture]{.idx key="React Native!architecture"} is the only one since version 0.82 [@rn-082]:

- **JSI** lets JavaScript hold references to C++ objects and call them without serialization [@rn-arch].
- **TurboModules** are the modules that call the platform, loaded at the first use. **Codegen** produces their C++ and Java interfaces from
  a typed declaration in TypeScript.
- **Fabric** is the renderer: a tree of immutable C++ objects, on which Yoga calculates the layout [@rn-pipeline].
- **[Hermes]{.idx key="Hermes (JavaScript engine)"}** executes the program. The build compiles JavaScript to bytecode, so that the
  device parses nothing at the start. Its new version, V1, is the default since 0.84 [@rn-084].

```{.seq caption="One update of the screen in React Native" #fig-cross-rn-update}
participants: Main thread, JavaScript thread, RenderThread, SurfaceFlinger
Main thread -> JavaScript thread: touch event
JavaScript thread: React calls the components, then compares
JavaScript thread: Fabric and Yoga: new tree, layout (C++)
JavaScript thread -> Main thread: commit: list of changes
Main thread: mount: change ViewGroup, TextView...
Main thread: measure and draw: display lists
Main thread -> RenderThread: synchronize the frame
RenderThread -> SurfaceFlinger: queue the buffer
```

After the commit, everything is the [ordinary path of Android](#ch-graphics). The usual cause of a late frame is therefore on the left: a JavaScript thread that is busy when the finger moves. For an urgent event, the
renderer can execute the whole chain on the main thread [@rn-threads].

**Measured** in the published libraries of version 0.89.1 for ARM64: `libreactnative.so` 6.8 MB, `libhermesvm.so` 2.6 MB, `libc++_shared.so` 1.3 MB, and 0.7 MB for three smaller ones, before your code. **State**: 0.89 on December 9, 2026, about six minor versions a year, of which
the last three are maintained [@rn-releases]. This rhythm is a cost: a project that sleeps for a year is six versions behind. Expo, a set of tools and modules above it, hides a part of it. **Governance**: the React Foundation, hosted by the Linux Foundation,
with eight platinum members, among them Meta, Microsoft and Amazon [@react-foundation].

### .NET MAUI and NativeScript {#sec-cross-maui}

[.NET MAUI]{.idx key="C# and .NET!MAUI"} succeeds Xamarin.Forms. A C# `Button` has a *handler* which creates the native widget [@maui-what]. Under it, .NET for Android gives a C# class for each Java class: a program can ignore MAUI and use the Android API in C#. The process contains two virtual
machines and two garbage collectors, linked by JNI.

.NET 11 changed the runtime in November 2026. CoreCLR replaced Mono, with a part of the code compiled in advance (*ReadyToRun*). **Published** by Microsoft before the release: better start for simple applications, regressions of time or size for some large ones, and
the advice to measure [@dotnet-maui-coreclr]. **Measured** in the packages for ARM64: `libcoreclr.so` 4.8 MB, the JIT 2.8 MB, and a basic class library of 19 MB before the tool removes what is not used. API level 24 is the minimum. The point to watch
is the short support: about 18 months for each major version [@maui-support].

[NativeScript]{.idx} goes further than the others in the exposure of the platform. Its build generates a description of all the Android classes, and JavaScript calls them by name, `android.os.Build.MODEL`, without a module to write. The community is small, and version 9.2 dates from December 2026.
Two newcomers follow the same family: Lynx, from ByteDance (4.3), and Valdi, from Snap (1.0 in December 2026). We have not tested them.

## The web view: Capacitor, Cordova, TWA, Tauri {#sec-cross-web}

The whole mechanism fits on one page. An activity contains a [WebView]{.idx key="WebView!applications in"}, serves files of the package under a private address, and gives an object to JavaScript. This is the reference screen of our measurements:

```{.java include="04d-flutter/baseline/src/org/example/baseline/WebActivity.java" snippet="web"}
```

[Cordova]{.idx} and [Capacitor]{.idx} add a project structure, plugins for the device, and tools. They differ in the place of the Android project: Cordova generates it, Capacitor considers it as a source that you
edit and keep. Their own weight is negligible, 0.14 and 0.19 MB of classes: Chromium belongs to the device. The consequences for the integrator:

- The rendering engine is updated without the application, and without the image, by the WebView package. On a device without Google services, **you** are the one who updates it (see the [chapter on updates](#ch-updates)). A forgotten WebView is a browser with known holes.
- Two processes at least: that of the application, and a renderer in an isolated sandbox. The low memory killer can stop the second one alone; `onRenderProcessGone()` must handle this.
- JavaScript in the page has the power of the bridge. Never load a page from outside in a WebView that has a
  `JavascriptInterface`.

A *[Trusted Web Activity]{.idx}* contains no page and no WebView. It asks the browser of the device to show a site without its address bar, if the site declares the application in `assetlinks.json` [@twa]. The user keeps cookies and sessions of the browser. Without a compatible browser there
is only a toolbar: do not choose it for a device whose browser you do not control. Bubblewrap generates the package from the manifest of the site.

[Tauri]{.idx} writes the logic in Rust and shows a page in the web view of each system [@tauri-arch]. Version 2 has Android as a target; its natural use is a desktop application that becomes mobile.

**State.** Capacitor 9.2.1 needs API level 26, and version 8 is maintained until May 2027 [@capacitor-support]. `cordova-android` 15.1.0 (July 2026) needs API level 24 [@cordova-android].

## Sharing the logic only {#sec-cross-logic}

[Kotlin Multiplatform]{.idx key="Kotlin!Multiplatform"} (KMP) compiles the same Kotlin module to DEX for Android and to machine code for iOS. On Android it adds **nothing**: the common
module is an ordinary Kotlin library, without runtime or bridge. What differs between systems is declared with `expect` in the common part and written with `actual` in each other. Google supports it officially to share logic between Android and iOS, and publishes several Jetpack libraries, such as Room,
in this form [@kmp-google].

*[Compose Multiplatform]{.idx key="Jetpack Compose!Compose Multiplatform"}* adds the user interface. JetBrains brings Jetpack Compose to iOS, desktops and the web, where Skia draws; on Android, the application uses the libraries of Google themselves [@cmp-jetpack]. This framework therefore belongs to the fourth family on Android, and to the first
one elsewhere. For Android it is the least risky of all: if the project stops, a normal Compose application remains.

A library in Rust or C++ gives the same result with other languages. [UniFFI]{.idx} (0.33, Mozilla) reads the interface of a Rust library and generates Kotlin and Swift classes; the calls go through the library JNA [@uniffi]. For C++, Djinni had this role. The original project, by Dropbox, is abandoned
since 2020; a community fork continues, with a last version in December 2023 [@djinni].

## Other renderers {#sec-cross-others}

**[Qt]{.idx key="Qt!on Android"}** predates Android, and it is the framework of embedded Linux. The program is in C++ and QML, and a scene graph draws in OpenGL ES or Vulkan. Qt 6.12 supports API levels 28 to 37 [@qt-android]. *Qt Quick for Android* inserts a QML scene
as a view in an existing Kotlin application, and a separate product exists for Android Automotive. The license needs a decision before the first line: LGPL version 3, some modules under GPL, or commercial [@qt-licensing]. The LGPL asks that the user can replace the library, which contradicts an image whose
partitions are verified: ask a lawyer, not a forum.

**[Avalonia]{.idx}** (12.2) and **Uno** (7.0) give a renderer to C#, where MAUI uses native widgets. Both draw with Skia, which is the only renderer of Uno since version 7: `libSkiaSharp.so` takes 10 MB for ARM64 (**measured**). Avalonia works with the Flutter team to use Impeller [@avalonia-impeller], and classes Android 16 alone in the first tier of its support. **[Slint]{.idx}** (1.19) is written in Rust and targets small
systems first, from microcontrollers up; Android applications are possible in Rust and in C++ [@slint-android]. It has three licenses: GPL, free of charge except for embedded devices, commercial [@slint-license].

**[Game engines]{.idx key="Game engines"}** draw everything, and their editor is the real product. **Unity** (C#, version 6.3 supported until December 2027 [@unity-support]) needs API level 26. **Unreal** (C++) needs API level 26, a 64-bit ARM processor, and OpenGL ES 3.2 or Vulkan 1.1
[@unreal-android]. **Godot** (4.8, MIT) is a library that can be embedded in another application [@godot-android]; `libgodot_android.so` weighs 65 MB for ARM64, 23.5 MB compressed (**measured**). They suit a 3D instrument cluster or an exhibition.
They do not suit forms, long lists, or accessibility. The license can change: Unity announced a fee for each installation in 2023, then withdrew it in September 2024 [@unity-fee].

## Comparison {#sec-cross-compare}

### Measured {#sec-cross-measured}

The example shows the same screen (a title, three lines of text, a button) with views, in a WebView, and with Flutter. `make measure` starts the three in turn, nine times, and changes their order at each round:

| Screen | First frame (ms) | Complete (ms) | PSS (MB) | APK (KB) |
|:-----------------------|----------------:|----------------:|--------:|--------:|
| Views of Android | 504 / 574 | 504 / 574 | 25 | 12 |
| WebView, one local page | 491 / 699 | 563 / 812 | 144 | 12 |
| Flutter 3.50.4 | 824 / 1020 | 824 / 1020 | 78 | 15768 |

: Cold starts of the same screen: best and median of 8 complete rounds, virtual device, x86-64 {#tbl-cross-measured}

How much of this can you believe? We ran the loop several times, on a machine that other work was loading; in some series, another application also took the screen for a moment. The best time of the views went from 339 to 584 ms, and that of Flutter from 499 to 824 ms. Here is what held in the three series that compare all the screens in turn, and what did not:

- **Flutter was the last to show its screen**, with a median 1.4 to 1.8 times that of the views. The device has no real GPU: Impeller
  draws with SwiftShader, that is, with the processor, which penalizes Flutter most.
- **Views and WebView cannot be separated** by this test: the median of the complete page is lower than that of the views in two series, and higher in the last one.
- **Memory**: 20 to 39 MB for the views, 78 to 132 MB for Flutter, 144 to 157 MB for the WebView with its renderer process. The PSS depends on what other processes share at this instant.
- **The size of the package** is the only constant.

The screen is almost empty: the cost of an engine is fixed, that of a screen with views grows with it. For a decision, repeat the measurement on your board, with your screen.

### Published by others {#sec-cross-published}

Software Mansion, a company that contributes to React Native, wrote the same application (list, favorites, database) with Compose Multiplatform 1.10 and React Native 0.81, and published the method and the figures in July 2026 [@swm-kmp-rn]:

| Release build, ARM64 | Compose Multiplatform | React Native |
|:------------------------------------------|----------------------:|-------------:|
| Download size | 2.0 MB | 15.8 MB |
| Installed size | 3.9 MB | 33.8 MB |
| First frame, Pixel 7 (2022) | 158 ms | 410 ms |
| First frame, Huawei P40 Lite (2020) | 221 ms | 838 ms |
| Complete display, Huawei P40 Lite | 750 ms | 1535 ms |
| Average PSS, Pixel 7 | 121 MB | 232 MB |
| Average frame rate, Pixel 7 | 56.7 | 59 |

: Two frameworks, one application, three telephones [@swm-kmp-rn] {#tbl-cross-swm}

The authors warn that both applications keep the default settings, and that one scenario proves little. We found no comparison of this quality that contains Flutter 3.50 and .NET 11 together. Articles that announce "20% faster" without a device, a version and a method have no value.

### Functions and targets {#sec-cross-functions}

| | Flutter | React Native | MAUI | Compose MP | Capacitor | Qt |
|:-----------------|:-----------|:-----------|:-----------|:-----------|:-----------|:-----------|
| Language | Dart | JS, TS | C# | Kotlin | JS, HTML | C++, QML |
| Who draws | Impeller | HWUI | HWUI | HWUI | Chromium | scene graph |
| Native libraries | 12.5 MB + code | about 11.5 MB | from 8 MB | none | none | n.v. |
| Accessibility | semantics | native | native | native | that of the page | added by Qt |
| Android API | channel, ffi | modules | direct in C# | direct | plugins | JNI |
| Hot reload | yes | yes | yes | n.v. | page reload | n.v. |
| Phone, tablet | yes | yes | yes | yes | yes | yes |
| iOS | yes | yes | yes | yes | yes | yes |
| Desktop | yes | other projects | Windows, macOS | yes | no | yes |
| Web | yes | other project | no | beta | yes | yes |
| Embedded Linux | custom embedder | no | no | n.v. | no | yes |
| License | BSD | MIT | MIT | Apache 2.0 | MIT | LGPL, commercial |
| Controlled by | Google | foundation | Microsoft | JetBrains | OutSystems | Qt Group |

: Comparison of six frameworks; "n.v." means not verified {#tbl-cross-functions}

Television, cars and watches need one more check. A television has no touch screen: the framework must move a focus with the arrow keys. A car with Android Automotive restricts what an activity shows while
driving, and the templates of its application library exist only in Java and Kotlin. A watch has little memory for a second engine. "It runs on Android" does not answer any of these three.

## The point of view of the integrator {#sec-cross-aosp}

You build an image, and somebody delivers an application made with one of these frameworks.

**It enters the tree as a prebuilt package.** Neither Gradle nor the tools of Flutter exist in Soong. The application is compiled outside, by its own chain, and imported signed or to be signed (see the [chapter on customization](#sec-custom-apps)):

```blueprint
android_app_import {
    name: "OpalPanel",
    apk: "OpalPanel-release-unsigned.apk",
    certificate: "platform",
    privileged: true,
    dex_preopt: { enabled: true },
    overrides: ["Launcher3QuickStep"],
}
```

Three points deserve a look. `dex_preopt` compiles the Java part only: for Flutter it is a small one. The build stores the native libraries without compression and signs again, which changes the
package; if the supplier's signature must stay, use `presigned: true`, and `preprocessed: true` for a package that is ready to install: the build then only checks the alignment. And the
hidden API, or a permission of signature level, is called from the Java side: the common code needs a channel or a module for it.

**Launcher and kiosk.** Any of these frameworks can provide the home activity (see the [section on kiosks](#sec-custom-kiosk)). The home application starts at boot, when the processor is the most loaded, and lives forever: its first frame is a part of the boot time, and its memory is never returned. Compare with the [table](#tbl-cross-measured) on
**your** board before you decide. Report the end of the start with `reportFullyDrawn()`, as FlutterActivity does: it dates the event in the boot timeline (see the [chapter on boot time](#ch-boottime)).

**[Pages of 16 KB]{.idx key="Pages of 16 KB!frameworks"}.** The engine comes compiled. If its version is not aligned, no option of yours corrects it: the framework must be updated. The current versions of those listed here announce their support; an old version, or an old plugin, does not. The check takes one command (`zipalign -c -P 16 4`), and belongs in the
acceptance test of each package that you receive.

**Who updates the engine?** An engine that parses images, fonts and network data is exposed to attacks. A fault in `libflutter.so` is not corrected by an update of the system, nor of a Mainline module, but by a new application. Write in the contract who follows the security notices of the framework, and
how fast a new package arrives. The web view is the exception: its engine is that of the system.

**Without Google services.** The frameworks themselves do not need them. Their usual plugins do: push notifications, maps, location by the *fused* provider, sign-in, purchases. Make a list of the plugins before you promise an image without GMS, and test on such an image, not on a telephone.

**GPU drivers.** An own renderer uses Vulkan harder than the system does. It is often the first program that finds the faults of the driver of a board. `EnableImpeller` set to `false` in the manifest returns to Skia for a diagnosis, but this option will disappear [@flutter-impeller].

### Flutter without Android {#sec-cross-embedded}

The embedder interface of Flutter is a C header file. A program that provides a surface, the events, and the threads can host the engine on [embedded Linux]{.idx key="Flutter!embedded Linux"}, without Android. It is a serious alternative for a panel that needs no application from elsewhere:

| | Android (AOSP) | Linux with Flutter | Linux with Qt |
|:--------------------------|:--------------------|:---------------------|:---------------------|
| Applications of others | yes | no | no |
| Isolation, permissions | by application | to build | to build |
| Memory, order of size | 2 GB and more | hundreds of MB | hundreds of MB |
| Camera, sound, radio | HALs, services | V4L2, PipeWire... | V4L2, PipeWire... |
| Update of the system | A/B, Mainline | to choose | to choose |
| Embedder | Google | community or yours | Qt Group |

: Three bases for the screen of a product (opinions, except the first column) {#tbl-cross-bases}

Toyota uses Flutter with its own embedder for the multimedia system of cars, first in the RAV4 and the Lexus ES of 2026 [@flutter-toyota], and publishes its embedder for Wayland, `ivi-homescreen` (3.2.1, December 2026) [@ivi-homescreen]. `flutter-pi` (1.1.1, January 2026) draws without a window system on small boards [@flutter-pi].
The embedder of Sony, `flutter-elinux`, often cited in articles, has had no version since December 2024. Google does not maintain an embedder for embedded Linux: its documentation gives the interface and an example [@flutter-embedded].

## Choosing {#sec-cross-choose}

This table gives the opinion of the author.

| Situation | First choice | Why, and what to fear |
|:----------------------------------|:-----------------------|:-----------------------------------------------|
| One product, Android only | none: Kotlin, Compose | every framework is one more dependency |
| Android and iOS, Kotlin team | KMP, own interfaces | no cost on Android, no risk of a dead end |
| Android and iOS, one interface | Flutter, or Compose MP | the same look; large engine for the first |
| Team that knows React | React Native | native widgets; six versions a year |
| Team and code in C# | MAUI, or Avalonia | whole API; short support, new runtime |
| Site that exists already | Capacitor, or TWA | small; depends on the WebView |
| Panel on Linux and on Android | Qt, Flutter, Slint | one code; license, or embedder to maintain |
| 3D, animation, exhibition | Unity, Godot | the editor; size, battery |
| System application of an image | Kotlin or Java | hidden API, compiled with each new platform |

: Which framework for which situation (opinions) {#tbl-cross-choose}

Two rules resist fashion. Keep the logic in a library that does not import the framework: it is the part that has value in ten years. And write a small prototype with the hardest function first (video under a transparent layer, long list, Bluetooth in the background), on the slowest device that you will ship, in release mode.

::: exercises
1. Build `04d-flutter`, then remove `--tfa` from the first call of the compiler. Which tool stops, and what does the message say about the role of this option? Put it back, replace the widgets of Material by those of `package:flutter/widgets.dart`, and compare the size of `libapp.so`.
2. Put `EnableImpeller` to `false` in the manifest. Which line of the log changes? Compare the memory with `make measure`.
3. Record a Perfetto trace during a tap on the button. Find `1.raster` and the buffer of the `SurfaceView`. On which thread is Dart executed?
4. Add a method to the channel that returns the battery level with `BatteryManager`, then a stream of events for its changes. Which class of Flutter replaces `MethodChannel`?
5. Disable the WebView package for one user (`pm disable-user --user 0 PACKAGE`) and start the web version of the reference screen. What should a product do in this case? Enable the package again.
6. Take three applications installed on your telephone. With `unzip -l`, recognize the framework from the names of the libraries.
7. A supplier delivers a Flutter kiosk with an engine three years old. List the questions to ask before you put it in the image.
:::
