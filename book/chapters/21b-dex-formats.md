# The Java Stack over Time: File Formats and Performance {#ch-dex}

[Chapter 27](#ch-art) explained how the Android Runtime executes a program today. This chapter opens the
files. A Java class crosses about ten formats between the source and the memory of a process: `.class`,
`.dex`, `.vdex`, `.odex`, `.art`, `.prof`, `.dm` and others. We say for each one what it contains, who writes it, who
reads it, and how it changed from Android 1.0 to Android 17. The history comes first because it explains the
formats; the last part measures what they bring, on our device, and quotes the figures published for the
versions that we cannot run.

## Eighteen years of runtimes {#sec-dex-history}

### Why not a Java virtual machine {#sec-dex-why}

The first Android phones had little memory, a slow flash and no swap space. The designers of
[Dalvik]{.idx key="Dalvik"} wrote down what this implied (`dalvik/docs/dexopt.html`, still readable in the tag
`android-2.2_r1`) [@dalvik-dexopt]. In a usual Java virtual machine, each class is extracted from a compressed archive and parsed
into the heap: every process has its own copy, and the start is slow. Dalvik decided instead that:

- many classes are put in one file, so that they share their strings and constants;
- the file is used as it is, mapped read-only, and its pages are shared by all the processes;
- the bytecode is verified, and as much as possible before the execution;
- whatever needs to rewrite the bytecode is done in advance, because a shared page cannot be modified.

These four rules are still those of ART. The instructions are different as well. The Java virtual machine has a
*stack*: an instruction takes its operands from the top and pushes its result. Dalvik has
[registers]{.idx key="DEX!registers"}: an instruction names them. Compare `return a < b ? a : b`, from our example `21-dex`,
in both forms:

```text
javap -c Sample.class                     dexdump -d classes.dex
   0: iload_0                             0000: if-ge v0, v1, 0003
   1: iload_1                             0002: return v0
   2: if_icmpge     9                     0003: return v1
   5: iload_0
   6: goto          10
   9: iload_1
  10: ireturn
```

Seven instructions in 11 bytes became three in 8 bytes. An interpreter pays for each instruction that it
fetches and dispatches, so fewer and larger instructions suit it. The advantage is much smaller once the code is compiled,
because a compiler assigns the registers of the processor in both cases.

### The runtime, release by release {#sec-dex-runtimes}

| Release | What changed for the Java code | Evidence |
|---|---|---|
| 1.0 (2008) | Dalvik: interpreter only; `dexopt` writes `.odex` | [@dalvik-dexopt] |
| 2.2 (2010) | trace [JIT compiler]{.idx key="JIT compiler!history"} | [@dalvik-jit] |
| 2.3 (2010) | concurrent garbage collector | [@android-23-highlights] |
| 4.4 (2013) | ART in the source, chosen by a property; Dalvik by default | `JniInvocation.cpp` |
| 5.0 (2014) | ART only; everything is compiled at the installation | [@intro-lollipop] |
| 7.0 (2016) | interpreter, JIT and profiles; compilation when idle; app images | [@android-nougat] |
| 8.0 (2017) | `.vdex`; concurrent copying collector; faster interpreter | [@art-improvements] |
| 9 (2018) | profiles from the cloud in `.dm` files; compact DEX | [@art-cloud-profiles] |
| 10 (2019) | generational collection; the runtime becomes a module | [@android-10-highlights] |
| 11 (2020) | the interpreter `nterp` appears | `mterp/nterp.cc` |
| 12 (2021) | ART updated through Google Play; bytecode no longer rewritten | [@art-module] |
| 13 (2022) | JNI up to 2.5 times faster; more verification at installation | [@android-13-aosp] |
| 14 (2023) | ART Service and `artd`; collector based on `userfaultfd`, announced with 13 | [@art-service; @android-13-aosp] |
| 16 (2025) | machine code delivered with the APK (`.sdm`) | `ArtConstants.aidl` |
| 17 (2026) | generational collection for the new collector; no compact DEX | [@android-17-notes] |

: The main changes of the runtime {#tbl-dex-history}

Three turns deserve a comment.

**5.0: compile everything.** Installing an application meant compiling all of it. The code was fast from the first second,
but large applications took minutes to install, and after a system update the user looked at the message
"Optimizing app 12 of 140" (`android_upgrading_apk` in the resources of the framework). The machine code also took much more space than the bytecode.

**7.0: compile what is used.** The installation compiles nothing. The interpreter and the JIT start at once, record a
[profile]{.idx key="profile (ART)!history"}, and `dex2oat` compiles the methods of the profile when the device is idle and
charging. The documentation of Android 7.0 speaks of installations that went from minutes to seconds [@android-nougat].
Its weakness is the first days, before a profile exists. Since Android 9, Google Play has sent a profile
made from other users with the application, and *baseline profiles* let the developer write one.

**10 to 14: the runtime leaves the system.** The [ART module]{.idx key="ART module"} was called Runtime in Android 10, was fixed
in the system image of Android 11, and has been updatable since Android 12 [@art-module]. The number of the release no longer tells
which runtime a phone has. The history of the new garbage collector shows it: its announcement says that it comes to Android 13
devices "in an upcoming Google Play system update" [@android-13-aosp]. The file `mark_compact.h` is indeed absent from the source of
Android 13 and present in the source of Android 14.

::: {.history title="From the 2014 course"}
The course was given in the middle of the first turn. It described `dexopt`, the trace JIT and
`/data/dalvik-cache`, and showed the format of the DEX file with eight diagrams. Everything about Dalvik is now
history, but the diagrams would still be right: the tables of a DEX file did not change between the version 035
of 2008 and the version 039 that D8 produces for our example.
:::

### The class library and the language {#sec-dex-libcore}

The runtime executes bytecode; `java.util.HashMap` must come from somewhere else. Up to Android 6.0,
[libcore]{.idx key="libcore"} was derived from *Apache Harmony*, a free implementation of the Java library. Android 7.0
replaced it with the code of [OpenJDK]{.idx key="OpenJDK"}. The change is visible in one file: `HashMap.java` is in
`luni/` with the Apache license in the tag `android-6.0.0_r1`, and in `ojluni/` with the license
and the copyright of Oracle in `android-7.0.0_r1`. The names of the two JAR files keep the trace: `core-oj.jar` for the code of OpenJDK,
`core-libart.jar` for the rest. Since then the library has followed the long-term versions: OpenJDK 11 in Android 13 and OpenJDK 17
in Android 14 [@android-jdks]. It belongs to the ART module, so it is updated with it.

The language is a different question, because the compiler can translate new constructions for old
devices. This is [desugaring]{.idx key="desugaring"}: a lambda expression becomes an ordinary class, a default method of an interface becomes
a static method in another class. It works for the library too: `coreLibraryDesugaring` puts in the application
its own copy of the classes, such as `java.time`, that the device does not have [@android-java8].

| Tool | Period | Role |
|---|---|---|
| [dx]{.idx key="dx (compiler)"} | 2008-2018 | `.class` to `.dex` |
| [Jack]{.idx key="Jack (compiler)"} and Jill | 6.0 to 8.1 in AOSP | Java source to `.dex` directly, with its own library format; deprecated in March 2017 |
| ProGuard | until R8 | shrinks and renames, before `dx` |
| [D8]{.idx key="D8 (compiler)"} | default since Android Studio 3.1, April 2018 | `.class` to `.dex`, with desugaring |
| [R8]{.idx key="R8 (compiler)"} | since then | D8, plus the work of ProGuard in one step |

: The compilers that produce DEX files [@android-jack; @android-d8; @java8-future] {#tbl-dex-tools}

Jack failed for an instructive reason. It read Java source, whereas annotation processors, bytecode analyzers and bytecode rewriters expect
the usual compiler and its `.class` files. Google judged the cost of the change too high for them [@java8-future]. D8 keeps `.class` as the common
input. [Kotlin]{.idx key="Kotlin"}, announced as an official language two months after the end of Jack
[@kt-2017], needs nothing special from Android for this reason: its compiler produces `.class` files.

## The DEX file {#sec-dex-file}

### From many .class files to one .dex {#sec-dex-class}

A [.class file]{.idx key="class file (.class)"} begins with `cafebabe` and describes one class. Its *constant pool* contains everything that the class names:
79 entries for the small `Sample.java` of our example, among which `java/lang/Object`, `<init>` and `()V`, present in almost every class of the world.
A [DEX file]{.idx key="DEX!format"} holds many classes that share the same tables, so a string or the
name of a method is stored once.

The file is made of a header, then of sorted tables with entries of fixed size, then of a data area ([figure](#fig-dex-layout)).
Nothing is parsed twice: the file is mapped, and an entry is reached by its index.

```{.stack caption="Layout of a DEX file. The header gives the position and the size of each table; the map lists everything." #fig-dex-layout}
Header [blue]: magic, version | Adler-32 | SHA-1 | sizes and offsets *2
Tables [green]: string_ids | type_ids | proto_ids | field_ids | method_ids | class_defs
Data [yellow]: code | class_data | string_data | type_list | debug_info
End [gray]: map_list
```

Table         Entry     Content
------------- --------- ------------------------------------------------------------------
header        112, 120  magic, Adler-32, SHA-1, size and offset of every table
string_ids    4 bytes   offset of the text (modified UTF-8), sorted
type_ids      4 bytes   index of a descriptor: `I`, `[J`, `Ljava/lang/String;`
proto_ids     12 bytes  return type and types of the arguments
field_ids     8 bytes   class, type, name
method_ids    8 bytes   class, prototype, name; also for the methods of *other* files
class_defs    32 bytes  one per class defined here: flags, superclass, offset of `class_data`
data          variable  code, strings, annotations, debug information, `map_list`

: Sections of a DEX file {#tbl-dex-sections}

The entries refer to each other ([figure](#fig-dex-tables)). An instruction that calls a method contains only the index of
its `method_id`. This entry leads to the class, the prototype and the name, which lead to the strings.

![How the tables of a DEX file describe the method min(). Blue: fixed-size tables; yellow: data area.](figures/ch21-dex.pdf){#fig-dex-tables width=92%}

The example `21-dex` reads all of this without a library:

```{.python include="21-dex/dexread.py" snippet="access"}
```

Two encodings appear in this code. [ULEB128]{.idx key="LEB128"}, borrowed from the debugging format DWARF, stores a
number with 7 bits per byte: small numbers, the most frequent, take one byte. [Modified UTF-8]{.idx key="MUTF-8"} writes the character zero with
two bytes, so that a zero always ends a string, and the characters outside the basic plane with two surrogates, as Java does.
Since the tables are sorted, ART finds a name by a binary search.

The [map_list]{.idx key="DEX!map_list"} at the end repeats the position of every section, including those that the header does not
name. It is the best way to see what a file contains:

```console
$ ./dexread.py -l bin/sample.apk
== DEX at offset 0
header                         1 at 0x000000
string_id                     33 at 0x000070
type_id                       10 at 0x0000f4
proto_id                      10 at 0x00011c
field_id                       4 at 0x000194
method_id                     13 at 0x0001b4
class_def                      2 at 0x00021c
code                           6 at 0x00025c
...
```

### Limits and checks {#sec-dex-limits}

An index of a method has 16 bits in the instructions, so one DEX can refer to 65,536 methods. This is the
[64K limit]{.idx key="DEX!64K limit"}. `method_ids` contains the methods that are *called*, not only those that are defined, which is why a
small application with large libraries could reach it. Dalvik loaded only one DEX per APK, and applications needed a
support library to add others. ART accepts several: `classes.dex`, `classes2.dex` and so on
([multidex]{.idx key="DEX!multidex"}) [@android-multidex]. The first part of `framework.jar` on our device refers to exactly
65,536 methods: D8 fills a part and begins the next one.

The header contains two sums. The *checksum* is an Adler-32 of the file after this field, the *signature* a SHA-1 of the file after itself.
They detect corruption, not attacks: anyone can compute them again. The protection of the code is the signature of
the APK ([chapter 4](#ch-apps)) or `fs-verity`. ART checks the Adler-32 when it loads a DEX that has no compiled file. To know whether a
compiled file belongs to a DEX it uses a third number, the CRC-32 of the ZIP archive, which it can read without reading the DEX.

### Versions {#sec-dex-versions}

The three digits after `dex\n` are the [version]{.idx key="DEX!version"} of the format [@art-dex-format]:

| Version | First release | What it brings |
|---|---|---|
| 009, 013 | before 1.0 | preview releases of 2007 and 2008 |
| 035 | 1.0 | the base |
| 036 | (4.0) | not a DEX version; see below |
| 037 | 7.0 | default methods of interfaces |
| 038 | 8.0 | `invoke-polymorphic`, `invoke-custom`, method handles |
| 039 | 9 | constants for method handles; in 10, hidden API flags |
| 040 | 10 | more characters allowed in names |
| 041 | 15 in the source | the container: several logical DEX in one file |

: Versions of the DEX format {#tbl-dex-versions}

The minimum API level of the application chooses the version: D8 writes 035 for an old device and 039 for our example, whose minimum is 35.
ART accepts all of them, from 035 on (`libdexfile/dex/standard_dex_file.cc`). The number 036 was skipped. A comment in this
file speaks of "an old dalvik bug" that made some versions accept it by mistake; the source of Android 4.0 does define
`DEX_MAGIC_VERS` as `036`.

The number of a version changes only when an old runtime could not read the file. The hidden API flags are an example of the
contrary: Android 10 added a section to version 039 without a new number. Only the files of the boot class path contain it, and they are
always delivered with their runtime.

### The container of version 041 {#sec-dex-container}

The [container]{.idx key="DEX!container (version 041)"} removes the waste that multidex created. Each `classesN.dex` had its own
strings, so `Ljava/lang/String;` was in all of them. In version 041, the logical DEX follow each other in one `classes.dex`, every offset
counts from the beginning of the *file*, and a part can use the data of the ones that follow. The header grows by two fields, the
size of the container and the position of this header in it.

The official page calls this version experimental in Android 16 and says that production code should not use it. This build of Android 17 does use
it for its own code: Soong adds the option of D8 when the build flag `RELEASE_USE_DEX_V41` is set and
the module targets the platform (`build/soong/java/dex.go`). Our reader prints the proof on `services.jar`:

```console
$ ./dexread.py services.jar | grep -E '==|version|string_ids|method_ids'
== DEX at offset 0
version          041
string_ids_size  213893
method_ids_size  60898
== DEX at offset 6367384
version          041
string_ids_size  213893
method_ids_size  65025
== DEX at offset 13067652
version          041
string_ids_size  213893
method_ids_size  50958
```

The three parts have the same 213,893 strings because the three headers point to one table. It is in the last part, which is
larger than the others although it defines fewer classes. In `framework.jar`, six parts share 344,833 strings.

### Hidden API flags {#sec-dex-hiddenapi}

The map of `framework.jar` shows a section that no application has:

```console
$ ./dexread.py -l framework.jar | grep -m1 hidden
hiddenapi_class_data           1 at 0x29e18c0
```

[hiddenapi_class_data]{.idx key="hidden API!flags in DEX"} gives a number for each field and method of the boot class path: public (`sdk`),
`unsupported`, `blocked`, or allowed up to a given target version (`max-target-o` to `max-target-s`;
`libartbase/base/hiddenapi_flags.h`). The build computes them and the tool `hiddenapi` writes them in the DEX.
Android 9 had no such section: it coded two bits in the access flags of each member, in combinations that have no other meaning
(`hidden_api_access_flags.h`). [Chapter 27](#sec-art-hidden) shows how ART
uses them.

## Instructions {#sec-dex-insns}

An instruction is a sequence of 16-bit units. The first byte is the operation, and the operation determines the
[format]{.idx key="DEX!instruction formats"} of the rest. The name of a format says it: `35c` means three units,
five registers at most, and one constant index.

| Format | Layout of the units | Example |
|---|---|---|
| `10x` | `op 00` | `return-void` |
| `12x` | `op`, B and A (4 bits each) | `move vA, vB` |
| `22c` | `op`, B and A, index | `iget vA, vB, field@CCCC` |
| `22t` | `op`, B and A, offset | `if-ge vA, vB, +CCCC` |
| `23x` | `op`, AA, BB, CC | `add-int vAA, vBB, vCC` |
| `35c` | `op`, count, index, up to 5 registers | `invoke-virtual {vC, vD}, method@BBBB` |
| `3rc` | `op`, count, index, first register | `invoke-virtual/range` |
| `51l` | `op`, AA, 64-bit constant | `const-wide` |

: The most frequent instruction formats [@art-bytecode] {#tbl-dex-formats}

Four bits are enough for the registers `v0` to `v15`. A method can have 65,536, but an instruction that has only 4 bits for a register
cannot name the others, and D8 adds moves when a method is too large. The arguments arrive in the last registers of the
frame, so `min()`, which has two registers and two arguments, finds them in `v0` and `v1`.

The table has 256 places and some have always been left free. Dalvik used them for
[quickened instructions]{.idx key="DEX!quickened instructions"}: `dexopt` replaced `iget vA, vB, field@CCCC` with `iget-quick`, whose
last unit is directly the offset of the field in the object, and a virtual call with the index in the table of the class. The
interpreter no longer had to look for the field, but the result was valid only for one exact version of the framework. ART
did the same from Android 4.4 to Android 11, whose list of instructions has sixteen names in `-quick`. In Android 12, the
compiler that rewrote them (`dex_to_dex_compiler.cc`) is gone and these places are free again. The interpreter keeps a small
cache per thread instead (`interpreter_cache.h`, 256 entries), and the DEX is never modified.

There is one official text form of DEX, the output of `dexdump`, that nothing can read back. *Smali* fills this need: it is an assembler and a
disassembler written outside AOSP, whose syntax most analysis tools use.

## What dexopt and dex2oat write {#sec-dex-oat}

### The first .odex {#sec-dex-odex}

For Dalvik, an `.odex` was a modified copy of the DEX. It began with `dey\n036`, then a small header with three pairs
offset-length, for the DEX, for the list of the files on which it depends, and for precomputed data (`DexOptHeader` in
`dalvik/libdex/DexFile.h`). The dependencies matter: a field offset is valid only if the framework is exactly the same.
Changing `framework.jar` made all the `.odex` of the device wrong. This constraint is still the main difficulty today.

ART kept the extension and changed everything else. Do not trust a tool or a web page that
opens an `.odex` without saying which of the two it expects.

### OAT: machine code in an ELF file {#sec-dex-oatfile}

An [OAT file]{.idx key="odex and oat files!format"} is a shared library in ELF format, with the names `.odex` for an application and
`.oat` for the boot class path. Ordinary tools such as `readelf` and `simpleperf` can therefore open it.

```{.stack caption="Layout of an .odex file of ART" #fig-dex-oat}
ELF [gray]: ELF header | dynamic symbols `oatdata`, `oatexec`, `oatbss`
.rodata [blue]: OAT header | key-value store | OatDexFile *2 | OatClass *2 | stack maps
.text [green]: compiled methods *4
.bss [yellow]: resolved classes, strings and methods *3
Debug [gray]: .gnu_debugdata: names of the methods, compressed *3
```

The OAT header is the beginning of `.rodata`: the magic `oat\n`, the version, a checksum, the instruction set, then a
*key-value store* of texts. Our second reader, `artfile.py`, finds it from the section headers of the ELF file:

```console
$ ./artfile.py services.odex
services.odex: ELF, 4714424 bytes
  section .rodata: 1276320 bytes
  section .text: 3302101 bytes
  section .gnu_debugdata: 94104 bytes
  oat 281 for x86_64, checksum b7c0af05, 3 dex files
  compilation-reason = prebuilt
  compiler-filter = speed-profile
  concurrent-copying = false
  debuggable = false
```

The *stack maps* say, for each point where the execution can stop, which registers contain references. The garbage
collector needs them, and so does a return to the interpreter. They explain why `.rodata` weighs a quarter of the file.

The compiled code calls another method through `.bss`, a table filled at the first call: the code itself is never modified
and its pages stay shared.

### VDEX: the result of the verification {#sec-dex-vdex}

Android 8.0 separated from the OAT file everything that stays valid when the framework changes. The
[VDEX file]{.idx key="vdex file!format"} has a table of sections:

```console
$ ./artfile.py services.vdex
services.vdex: VDEX, 386288 bytes
  vdex 027
  checksums: 12 bytes at 60
    0614d151 0614d151 0614d151
  dex files: 0 bytes at 0
  verifier deps: 189594 bytes at 72
  type lookup tables: 196620 bytes at 189668
```

- **checksums**: the CRC-32 of each `classes.dex`, to know whether the file still matches the JAR;
- **dex files**: a copy of the DEX, only when it cannot be mapped from the archive, because it is compressed or not aligned;
- **[verifier dependencies]{.idx key="verifier dependencies"}**: what the verification of each class assumed about the classes of other files, for
  example "`ArrayList` can be assigned to `List`". After an update, ART checks these few facts instead of
  verifying all the code again;
- **type lookup tables**: hash tables from the name of a class to its `class_def`.

::: tip
The CRC-32 `0614d151` is the thread that links the files. `unzip -v services.jar` prints it for `classes.dex`, the
VDEX repeats it, and the profile contains it too. When a precompiled file is refused, compare them first. The test of
`21-dex` does it for four files.
:::

### ART images: a heap in a file {#sec-dex-artimage}

An [.art file]{.idx key="ART image (.art file)"} contains Java objects as they are in memory: `Class`, `String`, arrays of methods, and next
to them the C++ structures `ArtMethod` and `ArtField`. It is mapped, its pointers are corrected if the address is not the expected one, and the classes
exist without having been loaded.

```console
$ ./artfile.py boot.art services.art
boot.art: ART image, 936720 bytes
  art 120: boot image, 14 component(s)
  address 70000000, 36044800 bytes reserved, checksum 1cf828c1, ... of the oat 280f7406
services.art: ART image, 879952 bytes
  art 120: app image, 1 component(s)
  address 72444000, 0 bytes reserved, checksum 960e515f, ... of the oat b7c0af05
  needs the boot image 70000000-72444000, checksum 09566d88
```

The [boot image]{.idx key="boot image (ART)!format"} is as old as ART. The *app image*, the same thing for one
application, came with the profiles of Android 7.0, since the profile says which classes the start needs. An app image refers to objects
of the boot image by their address: the last line shows the dependency.

### Compact DEX, a format that came and went {#sec-dex-cdex}

Android 9 introduced [compact DEX]{.idx key="compact DEX (cdex)"}, magic `cdex`, version 001. `dex2oat` wrote it in the VDEX: the
code items had a shorter header, and several DEX shared one data area. An application never contained it; the
purpose was to use less memory for the mapped file. It required a copy of the DEX, though, and the direction
became the opposite one: leave the DEX uncompressed in the APK, aligned on 4 bytes, and map it from there. The class `CompactDexFile` is
in the source of Android 16 and no longer in that of Android 17, whose test of `dex2oat` calls them "the now removed
compact dex files". The container of version 041 now shares the data, in the standard format.

### Versions of these files {#sec-dex-artversions}

All these formats are private. They have a version number, checked for equality: a file written by another version of ART is
ignored and produced again. The numbers show how fast each part moved:

| Release | OAT | ART image | VDEX | Profile |
|---|---|---|---|---|
| 4.4 | 007 | 005 | - | - |
| 5.0 | 039 | 009 | - | - |
| 6.0 | 064 | 017 | - | - |
| 7.0 | 079 | 029 | - | 001 |
| 8.0 | 124 | 043 | 006 | 005 |
| 9 | 138 | 056 | 019 | 010 |
| 10 | 170 | 074 | 021 | 010 |
| 11 | 183 | 085 | 021 | 010 |
| 12 | 195 | 099 | 027 | 015 |
| 13 | 225 | 106 | 027 | 015 |
| 14 | 230 | 108 | 027 | 015 |
| 15 | 244 | 111 | 027 | 015 |
| 16 | 259 | 118 | 027 | 015 |
| 17 | 275 | 119 | 027 | 015 |
| 17 QPR2 | 281 | 120 | 027 | 015 |

: Version of the private formats in the first source tag of each release {#tbl-dex-artversions}

The OAT format changes many times between two releases, since a modification of the compiled code or of the interface with the runtime
needs a new number. VDEX and the profile have not moved since Android 12, the release in which the module became updatable.

## Profiles and delivery {#sec-dex-profiles}

### .prof {#sec-dex-prof}

A [profile]{.idx key="profile (ART)!file format"} says which classes a program loads at its start, and which methods it uses. For ART it is a
binary file with magic `pro\0`, four to eight sections, compressed with zlib except the first one:

```console
$ ./artfile.py services.jar.prof
services.jar.prof: ART profile, 51963 bytes
  profile 015 (application)
  dex files: 84 bytes
    services.jar: checksum 0614d151, 10614 types, 60898 methods
    services.jar!1: checksum 0614d151, 10486 types, 65025 methods
    services.jar!2: checksum 0614d151, 9209 types, 50958 methods
  extra descriptors: 1115 bytes, 3853 inflated
  classes: 1289 bytes, 3832 inflated
  methods: 49399 bytes, 120580 inflated
```

It names a method by its index in a DEX with a given checksum, so it is worth nothing for another version of the application.
Version 016 is the variant for the boot class path, which also counts the processes that use each method. The text form
is made of one line per method or class, where `H` means hot, `S` startup and `P` used after the startup:

```{.text include="21-java-bench/profile.txt"}
```

[profman]{.idx key="profman"} converts the text to the binary form, merges two profiles, and prints them. On the device, SELinux lets only `installd` and
`artd` execute it: a profile comes from an application, so the program that decodes it is treated as exposed
(`system/sepolicy/private/domain.te`). A second kind of file, `.bprof`, exists for the boot: `/system/etc/boot-image.bprof`
is a plain list of methods, in the order in which the JIT compiler of the zygote must compile them.

### From the store to the device: .dm and .sdm {#sec-dex-dm}

| File | Since | Content |
|---|---|---|
| `assets/art-profile/baseline.prof`, in the APK | see below | [baseline profile]{.idx key="baseline profile"} written by the developer |
| [.dm]{.idx key="dex metadata (.dm)"} | 9 | ZIP next to the APK, with the same name: `primary.prof`, and optionally a VDEX |
| [.sdm]{.idx key="secure dex metadata (.sdm)"} | 16 | *secure dex metadata*: a signed archive with the OAT and ART files themselves |

: Files that accompany an APK {#tbl-dex-delivery}

A `.dm` file contains no code to execute, only advice and a verification result that ART checks: a wrong one can make the application slow,
not dangerous. An `.sdm` contains machine code, so it must have a signature, by the same signer as the APK
(`ArtManagedInstallFileHelper.java`). At the installation `artd` writes a small text file `.sdc` next to it; without this companion, the
runtime ignores the `.sdm` (`runtime/oat/sdc_file.h`). An application bundle (AAB) is not a format of the device: the store makes APKs from it.

Our benchmark installs a package with its `.dm`, as a store does:

```{.sh include="21-java-bench/install-dm.sh" snippet="session"}
```

The state after this installation is `[status=speed-profile] [reason=install-dm]`, and `[status=verify] [reason=install]` for the same package without
the profile.

## The life of a class {#sec-dex-life}

![The life of a class. Blue: made on a computer; yellow: files on the device; green: memory of the process.](figures/ch21b-life.pdf){#fig-dex-life width=94%}

The memory map of `system_server` shows the last step for its own code. Every format has its place:

```console
# grep -E 'services.(jar|odex|vdex|art)' /proc/$(pidof system_server)/maps
4835f000-48593000 rw-p ... [anon:dalvik-/system/framework/oat/x86_64/services.art]
7bb665f49000-7bb666081000 r--p 00000000 ... /system/framework/oat/x86_64/services.odex
7bb666081000-7bb6663a8000 r-xp 00138000 ... /system/framework/oat/x86_64/services.odex
7bb6bba00000-7bb6bd34f000 r--p 00000000 ... /system/framework/services.jar
7bb9a9401000-7bb9a9460000 rw-p 00000000 ... /system/framework/oat/x86_64/services.vdex
```

The DEX is mapped from the JAR itself, read-only: 25 MB that every process could share and that the kernel can drop at any time. The
machine code is the only executable part. The app image has been copied into anonymous memory, because its objects are
modified like any others.

| Format | Magic | Written by | Read by | Where |
|---|---|---|---|---|
| `.class` | `cafebabe` | `javac`, `kotlinc` | D8, R8 | computer |
| `.dex` | `dex\n039` | D8, R8 | ART, `dex2oat` | APK, JAR |
| Dalvik `.odex` | `dey\n036` | `dexopt` | Dalvik | until 4.4 |
| compact DEX | `cdex001` | `dex2oat` | ART | in VDEX, 9 to 16 |
| `.vdex` | `vdex027` | `dex2oat` | ART, `dex2oat` | next to `.odex` |
| `.odex`, `.oat` | ELF, `oat\n281` | `dex2oat` | ART | `oat/ISA/`, `dalvik-cache` |
| `.art` | `art\n120` | `dex2oat` | ART | next to `.odex` |
| `.prof` | `pro\0015` | ART, `profman` | `profman`, `dex2oat` | `/data/misc/profiles` |
| `.bprof` | none | `profman` | JIT of the zygote | `/system/etc` |
| `.dm` | ZIP | store, `profman` | `artd` | next to the APK |
| `.sdm` | ZIP, signed | who signs the APK | ART | next to the APK |

: All the formats {#tbl-dex-all}

## Performance {#sec-dex-perf}

### Published figures {#sec-dex-published}

The figures below come from the announcements of each version. They were measured by their authors, on other devices and other programs: read
them as orders of magnitude, and do not multiply them.

| Release | Claim | Source |
|---|---|---|
| 2.2 | JIT: 2 to 5 times faster than 2.1 on code that uses the processor | [@intro-froyo] |
| 2.3 | garbage collector: pauses under 3 ms as a target | [@android-23-highlights] |
| 8.0 | heap 32% smaller, allocations 70% faster, pauses 85% shorter than 7.0 | [@art-improvements] |
| 9 | profiles from the cloud: cold start 15% faster on average | [@art-cloud-profiles] |
| any, since 9 | baseline profile: code about 30% faster from the first launch | [@android-baseline] |
| 13 | JNI calls up to 2.5 times faster | [@android-13-aosp] |
| 13, by update | new collector: compiled code up to about 10% smaller | [@android-13-aosp] |
| 2025 | compilation time of ART reduced by 18% | [@art-18-percent] |

: Figures published by the authors of Android {#tbl-dex-published}

### How we measured {#sec-dex-method}

The next figures are ours. They come from the virtual device of this book, Android 17 on x86-64 with four virtual processors, on a computer that
ran other virtual devices at the same time: the load of the host was between 9 and 15. So the absolute times are not those of a telephone, and the same measure can double from one
minute to the next. Four rules make a comparison possible anyway:

- The variants run in turn, A B C A B C, and never all of A and then all of B. A slow minute then touches all of them.
- We keep the median, and we look at the smallest and largest values. If the ranges of two variants cover each other, we do not conclude.
- When possible, a part of the program that must *not* change is measured too, as a control.
- We did not measure Dalvik: there is no device with it here. For the past, only the published figures above exist.

### One program, six ways to execute it {#sec-dex-bench}

`examples/21-java-bench` contains five small loops, in Java and in C++: arithmetic on integers, a sieve of prime numbers in an array, a product
of matrices, virtual calls with three possible targets, and 200 linked lists of 1,000 objects. Median of nine passes, in microseconds:

| Loop | C++ `-O2` | AOT and JIT | AOT | JIT | `nterp` | `-Xint` | JIT, first round |
|:--------|------:|------:|------:|------:|------:|------:|------:|
| arithmetic | 805 | 1463 | 1507 | 1544 | 12505 | 37586 | 3743 |
| sieve | 3326 | 2419 | 2216 | 2629 | 16205 | 52514 | 5202 |
| matrix | 390 | 514 | 493 | 534 | 15587 | 31976 | 4150 |
| calls | 1312 | 1365 | 1315 | 1160 | 17057 | 55464 | 6970 |
| objects | 11881 | 2122 | 1999 | 2915 | 8972 | 37640 | 6195 |

: The same loops in six modes, in microseconds {#tbl-dex-bench}

```{.plot caption="Time of each loop, in microseconds, logarithmic scale" x="0 6 1 Loop: 1 arithmetic, 2 sieve, 3 matrix, 4 calls, 5 objects" y="100 100000 10 microseconds" ylog="1" #fig-dex-bench}
bar C++: 0.7,805 1.7,3326 2.7,390 3.7,1312 4.7,11881
bar AOT: 0.9,1507 1.9,2216 2.9,493 3.9,1315 4.9,1999
bar nterp: 1.1,12505 2.1,16205 3.1,15587 4.1,17057 5.1,8972
bar -Xint: 1.3,37586 2.3,52514 3.3,31976 4.3,55464 5.3,37640
```

- **Compiled Java is close to C++** in the first four loops: 1.9 times slower in one, 1.5 times faster in another. The differences between AOT and JIT are smaller than the noise.
- **The interpreter `nterp` is 4 to 32 times slower** than compiled code. This is what an application pays for the code that is neither in a profile nor hot yet.
- `-Xint`, the old interpreter in C++, is again 2 to 4 times slower. A debugger that asks for it changes the behavior of a program.
- **Allocation is the surprise**: Java is almost six times *faster* than `new` and `delete`. ART only moves a pointer in a region that belongs to the thread, and most
  objects are never freed one by one. The C++ version calls Scudo ([chapter 22](#ch-bionic)) two times for each object, with its checks. A C++ programmer would use an array here, which is precisely the point.
- The first round with the JIT costs 2 to 8 times a normal one: the loop starts in the interpreter, and continues in compiled code when it is ready.

These loops are the best case for a compiler. A real application spends its time in the framework, which is already compiled, in the kernel, and in waiting.

### What each filter costs {#sec-dex-filters}

| | `verify` | `speed-profile` | `speed` |
|:-----------------------------|--------:|--------:|--------:|
| Dialer: `.odex` | 123 KB | 734 KB | 9.9 MB |
| Dialer: `.art` | none | 186 KB | none |
| Dialer: time of the processors | 0.24 s | 0.44 s | 4.2 s |
| Settings: `.odex` | 279 KB | not measured | 70.3 MB |
| Settings: time of the processors | 0.5 to 0.9 s | not measured | 16 to 31 s |

: Cost of the compiler filters for two applications {#tbl-dex-filters}

Settings was compiled three times on a second virtual device, with three processors. Its DEX file has 26 MB: with `speed`, the machine code is almost three times larger, on the storage and in the pages that must be read. The `.vdex`, 779 KB, is the same for
both filters. This is why the profile exists: for the Dialer, 13 times less code than with `speed`, for the methods that are really used at the start.

### Does an application start faster? {#sec-dex-start}

We first compared the filters on Settings, in blocks of six cold starts. The result was useless: the median with `verify` alone went from 0.8 to 1.9 seconds between the first and the
third block. And the filter `speed-profile` had silently become `verify`, because no profile existed: `pm art dump` said so, and the command had answered `Success`.

The second experiment follows the rules above: the Dialer, with a real profile, 8 rounds, the three filters in each round in a different order, two starts each.

| Filter | Median | Half of the starts | Processor time of the process |
|:----------------|--------:|----------------:|--------:|
| `verify` | 1107 ms | 843 to 1603 ms | 1.06 s |
| `speed-profile` | 953 ms | 808 to 1401 ms | 1.00 s |
| `speed` | 1007 ms | 882 to 1067 ms | 1.03 s |

: Cold start of the Dialer, 16 starts for each filter {#tbl-dex-start}

One could tell a good story with these medians, and **they prove nothing**: the ranges cover each other, and each compiled filter was faster than `verify` in only four rounds of eight.
Perhaps the start depends more on the framework and on the kernel than on the bytecode of the application; this measure cannot say it. To see a difference of 10 %, one needs a quiet device, a fixed frequency and tens of starts; the
library Macrobenchmark of Android automates the repetitions. If a colleague shows a gain with three starts before and three after, ask for the ranges.

### What a profile changes {#sec-dex-profile}

The effect is clear when one looks at a smaller object: the first execution of a method after the installation. We installed the benchmark without a profile, with the profile of the
example, which names the methods `arith()` and `calls()`, and with a profile that also names the three methods `area()` called by the loop of `calls()`. Six installations of each, in a balanced order,
first round of each loop, JIT enabled:

| Loop | No profile | Two methods | With the called methods |
|:--------------------------|----------------:|----------------:|----------------:|
| arithmetic | 4316 (2804-14920) | 1974 (1512-3341) | 1739 (1571-2013) |
| calls | 8534 (5613-15018) | 9676 (8001-21909) | 1805 (1571-2654) |
| sieve, not in a profile | 6045 (4565-9211) | 7671 (5320-9805) | 6489 (5547-8304) |
| matrix, not in a profile | 4936 (3486-8632) | 7079 (4223-16367) | 5656 (3666-12190) |
| objects, not in a profile | 9174 (4796-11075) | 10841 (4948-15056) | 6828 (4798-10730) |

: First round after the installation, in microseconds: median, smallest and largest {#tbl-dex-first}

In the last column, the two loops of the profile are at full speed from the first round, and their ranges do not touch those of the first column. The three last lines are the control: their ranges
cover each other. The line of `calls` teaches the most: with its caller alone in the profile, **nothing is gained**. The compiled loop calls 600,000 times a method that is still interpreted. A profile must contain the whole path, so do not
write it by hand as we did here: record it while a program executes the real scenario.

A [baseline profile]{.idx key="baseline profile"} [@android-baseline] is such a recording, made by the developer and shipped in the APK. The Play Store uses it during the
installation from Android 9; on Android 7 to 8.1, the library `androidx.profileinstaller` installs it at the first start. For an application of your image, the build system does the same with a file named in `dex_preopt: { profile: ... }`
([chapter 27](#ch-art)), and the code is compiled before the product leaves the factory.

::: exercises
1. Print the map of an application of the device with `dexread.py -l`. Which section is the largest, and what would R8 with
   and without `-g` change?
2. Change the text of `GREETING` in `Sample.java` so that it is the last string in the order of the table. Compare the outputs of `dexread.py -s` and
   explain why the indexes of other strings changed.
3. Take the `.odex` and the `.vdex` of an application of `/data/app` and read them with `artfile.py`. Find the CRC-32 in the APK. Then compile
   the application with `pm compile -m verify -f` and compare the sections.
4. Add to `artfile.py` and `artfile.sh` the list of the `boot*.art` files with their addresses. Do they follow each other in memory? Compare with `/proc/PID/maps`.
5. In `profile.txt`, replace `HSP` with `S` and install the package again. What does `profman --dump-only` print, and which methods does `oatdump` show as compiled?
6. Run the benchmark with `-Xjitthreshold:1000` in the mode `jit`. How does the first round change?
7. A colleague copies an `.odex` from one device to another of the same model with a newer build. Which fields make ART refuse it, and in which file are they?
:::
