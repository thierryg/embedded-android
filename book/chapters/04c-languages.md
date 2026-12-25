# Programming Languages for Android Applications {#ch-languages}

Android does not know in which language an application was written. It loads two kinds of code: DEX, which
ART executes, and ELF libraries, which the processor executes. Every language arrives at one of the
two, or brings its own interpreter in the second. This chapter shows what each way costs, with one program in thirteen
versions, lists the languages and their state in December 2026, and says what AOSP itself uses and accepts.
Frameworks that share an application between several systems have their own [chapter](#ch-cross-platform).

## Four ways to run {#sec-lang-ways}

![The four ways for a language to run on Android. Only the first one reaches the Android API without a bridge.](figures/ch04c-ways.pdf){#fig-lang-ways width=98%}

- **Compile to DEX.** The compiler produces class files, and D8 or R8 converts them (see the [chapter on DEX files](#ch-dex)).
  Any language of the Java virtual machine can take this way, not only Java and Kotlin.
- **Compile to machine code.** The result is an [ELF library]{.idx key="JNI!languages"} for each processor family, linked
  against the C library of Android (see the [chapter on Bionic](#ch-bionic)), and called through JNI.
- **Ship an interpreter.** The package contains a runtime, itself an ELF library, and a program as text or
  as bytecode: Python, Lua, JavaScript, C#.
- **Use the web view.** The JavaScript engine is the one of the device. The package contains pages, or only an address.

The four ways start in the same place. The [zygote](#ch-zygote) forks a process that contains ART, and the manifest names a Java
class. An application "without Java" uses `NativeActivity`, a class of the framework that loads an
ELF library and calls `ANativeActivity_onCreate()`: the Java code exists, but somebody else wrote it.

### What each way implies {#sec-lang-implies}

| | DEX | Machine code | Interpreter in the APK | Web view |
|:---------------|:-----------------|:-----------------|:-----------------|:-----------------|
| Android API | direct | NDK, or JNI | JNI, by reflection | bridge to write |
| Added to the APK | KB | 4 KB to 2 MB | 0.3 to 25 MB | KB |
| Start | nothing to load | load, relocate | start the runtime | start Chromium |
| Processor families | one file for all | one file for each | one file for each | one for all |
| Pages of 16 KB | not concerned | alignment | alignment | not concerned |
| Debugger | Android Studio | LLDB | that of the language | Chrome DevTools |
| Crash report | Java stack | tombstone | both, mixed | page or renderer |
| New code without a new APK | forbidden by Google Play | forbidden | allowed, with limits | allowed |

: Consequences of each way {#tbl-lang-implies}

**The API.** What Android offers to applications is a set of Java classes. The [NDK]{.idx key="NDK!and other languages"} covers a small part of it: graphics,
sound, sensors, camera, codecs. For all the rest (notifications, permissions, Bluetooth, settings), a program
in another language calls Java through JNI. Good tool sets generate this code: `gomobile bind` for Go
[@go-gomobile], `swift-java` for Swift [@swift-63], the bindings of .NET, and reflection in Pyjnius and
Chaquopy for Python. The [figure](#fig-lang-pycall) shows the price: one line of Python becomes several calls.

```{.seq caption="A Python program reads a value of Android. The classes and method identifiers are found once, then kept." #fig-lang-pycall}
participants: Python code, bridge (C), JNI, ART
Python code -> bridge (C): Build = autoclass("android.os.Build")
bridge (C) -> JNI: FindClass, list of the members
JNI -> ART: load the class
ART --> bridge (C): jclass, kept in a global reference
bridge (C) --> Python code: a Python class, made on the fly
Python code -> bridge (C): Build.MODEL
bridge (C) -> ART: GetStaticObjectField
ART --> bridge (C): jstring
bridge (C) --> Python code: a copy, as a str of Python
```

**The binary interface.** A library compiled for "Linux ARM64" does not run on Android: the C library, the dynamic linker
and the thread-local storage differ. The compiler must have an Android target. Since Android 15 devices may use pages
of 16 KB, and Google Play asks for compatible libraries in the 64-bit
versions of applications that target API level 35 or more [@android-page-sizes]. Two alignments count, that of the
segments inside the ELF file and that of the file inside the APK (see the [chapter on package formats](#ch-app-formats)). Old compilers get the first one wrong,
as Free Pascal does below. An application with native code must also offer a 64-bit version [@android-64bit].

**Threads and signals.** A thread created by another runtime is unknown to ART until it calls
`AttachCurrentThread()`, and there `FindClass()` finds only the classes of the system [@android-jnitips]. The runtimes of Go,
.NET and Dart also have a garbage collector: two collectors work in one process, and none sees the objects of the other. A cycle
of references that crosses the border is never freed.

**Updates at run time.** Google Play forbids applications to download DEX, JAR, or `.so` files from elsewhere. The rule makes an exception for code that runs
in a virtual machine or an interpreter with indirect access to the Android API, such as JavaScript in a web view [@play-abuse].
The system has its own rules, valid with any store: a DEX file loaded at run time must be read-only for applications that target
Android 14 or later [@android-14-dcl], and those that target Android 10 or later cannot `execve()` a
file that they have written in their own directory [@android-10-exec]. A compiler inside an application, as in Termux, has to live with this last rule.

::: {.history title="From the 2014 course"}
The slide "Programming languages" said: Java for applications and platform; C for both; JavaScript, CSS and HTML in a WebKit
object; C# with Mono for Android; and "any language for which there's a Linux compiler or interpreter". The principle still
holds, each line has changed. Kotlin has joined Java. C++ and Rust have replaced C in new platform code. The web view is
Chromium, updated like an application. Mono for Android became Xamarin, then .NET for Android, and in
November 2026 .NET 11 replaced Mono itself with CoreCLR [@dotnet-maui-coreclr].
:::

## One program, thirteen versions {#sec-lang-demo}

The example `04c-languages` searches the longest Collatz chain that starts below 30,000 (divide an even number by two, multiply an odd one by three and add one, until 1). It is a loop on integers, without memory or library, which shows the cost of the
execution and of the start of each runtime. One package contains all the versions, and one activity runs them in the same process. Here is the reference in Java:

```{.java include="04c-languages/lang/JavaLongest.java" snippet="java"}
```

A language compiled to machine code exports a C function with the name that JNI expects. The Java side declares `static native long rust(int limit)`; the Rust side is:

```{.rust include="04c-languages/lang/longest.rs" snippet="rust"}
```

Free Pascal does the same with the clause `exports`:

```{.pascal include="04c-languages/lang/longest.pas" snippet="pascal"}
```

An interpreted language needs a few lines of C between JNI and its interpreter. Those of [Lua]{.idx} are the shortest; QuickJS and Python follow the same plan:

```{.c include="04c-languages/glue/lua.c" snippet="embed"}
```

The Python program itself does not know that it runs in a telephone:

```{.python include="04c-languages/lang/longest.py" snippet="python"}
```

### What it costs {#sec-lang-costs}

The column "first" contains the load of the library, the start of the runtime, and one execution. The best of ten more executions
follows, then the size that the version adds to the APK.

| Version | First (ms) | Best (ms) | In the APK (KB) | What is in the APK |
|:--------------------|--------:|--------:|---------:|:------------------------------------------|
| Java | 81.0 | 12.7 | 0.6 | `classes2.dex` |
| Kotlin | 43.8 | 13.7 | 1.9 | `classes3.dex`, after R8 |
| Clojure | 507.4 | 69.9 | 1161.8 | `classes4.dex`: the language is a library |
| C | 5.1 | 3.9 | 3.8 | one library |
| C++20, ranges | 7.9 | 4.3 | 4.0 | one library, no `libc++_shared.so` |
| Rust, `no_std` | 11.0 | 7.2 | 3.9 | one library |
| Go | 11.0 | 7.0 | 1235.6 | one library, with its runtime |
| Free Pascal | 13.4 | 12.6 | 31.4 | one library, with the unit `system` |
| Nim | 11.6 | 9.8 | 31.1 | one library, compiled through C |
| Lua 5.5 | 92.4 | 61.5 | 273.7 | interpreter and script |
| JavaScript, QuickJS | 212.2 | 138.5 | 1082.8 | interpreter and script |
| JavaScript, WebView | 697.3 | 9.7 | 0.3 | the script only |
| Python 3.15 | 287.5 | 200.6 | 6041.1 | `libpython3.15.so`, 11 modules |

: The same function in thirteen versions: `make check` in `04c-languages`, virtual device, x86-64, loaded machine {#tbl-lang-measures}

The values belong to this machine, and move by a factor of two from one run to the next; the ratios are stable enough to read four things.

- **Compiled code stays within a factor of three or so.** The exception is Clojure, whose arithmetic calls a library that checks each overflow. Java starts in the interpreter of ART
  and reaches its speed once the JIT has compiled the loop (see the [chapter on ART](#ch-art)). Kotlin starts faster here only because it runs second, when
  the measuring code is already compiled.
- **An interpreter without a compiler costs 15 to 50 times more** than C on such a loop. V8, in the web view, has one, and competes with Java.
- **The first call is the price of the runtime.** Half a second for Clojure, which builds its own library of functions in memory, and
  0.7 s for the web view, which starts Chromium and a sandboxed process.
- **The size is that of the runtime, not of your program.** The official Python for Android weighs 6 MB for the interpreter
  alone. With OpenSSL, SQLite and the complete standard library, the total passes 20 MB.

This program allocates nothing, and draws nothing. A real application spends its time in the framework, in Binder and in the drawing,
where the language matters much less.

### How it is built {#sec-lang-build}

The build does not use Gradle: `build.sh` calls each compiler as its own tool set would. Rust, Go and Swift call the
linker of the NDK, which knows the C library of the requested API level. For Go, three variables and one mode are enough:

```{.bash include="04c-languages/build.sh" snippet="go"}
```

Python arrives already compiled from python.org. The official package is an *embedded* Python: libraries and modules, but no
command to start [@python-android]. The application starts it with a configuration that ignores the environment:

```{.c include="04c-languages/glue/python.c" snippet="start"}
```

::: warning
Free Pascal 3.2.2, the current stable version, gives to the linker a script that aligns the segments on 4 KB. Its libraries do not load on a
device with pages of 16 KB. The example compiles to object files only and links them with the NDK. Check your own libraries with
`llvm-readelf -lW`: the last column of the `LOAD` lines must be `0x4000`.
:::

## Languages that become DEX {#sec-lang-dex}

The versions and dates of the four following tables were read in the release pages of the projects and in the registries of packages (Maven Central, Google Maven, npm, PyPI, NuGet) on
December 24, 2026. "Not verified" means that no first-hand source could be read. Google documents and supports four languages for applications: Java,
Kotlin, C and C++. Everything else is supported by its own community or vendor.

| Language | State, December 2026 | Maintainer, license | Remark |
|:-------------|:----------------------|:--------------------|:------------------------------------------|
| Java | language level 21 in AOSP | OpenJDK, GPL with exception | the reference ([appendix E](#app-java)) |
| Kotlin | 2.5.0 | JetBrains, Apache 2.0 | preferred by Google (see the [chapter on Kotlin](#ch-kotlin)) |
| Scala | 3.10.1; 2.13.18 (Sep 8) | Scala Center and others, Apache 2.0 | no official tool; small community plugins |
| Groovy | 6.0.2 (Dec 19) | Apache | **stopped on Android**: plugin unusable since Gradle 6 [@groovy-android] |
| Clojure | 1.12.8 (Dec 2) | Clojure team, EPL | compiled in the example; no official tool |
| Oxygene | not verified | RemObjects, commercial | Pascal, C#, Go, Swift to Java bytecode [@elements-android] |
| JRuby (Ruboto) | 1.6.1 (2017) | community | **dormant**, last commit in 2023 |
| BASIC (B4A) | SDK of July 2025 | Anywhere Software, free | sources active in October 2026 |
| Blocks (App Inventor) | nb207a (Oct 30) | MIT, Apache 2.0 | visual, for teaching |
| Blocks (Kodular) | 2026.05.3 (Sep 27) | Kodular | from App Inventor, API level 23 [@kodular-2026] |
| Processing | 4.6.1 (July 2024) | Processing Foundation | **no release since**; last commit in January 2025 |

: Languages compiled to DEX {#tbl-lang-dex}

D8 does not ask which compiler wrote a class file. Three things can still break a [JVM language]{.idx key="JVM languages"}. Its library may
use classes that Android does not have (`java.lang.management`, Swing). It may generate class files at run time, which ART
cannot load: the interactive prompt of Clojure and the dynamic parts of Groovy need this. And its library is large: R8 reduces that of Kotlin to
the functions that are called, but cannot do it for Clojure, whose functions are found by name at run time.

## Languages that become machine code {#sec-lang-native}

| Language | State, December 2026 | Maintainer, license | For Android |
|:-------------|:----------------------|:--------------------|:------------------------------------------|
| C, C++ | Clang of the NDK | Google and LLVM, Apache 2.0 | supported by Google |
| Rust | 1.101.0 (Dec 24) | Rust project, MIT or Apache 2.0 | targets of tier 2, with `std`; `cargo-ndk`, `jni` |
| Go | 1.27.5 (Dec 8) | Google, BSD | `gomobile`: no version, last commit on Dec 10 |
| Swift | 6.3 (Mar 24) | Swift project, Apache 2.0 | first official SDK for Android [@swift-63] |
| Free Pascal | 3.2.2 (2021); Lazarus 4.8 | community, GPL and LGPL | LAMW: commits in Nov 2026, no release |
| Delphi | RAD Studio 13.2, not verified | Embarcadero, commercial | FireMonkey; documentation closed to our tools |
| Nim | 2.4.4 (Dec 14) | community, MIT | C code, then the NDK [@nim-android] |
| Zig | 0.17.1 (Nov 2) | Zig foundation, MIT | before 1.0; needs the NDK for the C library |
| D (LDC) | 1.43.0 (Aug 30) | community, BSD | the compiler has an Android target |
| V | 0.5.3 (Dec 5) | community, MIT | before 1.0; tool `vab` |
| Haxe | 4.3.7 (May 19) | Haxe Foundation, GPL and MIT | through C++; OpenFL 9.5.2 |
| Kotlin/Native | 2.5.0 | JetBrains, Apache 2.0 | targets `androidNative*`; Kotlin on ART is simpler |
| C#, NativeAOT | .NET 11 (Nov 10) | Microsoft, MIT | experimental on Android [@maui-runtimes] |
| Ada | not verified | FSF, AdaCore | no ready compiler for Android found |

: Languages compiled to machine code {#tbl-lang-native}

**[Rust]{.idx key="Rust!in applications"}** is the best equipped after C++. The Android targets are maintained by engineers of Google [@rust-android],
`cargo ndk` calls Cargo with the right linker, the crate `jni` wraps JNI in safe types, and `android-activity` replaces the loop of a native application. UniFFI, from Mozilla, generates
Kotlin code from a Rust interface ([next chapter](#sec-cross-logic)).

**[Go]{.idx key="Go!in applications"}** has two modes. `gomobile bind` makes an AAR from a package, with Java classes that call it; `gomobile build` makes an entire application, which draws with OpenGL ES.
The tool is alive but experimental in spirit: it has never had a release number. Fyne (2.8.5) and Gio (0.10.3) add widgets that they draw
themselves. The runtime costs 1.2 MB, and is worth it when the logic exists in Go already: VPN and
synchronization programs are the typical case.

**[Swift]{.idx key="Swift!on Android"}** became an official Android language on the side of Swift, not on that of Google: a workgroup of the Swift project publishes
the SDK since version 6.3. The interface of the application stays in Kotlin.

**[Free Pascal]{.idx key="Pascal!Free Pascal, Lazarus"}** has produced Android libraries for more than ten years. LAMW, a wizard for Lazarus, generates the Java part and draws with real Android widgets. The stable compiler dates from 2021; the
processors and the alignment of 2026 are better supported in the development version (3.3.1). Delphi is its commercial cousin: one more renderer of its own, FireMonkey.

## Languages that bring their runtime {#sec-lang-vm}

| Language | State, December 2026 | Maintainer, license | For Android |
|:----------------|:-----------------------|:-------------------|:--------------------------------------|
| Python (CPython) | 3.15.3, 3.14.11 (Dec 8) | PSF | official packages, embedded only |
| - Chaquopy | 17.2.0 (Oct 26) | MIT | plugin of Gradle, API level 24 |
| - Kivy, Buildozer | 2.3.2 (Nov 8), 1.6.0 (May 12) | MIT | own widgets, OpenGL; Pyjnius 1.9.0 |
| - BeeWare | Briefcase 0.4.8, Toga 0.6.0 (Dec) | BSD | widgets of Android, on Chaquopy |
| - PySide6 | 6.12.1 (Dec 1) | Qt Company, LGPL or commercial | the widgets of Qt |
| JavaScript | QuickJS-ng 0.19 (Dec 23) | MIT | a library of 1 MB; no web view |
| C#, F# | .NET for Android 37.2 (Dec 8) | Microsoft, MIT | API level 24; all the API of Android |
| Lua | 5.5.1 (Aug 5) | PUC-Rio, MIT | embedded; Solar2D and LÖVE for games |
| PHP | NativePHP 4.10.2 (Dec 22) | NativePHP | PHP in the APK, pages in a web view |
| Elixir | elixir-desktop, active | community | Erlang machine and a web view |
| Scheme | LambdaNative, active | community, BSD | Gambit, compiled through C |
| Ruby | RubyMotion | commercial | **no news since 2020** |
| Shell, Perl, others | Termux 0.118.3 (May 2025) | community, GPL | a terminal, not an application |

: Languages that ship a runtime {#tbl-lang-vm}

**[Python]{.idx key="Python!on Android"}** changed status in 2024: since version 3.13 Android is a platform of CPython itself, of tier 3 [@pep-738], and python.org distributes
packages for ARM64 and x86-64. The documentation sends application authors to tools built above it [@python-android]. Chaquopy suits an Android project that needs some Python:
the rest stays in Kotlin, and packages with C code come from its own repository. Kivy and BeeWare suit a project written in Python only; the first draws its widgets, the second uses those of Android. The check to do first is
that of the C extensions: each one needs a build for Android, aligned on 16 KB.

**[C#]{.idx key="C# and .NET"}** is the only one of this table whose tools expose the *whole* Android API, by generated classes. .NET 11 executes on CoreCLR, with a part of the code compiled in advance. The [next chapter](#ch-cross-platform)
describes what MAUI, Avalonia, and Uno draw above it.

**[JavaScript without a page]{.idx key="JavaScript!engines"}.** To evaluate rules or expressions, neither a web view nor an engine in the APK is necessary: the Jetpack library `javascriptengine` (1.1.1) runs V8 of the WebView package in an isolated process, with a limit on the memory
[@android-jsengine]. It depends on the WebView of the device, as every web solution does.

**[Termux]{.idx}** gives a shell and thousands of packages compiled for Android: Perl, Ruby, compilers. It is an excellent laboratory, and no way to distribute an application.

## Frameworks, one line each {#sec-lang-frameworks}

The [next chapter](#ch-cross-platform) compares them. "API" is the lowest Android level that the documentation or the project announces.

| Framework | Language | Version, date in 2026 | API | Draws with |
|:----------------------|:-------------------|:----------------------|:----|:---------------------------|
| Flutter | Dart 3.14 | 3.50.4 (Dec 21) | 24 | its engine, Impeller |
| Compose Multiplatform | Kotlin | 1.13.0 | - | Jetpack Compose on Android |
| React Native | JavaScript, TypeScript | 0.89.1 (Dec 15) | - | widgets of Android |
| NativeScript | JavaScript, TypeScript | 9.2.2 (Dec 23) | - | widgets of Android |
| Lynx, Valdi | TypeScript | 4.3.0, 1.0.0 (Dec) | - | widgets of Android |
| .NET MAUI | C#, F# | 11.0.20 (Dec 7) | 24 | widgets of Android |
| Uno Platform | C# | 7.0.65 (Nov 13) | 24 | Skia |
| Avalonia | C#, F# | 12.2.2 (Dec 15) | - | Skia |
| Qt, QML | C++, QML, Python | 6.12.1 (Nov 23) | 28 | its scene graph |
| Slint | Rust, C++ | 1.19.1 (Nov 24) | - | its renderer |
| Capacitor, Ionic | JavaScript | 9.2.1, 9.1.2 (Dec) | 26 | web view |
| Cordova | JavaScript | android 15.1.0 (Jul 22) | 24 | web view |
| Tauri | Rust, JavaScript | 2.13.1 (Dec 12) | - | web view |
| Trusted Web Activity | JavaScript | Bubblewrap 1.28.1 (Dec 1) | - | the browser |
| Unity | C# | 6.3 LTS; 6.5 (Jun 15) | 26 | its engine |
| Unreal Engine | C++ | 5.9 in the documentation | 26 | its engine |
| Godot | GDScript, C#, C++ | 4.8 (Dec 10) | - | its engine |
| libGDX | Java, Kotlin | 1.14.2 (Jun 5) | - | OpenGL ES |
| Solar2D | Lua | 2026.3740 (Dec 19) | - | OpenGL ES |
| LÖVE | Lua | 11.5 (Dec 2023) | - | OpenGL ES |
| Gluon Mobile | Java, JavaFX | not verified | - | JavaFX, native image |

: Frameworks and engines; a dash means "not verified" {#tbl-lang-frameworks}

## What AOSP uses and accepts {#sec-lang-aosp}

No document of Android publishes the proportion of each language. It can be measured without downloading the sources: Git transfers the list of the files of a revision alone. The [table](#tbl-lang-aosp) counts the files of the projects of
our build, without headers and without the directories of tests.

| Project | Java | Kotlin | C++ | C | Rust | Go | Python |
|:------------------------------------|------:|------:|------:|----:|-----:|----:|----:|
| `frameworks/base` | 14038 | 9070 | 952 | 10 | 27 | 2 | 57 |
| `packages/apps/Settings` | 2856 | 1609 | 0 | 0 | 0 | 0 | 1 |
| `frameworks/native` | 70 | 0 | 801 | 4 | 104 | 0 | 18 |
| `frameworks/av` | 0 | 0 | 1490 | 57 | 2 | 0 | 8 |
| `art` | 308 | 0 | 864 | 2 | 0 | 4 | 71 |
| `system/core` | 0 | 0 | 411 | 20 | 29 | 0 | 8 |
| `system/security` | 2 | 0 | 36 | 0 | 72 | 0 | 1 |
| `packages/modules/Bluetooth` | 461 | 295 | 946 | 32 | 274 | 0 | 27 |
| `packages/modules/Virtualization` | 16 | 73 | 17 | 3 | 379 | 1 | 7 |
| `build/soong` | 0 | 19 | 1 | 0 | 0 | 938 | 84 |

: Source files by language in some projects of Android 17 QPR2 {#tbl-lang-aosp}

Java and Kotlin make the framework and the applications, C++ the native services, and [Rust]{.idx key="Rust!in the platform"} the recent parts that face untrusted data:
keys, virtual machines, Bluetooth, DNS. Go is the language of the build system alone. On the device, the strings of the Rust library appear in 29 of the 236 files of `/system/bin`,
among them `init`, `keystore2` and `bpfloader`. Google counted about 5 million lines of Rust in the platform in November 2025, and attributes to this change the fall of memory safety errors below
20% of the vulnerabilities [@google-rust-2025]. The same article says that changes in Rust need 25% less time in review than those in C++.

![Which languages are possible for a component](figures/ch04c-decide.pdf){#fig-lang-decide width=98%}

What Soong can compile limits the choice inside the tree (see the [chapter on `Android.bp`](#ch-androidbp)):

| Component | Languages | Modules of Soong |
|:-------------------------|:------------------------------|:------------------------------------------|
| Application | Java, Kotlin; C++, Rust by JNI | `android_app`, `jni_libs` |
| Application, prebuilt | any | `android_app_import` |
| Service in `system_server` | Java, Kotlin; C++, Rust by JNI | `java_library` |
| Daemon, command | C++, Rust, C | `cc_binary`, `rust_binary` |
| Command, by `app_process` | Java, Kotlin | `java_binary` |
| HAL, or its client | the backends of AIDL | `aidl_interface`: Java, C++, NDK, Rust |
| Filter in the kernel | C | `bpf` |
| Tool of the build machine | Python, Go, Java, Rust, C++ | `python_binary_host`, `blueprint_go_binary`... |

: Languages of a component compiled in the AOSP tree {#tbl-lang-soong}

The default levels are recent and are set by the tree, not by the module: GNU C++23 and C23 (`build/soong/cc/config/global.go`), Rust 1.96 with the edition 2024 (`build/soong/rust/config/global.go`), Java 21 (`build/soong/java/sdk.go`), Kotlin 2
(`build/soong/java/base.go`). Rust crates come from `external/rust/`, not from the network: a dependency that is not there must be imported and reviewed. The interfaces decide too. A component that exchanges messages by Binder needs
one of the four [backends of AIDL]{.idx key="AIDL!backends"} [@aosp-aidl-backends]; Go, Swift or Python have none.

::: tip
For a new daemon, take Rust. This is an opinion, but a founded one: the build system, Binder, the log, properties and the tests are there, and the platform team does the same for new code. Take C++ when most of the
work is a call to a C++ library of the platform.
:::

## Choosing {#sec-lang-choose}

| Need | Language and tool set | Why |
|:----------------------------------|:------------------------------|:-------------------------------------|
| Application for Android only | Kotlin, Jetpack | the documentation, the API, the tools |
| Privileged or persistent application | Kotlin or Java, in the tree | hidden API, resources of the platform |
| Existing library in C or C++ | JNI, thin layer in Kotlin | nothing to translate |
| New library: parser, protocol, codec | Rust, UniFFI | safety; the same code on iOS and Linux |
| Existing logic in Go | `gomobile bind` | one AAR, 1.2 MB |
| Existing application in Delphi or Lazarus | Delphi, LAMW | keep the code; plan the exit |
| Scientific code in Python | Chaquopy | NumPy and others are compiled already |
| Rules that change without a new version | Lua, or `javascriptengine` | the rule is data, not a DEX file |
| Same application on iOS or on desktops | see the [chapter on cross-platform frameworks](#ch-cross-platform) | a question of framework |
| Teaching, first prototype | App Inventor, Python | an hour to the first result |

: Which language for which need (opinions of the author) {#tbl-lang-choose}

A product that must be maintained for ten years asks other questions than a demonstration. The language will survive; its tools for Android may not. Of the projects listed above, Ruboto, RubyMotion,
the plugin of Groovy, and the Android mode of Processing have stopped, each one after a promising start. Before you choose, check five points:

1. Who pays? A company, a foundation with several members, or two volunteers?
2. How fast did the tool follow the last obligations of Android: 64 bits, API level of the year, pages of 16 KB?
3. Can you rebuild it from its sources, without the servers of the project, in five years?
4. Can the native part be debugged with a tombstone and `simpleperf` (see the [chapter on memory](#ch-memory)), or is it a black box?
5. If it stops, what is lost: the user interface only, or the logic too?

For the last point, the separation between a library of logic and a thin interface is the best insurance, whatever the language.
System applications have one more constraint: they are updated with the image, and must follow each new version of the platform on the day of the port. Java and Kotlin, compiled in the tree,
are recompiled with it; a prebuilt package with its own runtime waits for its author.

::: exercises
1. Run `make check` in `04c-languages` twice, then disable the JIT for the application
   (`setprop dalvik.vm.usejit false` needs a restart of the zygote; `pm compile -m speed -f org.example.polyglot` is
   gentler). Which lines of the table change?
2. Add a fourteenth version in the language of your choice. Which of the four ways does it take? How many bytes does it add?
3. Add `strings` and a sort to the program. Does the order of the languages change?
4. Read the segments of `libpython3.15.so` and of `liblongest_pascal.so` with `llvm-readelf -lW`. Then link the Pascal version with the script of its compiler, and compare.
5. Count the languages of your own `vendor/` directory with `git ls-files`. Which parts face data that come from outside?
6. In the web view version, where is the function executed: in which process, under which user identifier? Use `ps -AZ`.
7. Why can `gomobile` not generate an AIDL interface that a HAL accepts? What would you do to write a daemon in Go in spite of this?
:::
