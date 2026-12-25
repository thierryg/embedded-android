# Application Formats and Shareable Libraries {#ch-app-formats}

[Chapter 4](#ch-apps) treated an application as a package that one installs. This chapter opens it. We follow the files
from the sources to `/data/app`, read an APK byte by byte with a small tool, and see what each signature scheme protects. The second half
answers a question that every product team meets: we have one Java library and several applications, how do we share it? There are eight
answers, from a copy in each package to a service in another process; we build all of them from the same source and look at what happens when the library is
missing or updated. The code inside the DEX files is the subject of [chapter 28](#ch-dex).

## From the sources to the installed files {#sec-fmt-build}

Gradle and Soong hide the construction of an application behind one command, but both call the same programs, which exchange files.

![The construction of an application. Blue: sources; green: intermediate files; yellow and red: packages.](figures/ch04b-pipeline.pdf){#fig-fmt-pipeline width=84%}

The file `examples/app.mk` does the whole path without a build system, one command at a time:

| Step | Command | Result |
|:-----|:-------------------------------------------------------|:---------------------------------------|
| 1 | `aapt2 compile --dir res -o res.zip` | one `.flat` file per resource file |
| 2 | `aapt2 link -I android.jar --manifest M --java gen -o app.apk res.zip` | binary XML, `resources.arsc`, `R.java` |
| 3 | `aidl --lang=java -o gen I.aidl` | the stub and the proxy in Java |
| 4 | `kotlinc`, `javac -cp android.jar -d classes` | `.class` files |
| 5 | `d8 --min-api 35 --lib android.jar --output dex` | `classes.dex` ([chapter 28](#ch-dex)) |
| 6 | `clang -shared -Wl,-z,max-page-size=16384` | `lib/ABI/libNAME.so` |
| 7 | `zip`, with `-0` for the libraries | an archive without signature |
| 8 | `zipalign -P 16 -f 4 app.apk aligned.apk` | the data of stored entries moved to aligned offsets |
| 9 | `apksigner sign --ks KEY.p12 aligned.apk` | the final file |

: The commands behind a build {#tbl-fmt-build}

[`aapt2`]{.idx key="aapt2"} works in two stages so that a build system can compile again only the files that changed [@fmt-aapt2]. The *link* gives each resource its
number, checks the references, and writes the numbers into `R.java`. The file `android.jar` contains the public classes of
the platform without their code, and the resources of the framework: it is needed to compile and never goes into the package.

[`R8`]{.idx key="R8 (compiler)"} can replace `d8` in step 5. It removes the code that nobody calls, renames the rest, and writes [`mapping.txt`]{.idx key="mapping.txt (R8)"}, the only way to read
the stack trace of a crash later [@fmt-shrink]. Keep this file with every release that you publish. What reflection and the manifest use must be protected by
*keep rules*; `aapt2 link --proguard` writes those of the manifest and the layouts.

The order of the last two steps is fixed: `zipalign` moves bytes, so it would break the signature, whereas `apksigner` preserves the alignment.

On the device, the package manager copies the files into `/data/app/~~RANDOM/PACKAGE-RANDOM/`. It extracts the native libraries only if the manifest does not say
`extractNativeLibs="false"`, and asks `artd` to compile. Nothing else is unpacked: the DEX files, the
resources, and usually the libraries are mapped in memory directly from `base.apk`. This explains most rules of the next section.

## The archive, byte by byte {#sec-fmt-zip}

An [APK]{.idx key="APK!layout"} is a ZIP archive [@fmt-zip]. Each file is an *entry*, preceded by a local header. A
central directory at the end repeats all the names with the offsets of the headers, and a last record of 22 bytes, the *end of central directory*
(EOCD), says where the directory begins. A program opens the file by its end: it looks for the signature `PK\5\6`, jumps to the directory, then to an entry.
The example `04b-apk-inspect` prints this map:

```console
$ ./apkmap.py layout bin/sample.apk
    start  header     data  method    align  content
        0      49      575  deflate       1  AndroidManifest.xml
      624      49      367  deflate       1  res/layout/main.xml
     1040      52       31  stored        4  res/raw/note.txt
     1123      53     4376  stored        8  resources.arsc
     5552      41     1720  deflate       1  classes.dex
     7313    9071     3800  stored    16384  lib/x86_64/libsample.so
    20184      47       35  deflate       1  stamp-cert-sha256
    20266      44      501  deflate       2  META-INF/K0.SF
    20811      44      487  deflate       1  META-INF/K0.EC
    21342      50      418  deflate      16  META-INF/MANIFEST.MF
    21810       -     2766  -             -  (gap)
    24576       -     8192  -             -  APK signing block
    32768       -      627  -             -  central directory
    33395       -       22  -             -  end of central directory
```

A local header has 30 bytes, the name, then an *extra field* of any length. This field is the tool of the alignment: the header of `libsample.so`
has 9,071 bytes, almost all of them zeros, so that its data begins at 16,384. The *gap* before the signing block does the same for the block itself, which `apksigner` starts at a multiple of 4,096.

An entry is *stored* as it is, or compressed with *deflate*. The choice is not free:

| Entry | Method | Why |
|:-----------------------------|:-------------------|:-------------------------------------------------------------|
| `resources.arsc` | stored, aligned on 4 bytes | mapped in memory in every process that opens the package; obligatory for a target level of 30 or more [@fmt-changes11] |
| `lib/ABI/*.so` | stored, aligned on a page | obligatory if `extractNativeLibs="false"`: the linker maps it from the APK, and the installation fails with `INSTALL_FAILED_INVALID_APK` otherwise |
| `classes.dex` | either | stored: mapped directly, bigger download; compressed: extracted into a `.vdex` or in memory |
| `AndroidManifest.xml`, `res/*.xml` | deflate | read once, small |
| images, sound, `assets/` | stored if already compressed | `openFd()` on an asset only works for a stored entry |

: What is compressed in an APK {#tbl-fmt-stored}

Page alignment has a new value. The [16 KB pages]{.idx key="16 KB pages"} of recent devices ask for two things: the library must begin at a multiple of 16,384 in the
archive (`zipalign -P 16`), and the segments of the ELF file must be aligned on 16 KB too (`max-page-size=16384`). From February 1, 2027, Google Play will refuse updates that do not respect both, for
64-bit devices and target levels of 35 or more [@android-page-sizes]. The tool checks them separately, since each
can fail alone:

```{.python include="04b-apk-inspect/apkmap.py" snippet="align"}
```

The names of the entries are fixed by the platform: `classes.dex`, `classes2.dex` and so on without a gap in the numbers; `lib/` followed by the name of an ABI; `assets/` with free content;
`META-INF/` for the scheme v1. The names in `res/` are only a convention: the table of resources gives the path of each file, and optimizers rename them to `res/a.xml`.

## Binary XML and the table of resources {#sec-fmt-resources}

### Chunks {#sec-fmt-chunks}

The manifest, the layouts, and `resources.arsc` share one format, defined in one file, `frameworks/base/libs/androidfw/include/androidfw/ResourceTypes.h`. Everything is a
[chunk]{.idx key="resources!chunk"}: a type on 16 bits, the size of its header on 16 bits, its total size on 32 bits. A reader that does not know a type jumps over it, and so the
format could grow for eighteen years without a version number.

[Binary XML]{.idx key="binary XML"} is a sequence of chunks: a pool of all the strings, a *resource map*, then one chunk for each beginning or end of an element. This is the
layout of the sample:

```console
$ ./apkmap.py xml bin/sample.apk res/layout/main.xml
     0    700  XML, 700 bytes
     8    260  string pool, 13 strings, UTF-8, 0 styles
   268     44  resource map, 9 attributes
   312     24  start namespace android = http://schemas.android.com/apk/res/android
   336    136  line 3: <LinearLayout>
                orientation 0x010100c4 type 0x10 = 1
                background 0x010100d4 type 0x02 = ?0x01010031
                padding 0x010100d5 type 0x01 = @0x7f050000
...
   472    156  line 9: <TextView>
                textSize 0x01010095 type 0x05 = 14.5sp
...
```

Nothing is parsed at run time: `"vertical"` has become the integer 1, `@dimen/margin` a number, `14.5sp` a number of 32 bits. The framework identifies an attribute by the number that the resource map
associates with its name, never by the name. This has a practical effect: an attribute that your `aapt2` does not know is an error of the build, and one that the *device* does not know is ignored in silence. The line numbers stay, for the
messages of errors.

Each value is a [`Res_value`]{.idx key="Res\_value"}: a type of 8 bits and 32 bits of data.

```{.python include="04b-apk-inspect/apkmap.py" snippet="value"}
```

A dimension keeps its unit, and becomes pixels only when it is read, with the density of the screen. A color is `#aarrggbb`. A string is an index in the pool.

### The table {#sec-fmt-table}

[`resources.arsc`]{.idx key="resources.arsc"} answers one question: what is the value of `0x7f050000` for this [configuration]{.idx key="resources!configuration"}? The number reads
`0xPPTTEEEE`: the package `7f`, the type `05`, the entry `0000`.

![The search of a resource in the sample. Yellow: package; blue: chunks of a type; green: pools of strings; gray: entries.](figures/ch04b-table.pdf){#fig-fmt-table width=96%}

```console
$ ./apkmap.py values bin/sample.apk 0x7f050000
0x7f050000 dimen/margin
    1908 full    default: 16dp
0x7f050000 dimen/margin
    2052 full    sw600dp-land: 32dp
```

For each type there is a *specification*, with one word per entry that says on which qualifiers the value depends, then one *type* chunk for each configuration that defines at least one value. The
structure `ResTable_config` contains all the qualifiers: country and network codes, language, direction, sizes in dp, orientation, night mode, density, version of the SDK [@fmt-resources]. At run time, `AssetManager2` removes the configurations that contradict the
device, then keeps the best of the others, in the order of the precedence of the qualifiers. When the user turns the screen, the caches of the framework throw away only the values that *vary with* the orientation: that is the use
of the specification.

An entry has a name (an index in the pool of the names) and a value, or a *map*: a style, an array, plurals, the values allowed for an attribute are lists of pairs. Three encodings make the table smaller.

- **Offsets of 16 bits**, for a type chunk under 256 KB, and **compact entries**, 8 bytes in the place of 16 (`aapt2 --enable-compact-entries`).
- **[Sparse]{.idx key="resources!sparse encoding"} type chunks**, sorted pairs of index and offset, for a configuration that defines few of the entries: under 60%, in `aapt2`. A `dimen` in `values-sw600dp-land` no longer costs one empty offset for each other
  dimension of the application. Readers have bugs before Android 12L, so `aapt2` obeys `--enable-sparse-encoding` only for a minimum level of 32 or more (`TableFlattener.cpp`).

```{.python include="04b-apk-inspect/apkmap.py" snippet="entries"}
```

It matters for large tables. In `framework-res.apk` of our device, whose table has 21 MB and 270,915 values in about eighty languages, 4,143 type chunks are sparse and 243 use offsets of 16 bits.

### The numbers of the packages {#sec-fmt-packages}

The first byte of an identifier tells who owns the resource.

| Package | Owner |
|:-------------------|:---------------------------------------------------------------------------|
| `0x01` | the framework, `framework-res.apk`; the public numbers never change |
| `0x02` to `0x7e` | libraries of resources and feature modules, given at link time or at loading |
| `0x7f` | the application |
| `0x80` and more | feature modules, with `--allow-reserved-package-id` |
| `0x00` | a library linked with `--shared-lib`: the final number is chosen by the process |

: The first byte of a resource identifier {#tbl-fmt-packages}

A shared library of resources is linked as the package 0, and `AssetManager2` gives it a free number in each process; its class `R` has fields that are not constants, and a method that corrects them.
We will see one with the number 2 in [the section on shared packages](#sec-fmt-static).

A [runtime resource overlay]{.idx key="runtime resource overlay!format"} is a package without code whose table has the same names as its target [@aosp-rro]. The device compares both once and writes an *idmap* file into `/data/resource-cache`: a
table from the numbers of the target to those of the overlay. The target decides what may be replaced with `<overlayable>`, which becomes a chunk of its own, with a policy (`product`, `signature`, `actor`...). [Chapter 12](#ch-products) shows how a product uses them.

::: tip
To see what a build really contains, use the tools of the SDK on the final file: `aapt2 dump resources app.apk`, `aapt2 dump xmltree --file AndroidManifest.xml app.apk`, `aapt2 dump badging app.apk`. The *merged*
manifest often has permissions, providers, and services that no source file of the application mentions: they come from its libraries.
:::

## Signatures {#sec-fmt-signatures}

A certificate is the identity of the author of a package. It says nothing about who this author is: the certificate is self-signed, and Android only compares it: with that of the installed version for an update, with that of another package for a permission of the level `signature`. The *schemes* have changed what the signature covers.

| Scheme | Since | Place | Adds |
|:---------|:-----------|:---------------------------------|:-----------------------------------------------|
| [v1]{.idx key="signature scheme!v1 (JAR)"} | 1.0 | `META-INF/`: `MANIFEST.MF`, `*.SF`, `*.RSA` or `*.EC` | a digest for the content of each entry |
| [v2]{.idx key="signature scheme!v2"} | 7.0 (24) | block, pair `0x7109871a` | one digest for the whole file |
| [v3]{.idx key="signature scheme!v3"} | 9 (28) | block, pair `0xf05368c0` | rotation of keys, range of SDK versions |
| [v3.1]{.idx key="signature scheme!v3.1"} | 13 (33) | block, pair `0x1b93ad61` | a signer that only versions 33 and later see |
| [v3.2]{.idx key="signature scheme!v3.2 (hybrid)"} | 17 (37) | block, pair `0x70e1c89f` | two signers: classical and post-quantum |
| [v4]{.idx key="signature scheme!v4"} | 11 (30) | separate file, `.idsig` | a hash tree: verified at each read |

: The signature schemes [@fmt-sign; @fmt-v2; @fmt-v3; @fmt-v31; @fmt-v32; @fmt-v4] {#tbl-fmt-schemes}

### v1 and its limits {#sec-fmt-v1}

The scheme v1 is that of signed JAR files. It protects the *uncompressed content* of each entry, and nothing of the archive: not the order, the extra fields, nor the bytes between the entries. In
2017 the vulnerability Janus (CVE-2017-13156) used this freedom: a DEX file placed before the first entry of a correctly signed APK, that the runtime executed since it recognized the
format by its first bytes [@fmt-janus]. The scheme is also slow, since everything must be decompressed. A package with a target level of 30 or more needs at least v2, and v1 is only useful for a minimum level under 24
(`ApkSignatureVerifier.java`).

### The signing block, v2, and v3 {#sec-fmt-block}

Since v2, the signature is in the [APK signing block]{.idx key="APK signing block"}, inserted between the last entry and the central directory. An old version of Android goes from the end record to the directory and never sees it.

```{.stack caption="The APK signing block of the sample. The digests cover the blue and green parts, and the end record as if the block did not exist." #fig-fmt-block}
Entries [blue]: `AndroidManifest.xml`, `resources.arsc`, `classes.dex`, `lib/`...
Block [orange]: size | v2: 676 bytes | v3.1: 1,624 | v3: 688 | source stamp: 1,955 | padding: 3,157 | size | magic *1
Central directory [green]: names, sizes, offsets of the entries
End record [gray]: offset of the central directory
```

The block is a list of pairs (length on 64 bits, identifier on 32 bits, value) between two copies of its size, and ends with the 16 characters `APK Sig Block 42`. To calculate the digest, the three other parts are cut into pieces of 1 MB, each piece is hashed, then the
list of the digests is hashed. Several processors work at once, and nothing needs decompression: verification takes the time of one read of the file.

The signature does not cover the block itself, with two consequences. First, a pair can be added or removed without the private key. The rest must therefore reveal a scheme that has disappeared: each signature contains, in its signed part, an attribute that announces the
newer ones ([stripping protection]{.idx key="stripping protection (signatures)"}). Second, the padding is a place where anybody may write. Our test does the three experiments:

```{.sh include="04b-apk-inspect/test.sh" snippet="tamper"}
```

Without its pair v3.1 or v3.2 the package is refused, with `INSTALL_PARSE_FAILED_NO_CERTIFICATES`. With a note in the padding, it is accepted. Stores add pairs of their own to the block, so two files with the same
signature are not always the same file: compare the digest of the *content*, or the certificate, not the SHA-256 of the file.

### Changing the key {#sec-fmt-rotation}

An application lives longer than its key: a key may leak, or belong to a company that was sold. v3 introduced the [lineage]{.idx key="lineage (key rotation)"}: a list in which each certificate is signed by the previous key.

```{.sh include="04b-apk-inspect/make-samples.sh" snippet="rotate"}
```

```console
$ ./apkmap.py block bin/sample.apk
...
pair 0x1b93ad61   1624 bytes  scheme v3.1
  signer 1
    digest       0x0201 ECDSA SHA-256: 8c57087953679c900b3374a46f537234...
    certificate  404 bytes, SHA-256 6f140834354ca5bf769ef13b21119bdfaea02745b1f1...
    versions     SDK 33 to 2147483647
    attribute    0x3ba06f8c proof of rotation
      level 1    SHA-256 e2526e729b5357b84ed619d0a5e54259a1d6038d81970e3167067fe...
                 0x17: installed data, shared UID, permission, auth
      level 2    SHA-256 6f140834354ca5bf769ef13b21119bdfaea02745b1f1dcd9540b405...
...
```

Two signers are in the same file. Versions 24 to 32 see the old key in v2 and v3; versions 33 and later see the new key in v3.1. The reason is practical: rotation had known defects before Android 13, so `apksigner` presents it only to the versions that can use it, unless `--rotation-min-sdk-version`
says otherwise [@fmt-v31].

Each old key keeps *capabilities*: whether the data that it installed passes to the new one, whether its shared user ID and its signature permissions remain valid. The `rollback` capability allows an update signed by
the old key to come back. It is off by default, since a stolen key would otherwise stay good. On our device, installing the package signed only with the old key above the new one gives `INSTALL_FAILED_UPDATE_INCOMPATIBLE`; with the capability, it is a success.

### Hybrid signatures {#sec-fmt-hybrid}

A signature that can be forged in 2040 with a quantum computer would permit false updates of an application installed today. Android 17 accepts a package with *two* signers at once, one classical key (EC or RSA) and one
[ML-DSA]{.idx key="ML-DSA (signature)"} key: an attacker needs both [@fmt-v32]. Both keys are new, and both certified by the old one. The block grows: in `hybrid.apk` the pair v3.2 has 18,654 bytes, because an ML-DSA-65 signature has 3,309 bytes instead of 71 and its certificate 5,532
instead of 405. The platform reports the post-quantum certificate as the current signer. The keys of the system image itself are in [chapter 51](#ch-keys).

### v4 and incremental installation {#sec-fmt-v4}

v2 and v3 say yes or no to a complete file. The scheme v4 lets Android start an application of 2 GB while most of it is still in the network. The file [`.idsig`]{.idx key="idsig file"} contains a tree: the SHA-256 of each page of 4 KB, the digests of these digests, up to one *root* of 32 bytes, which is signed.
It is the tree of [fs-verity]{.idx}; the kernel checks each page when it reads it, against the root (file system `incfs`, `adb install --incremental`).

```{.python include="04b-apk-inspect/apkmap.py" snippet="merkle"}
```

```console
$ ./apkmap.py idsig bin/sample.apk
version 2, hash algorithm 1, blocks of 4096 bytes, salt of 0 bytes
root hash    e0be4d6f615825c0e2adc3a31296e8e32cd1f2d1857b8af1..., matches the file
  digest of the package  8c57087953679c900b3374a46f537234...
...
```

v4 never comes alone: it also signs the digest of v2 or v3, and Android refuses it if the package has neither.

### What a signature does not say {#sec-fmt-stamp}

The scheme says that the owner of a key has signed these bytes. It does not say that the code is honest, nor who built the package when a store holds the key. For the second question there is the
[source stamp]{.idx key="source stamp"}: another key signs the digests of the other schemes, and the archive contains the digest of its certificate, `stamp-cert-sha256`. It does not decide on the installation; `apksigner verify` checks it. A
stronger answer is a build that others can reproduce ([chapter 66](#ch-roms)).

## The other formats {#sec-fmt-others}

### App Bundles and split APKs {#sec-fmt-bundle}

Since Android 5.0, one application can be installed as several files: a base and [split APKs]{.idx key="split APK"} with the same package name, version, and signature. The
[Android App Bundle]{.idx key="App Bundle (.aab)"} (`.aab`) is the source from which a store makes them [@fmt-aab]. It is a ZIP archive too, with one directory per *module*, but no device can read it: the manifest and the table of resources are in
protocol buffers (`manifest/AndroidManifest.xml`, `resources.pb`), a form that `aapt2` can still cut in pieces. The script `bundle.sh` makes one by hand:

```{.sh include="04b-apk-inspect/bundle.sh" snippet="bundle"}
```

![From the bundle to one device. Green: the four splits that a device with Android 17, x86_64 and in French receives.](figures/ch04b-bundle.pdf){#fig-fmt-bundle width=100%}

[`bundletool`]{.idx key="bundletool"} made twelve packages from this small bundle [@fmt-bundletool]. They show how the format of an APK has changed: compressed DEX files for the levels 26 to 28, stored ones from 29, sparse tables from 32. The split `config.fr` contains nothing but a
manifest and a table with the French strings; `config.x86_64` contains one library. The base says in `requiredSplitTypes` that it cannot work without an ABI:

```console
$ adb install base-master_3.apk
... Failure [INSTALL_FAILED_MISSING_SPLIT: Missing split for org.example.sample]
$ adb install-multiple base-master_3.apk base-x86_64_3.apk base-fr_3.apk
Success
```

A split can also be added to an installed application. `extra` is a [feature module]{.idx key="feature module"}, with its own code and an activity [@fmt-feature]. Before its installation, its activity does not exist. After it, `split_extra.apk` is on the
class path of the application, next to `base.apk`:

```{.sh include="04b-apk-inspect/test-bundle.sh" snippet="session"}
```

For a product, two consequences. An application taken from a phone with `adb pull` is often only one of its splits, and does not install elsewhere: take all the paths given by `pm path`. And with a bundle, the *store* signs the APKs, hence holds the key of the application.

::: {.history title="From the 2014 course"}
In 2014 a package was made by `apkbuilder` and `dx`, and its code compared to JAR files. An APK above the limit of the store carried expansion files (`main.VERSION.PACKAGE.obb`), up to two files downloaded into the shared storage without any
control of their content by Android. Asset packs in App Bundles have replaced them, and since August 2021 new applications on Google Play must be bundles [@fmt-obb].
:::

### All the formats {#sec-fmt-all}

| File | Container | Content | Made by | Read by |
|:-------------|:-----------|:----------------------------------|:----------------|:------------------|
| `.jar` | ZIP | `.class` files, or `classes.dex` for a device | `jar`, D8 | compilers, ART |
| [`.aar`]{.idx key="AAR (.aar)"} | ZIP | `classes.jar`, resources, manifest, `.so`, rules | Gradle, `zip` | build systems |
| `.apk` | ZIP + block | an application, a split, an overlay, a library | `aapt2`, `apksigner` | package manager |
| `.aab` | ZIP | modules, with resources in protocol buffers | `bundletool` | stores |
| `.apks` | ZIP | the splits and an index, `toc.pb` | `bundletool` | `bundletool`, stores |
| `.xapk`, `.apkm` | ZIP | splits and a private description; no standard | download sites | their own installers |
| `.apex` | ZIP + block | a file system image, its key, a manifest | `apexer` | `apexd`, at boot |
| `.idsig` | binary | signature v4 and hash tree | `apksigner` | `incfs` |
| `.dm`, `.sdm` | ZIP | profile, verification, machine code | stores | `artd` ([chapter 28](#ch-dex)) |
| `.srcjar` | ZIP | generated Java sources | Soong | Soong |
| `mapping.txt` | text | old and new names | R8 | `retrace` |
| `.pom`, `.module` | XML, JSON | name, version, dependencies | Gradle | build systems |
| `.p12`, `.jks` | key store | private keys and certificates | `keytool` | `apksigner`, Gradle |
| `.pk8`, `.x509.pem` | DER, PEM | one private key; its certificate | `openssl` | `apksigner`, Soong |

: The files of an application project {#tbl-fmt-all}

An APEX looks like an APK, with the same archive, the same signing block, even an `AndroidManifest.xml`. The difference is the consumer. `apexd` mounts `apex_payload.img`, protected by dm-verity with a second key, before the first zygote starts, to update parts of the platform itself: native
libraries, daemons, boot classes. An APK is for the package manager and begins to exist much later ([chapter 55](#ch-apex)).

The key formats contain the same thing in two dialects: `openssl pkcs12 -export` converts `.pk8` and `.x509.pem` into a `.p12` file, which this book uses for its applications signed with the platform key.

## Writing a library for others {#sec-fmt-library}

### JAR or AAR {#sec-fmt-jar}

A library in pure Java or Kotlin is a JAR: `.class` files in a ZIP archive.

```{.sh include="04b-shared-library/build.sh" snippet="jar"}
```

The second form, with `classes.dex` inside, is what a *device* can load. A build system wants the first one: it compiles the DEX of the whole application at once.

A JAR cannot contain resources of Android, a manifest, nor native code. The AAR is the archive that can [@fmt-aar]. Only the manifest is obligatory; the rest is optional: `classes.jar`, `res/`, `R.txt` (the list of the resources), `public.txt` (those that users may see), `assets/`, `jni/ABI/*.so`,
`proguard.txt` (keep rules for the users of the library), `lint.jar` (checks for the code of the users), `prefab/` (native libraries with their headers, that CMake can use [@fmt-prefab]).

```{.sh include="04b-shared-library/build.sh" snippet="aar"}
```

An AAR is a set of *ingredients*: its resources are not linked and its manifest is not binary, because the numbers and the final manifest depend on the application. This is what Gradle does with it, in five commands:

```{.sh include="04b-shared-library/build.sh" snippet="use-aar"}
```

The resource of the library becomes `0x7f010000`, a resource of the application like the others. Two libraries with a resource of the same name therefore collide: choose a prefix. On the other hand, the manifest of the library is merged: a permission that it declares becomes a permission of
all its users.

### Publishing {#sec-fmt-maven}

A [Maven repository]{.idx key="Maven repository"} is a tree of files with fixed names, on a disk or behind a web server: `GROUP/NAME/VERSION/NAME-VERSION.EXTENSION`. The three coordinates identify a file forever. The Gradle plugin `maven-publish` writes it [@fmt-publish]; the script
`publish.sh` writes the same tree without Gradle, to show that there is nothing else in it:

```console
$ ./publish.sh
   1270 bin/repository/org/example/greeting/greeting/1.0.0/greeting-1.0.0.jar
    929 bin/repository/org/example/greeting/greeting/1.0.0/greeting-1.0.0.module
    396 bin/repository/org/example/greeting/greeting/1.0.0/greeting-1.0.0.pom
...
   4606 bin/repository/org/example/greeting/greeting-ui/1.0.0/greeting-ui-1.0.0.aar
...
    265 bin/repository/org/example/greeting/greeting-ui/maven-metadata.xml
```

Each file has a companion with its checksum. The [POM]{.idx key="POM (Maven)"} describes the library and its dependencies [@fmt-pom]:

```{.sh include="04b-shared-library/publish.sh" snippet="pom"}
```

The `.module` file is the more precise description of Gradle, in JSON [@fmt-module]. It lists *variants* (debug or release, compilation or execution, sources) with attributes, and Gradle takes the one that corresponds to the request. The comment in the POM tells Gradle that it exists.

Dependencies are transitive. In a build file, `implementation` is a private dependency of the library: its users receive the code, but do not see the classes when they compile. `api` makes it visible, for the types that appear in the
public methods. When two branches ask for different versions, Gradle keeps the *highest*. This is the answer of the real Gradle to our repository, for an application that asks for `greeting-ui` and for `greeting:1.1.0`:

```console
$ ./check-gradle.sh
+--- org.example.greeting:greeting-ui:1.0.0
|    \--- org.example.greeting:greeting:1.0.0 -> 1.1.0
\--- org.example.greeting:greeting:1.1.0
...
file greeting-ui-1.0.0.aar
file greeting-1.1.0.jar
```

So `greeting-ui`, compiled against 1.0.0, runs with 1.1.0. If 1.1.0 has removed a method that it calls, nothing says so before the application fails at run time.

### Staying compatible {#sec-fmt-compat}

There is only one copy of each class in a process, so the author of a library must think of programs that were compiled *earlier*. [Binary compatibility]{.idx key="binary compatibility!Java"} is not source compatibility:

| Change | Program compiled again | Program not compiled again |
|:-------------------------------------|:-----------------------------|:---------------------------------------|
| new method in a class | works | works |
| new method in an interface, without `default` | the implementations no longer compile | `AbstractMethodError` when it is called |
| other type of parameter or of result | works, if the conversion is implicit | `NoSuchMethodError` |
| other value of a `static final` constant | new value | *old* value: the compiler copied it |
| class or method removed | does not compile | `NoClassDefFoundError`, `NoSuchMethodError` |
| higher `minSdkVersion` | the manifests do not merge | - |

: Changes of a library and their effect {#tbl-fmt-compat}

Our library shows the fourth line: an application compiled against version 1 prints `compiled against version 1, runs version 2`. Semantic versioning gives a meaning to the numbers: fix, compatible addition, rupture [@fmt-semver]. A promise needs a test: record the
public API in a text file and compare it at each build. AOSP does it with Metalava (`m checkapi`, the files `current.txt`; [chapter 16](#ch-sdk)).

Three more habits of good libraries:

- **Say what the user needs.** The AAR contains `META-INF/com/android/build/gradle/aar-metadata.properties`, with the lowest `compileSdk` accepted and whether the library uses core library desugaring. The language features of Java are translated by the D8 of the *application*, so a library may
  contain recent bytecode; but classes such as `java.time` on a device before Android 8.0 come from `desugar_jdk_libs`, which only the application can add [@android-java8].
- **Bring the keep rules.** If the library uses reflection or JNI, its `proguard.txt` must say so. Global options, such as `-dontobfuscate`, are now ignored in a library [@fmt-shrink].
- **Never put a copy of another library inside.** Two copies of the same class stop the build of the user: D8 answers that the type is *defined multiple times*.

## One copy on the device {#sec-fmt-shared}

Everything above ends with a copy in each application. It is the right default: each application is tested with its own version. But a product with ten applications then carries ten copies, and a correction needs ten updates. Android has three
mechanisms for one copy shared at run time.

### `<uses-library>` {#sec-fmt-uses}

The library is a JAR with DEX inside, in a partition of the system. A file in `etc/permissions` of the same partition gives it a name:

```{.xml include="04b-shared-library/system/org.example.greeting.xml"}
```

The application compiles against the stubs, does *not* put the classes in its package, and names the library in its manifest [@fmt-uses]:

```xml
<uses-library android:name="org.example.greeting" android:required="true" />
```

```{.seq caption="A shared library, at the installation and at the start of the application" #fig-fmt-uses}
participants: Installer, PackageManager, artd, Application
Installer -> PackageManager: commit the session
PackageManager: reads uses-library in the manifest
PackageManager: SharedLibrariesImpl looks for each name
PackageManager --> Installer: MISSING_SHARED_LIBRARY, if one is required
PackageManager -> artd: compile base.apk, context PCL[]{PCL[library]}
artd: base.odex contains the context
== later: start ==
PackageManager -> Application: ApplicationInfo, with the libraries
Application: LoadedApk creates one loader per library
Application: PathClassLoader(base.apk, library loaders)
Application: ART compares the context of base.odex
```

With `required="true"`, the default, an application is refused on a device that does not have the library. With `false`, the installation succeeds and the code must test before the first use. Our example shows both answers:

```console
$ adb install app-uses.apk
Failure [INSTALL_FAILED_MISSING_SHARED_LIBRARY: ... requires unavailable shared library
org.example.greeting; failing!]
$ adb install app-optional.apk
Success
$ adb shell content call --uri content://org.example.greeting.app.optional --method direct
failure java.lang.NoClassDefFoundError: Failed resolution of: Lorg/example/greeting/Greeting;
```

The class loaders of the process form this graph:

![The objects that find a class. The order of the search is written in the loader of the application.](figures/ch04b-loaders.pdf){#fig-fmt-loaders width=88%}

A [class loader]{.idx key="class loader!of a shared library"} asks its parent, then its libraries, and only then its own files (`BaseDexClassLoader.java`). The library of the system therefore *hides* a copy that the application would contain. This permits a fallback, a copy used only by the devices without the library, but forbids to
impose your own version.

The compiled code of the application may contain pieces of the library, because `dex2oat` copies short methods into their callers. The `.odex` file thus records the [class loader context]{.idx key="class loader context"}, a string with the path and the checksum of each library: `PCL[]{PCL[/data/app/.../base.apk*608901852]}`, where PCL is a `PathClassLoader`. When
the context is another one at the start, for example after an update of the library, ART ignores this file (`ClassLoaderContextIsOkay()` in `oat_file_assistant.cc`) and the application runs more slowly until the next compilation.

`pm list libraries -v` lists what a device offers. Among the twenty libraries of ours: `org.apache.http.legacy` (removed from the boot class path, and added automatically to applications with a target level under 28), `android.test.base`,
`androidx.window.extensions`, `javax.obex`.

The script `test-system.sh` puts the library in `/system` on a virtual device, then replaces the JAR with that of version 2, without
touching the application:

```console
$ adb shell dumpsys package libraries | grep greeting
  libgreeting.example.so ->  (so) libgreeting.example.so
  org.example.greeting ->  (jar) /system/framework/org.example.greeting.jar
$ adb shell content call --uri content://org.example.greeting.app.uses --method direct
Hello client, from version 2
compiled against version 1, runs version 2
loaded PathClassLoader@3961d01 /system/framework/org.example.greeting.jar
        NOT the loader of the application
```

An application installed with its own copy of version 1 gives the same answer: the copy is hidden. Then the test removes the library and starts the framework again.

::: warning
The application that required the library is no longer installed. When the package manager starts, it *deletes*, with its data, each application of
the user that misses a required library (`updateAllSharedLibrariesLPw()` in `SharedLibrariesImpl.java`). Only applications of the system
image stay. An update of the system must therefore never remove or rename a library that applications of the store may use. The application with a copy has survived, and now runs it.
:::

### In the tree of Android {#sec-fmt-soong}

Soong has one type of module for each case.

| Module | Result | Used with |
|:--------------------------|:-----------------------------------------------|:----------------------------|
| `java_library` | JAR of classes; with `installable: true`, JAR of DEX on the device | `static_libs`, `libs` |
| `java_library_static` | the same, obsolete name | `static_libs` |
| `android_library` | classes, resources, manifest | `static_libs` |
| `java_import`, `android_library_import` | a `.jar`, an `.aar` compiled elsewhere | `static_libs`, `libs` |
| [`java_sdk_library`]{.idx key="java\_sdk\_library"} | JAR, XML, stubs, text files of the API | `libs` |
| `android_app_import` | an APK compiled elsewhere | `PRODUCT_PACKAGES` |

: Libraries in `Android.bp` {#tbl-fmt-soong}

`static_libs` copies into the user, `libs` only compiles against. For one shared copy, `java_sdk_library` does all the work of the previous section:

```{.txt include="04b-shared-library/aosp/Android.bp" snippet="sdk"}
```

We have analyzed this file with the real Soong. The one declaration creates the implementation `org.example.greeting.impl`, which installs `/product/framework/org.example.greeting.jar`; `org.example.greeting.xml`, with the declaration that we wrote by hand; `org.example.greeting.stubs` for the users; and the modules of the API. For
the application, it computed the context:

```console
$ ./check-aosp.sh
GreetingClient, SDK 10000    org.example.greeting        optional=false /product/framework/org...
GreetingClient, SDK 10000    androidx.window.extensions  optional=true  /system/framework/andr...
GreetingClient, SDK 28       org.apache.http.legacy      optional=true  /system/framework/org....
...
```

Soong needs the names of the libraries, in `uses_libs` and `optional_uses_libs`, to compile the application in advance with the right context. It compares them with the manifest, and a difference stops the build (`build/soong/scripts/manifest_check.py`). An error here would give an application that is compiled in vain, and
slow for no visible reason.

### A library in a package of its own {#sec-fmt-static}

A partition of the system changes only with an update of the system. A [static shared library]{.idx key="static shared library"} is an APK like another, that any application may provide, since Android 8.0. Its manifest declares a name and a version, and it may have resources and native code, but no component and no permission:

```xml
<static-library android:name="org.example.greeting" android:version="1" />
```

"Static" means that the user names one exact version and the digest of the certificate:

```xml
<uses-static-library android:name="org.example.greeting" android:version="1"
    android:certDigest="69fb4ccc670d16ea08ea44ef08d919cf60823a2b51a9e26ce6c2..." />
```

The package manager adds the version to the name of the package, so that several versions live together:

```console
$ adb shell dumpsys package libraries | grep greeting
  org.example.greeting version=1 ->  (apk) org.example.greeting.ui_1
  org.example.greeting version=2 ->  (apk) org.example.greeting.ui_2
$ adb shell content call --uri content://org.example.greeting.app.static --method ui
    Greeting library, version 1
    resource 0x02010000
    native code: pages of 4096 bytes
    loaded PathClassLoader@e79ce20 /data/app/~~.../org.example.greeting.ui_1-.../base.apk
            NOT the loader of the application
```

The class comes from another package, in a loader of its own, and the resource has the package number 2, chosen in this process. A version in use cannot be removed (`DELETE_FAILED_USED_SHARED_LIBRARY`); when nobody uses it, the system removes it later. There is no silent update: to move to version 2, the application must change its
manifest. It is a way to save space, not to distribute corrections. From Android 10, Chrome and WebView shared their code
this way, in `TrichromeLibrary.apk`; Chromium has since removed it and builds two independent packages [@fmt-chromium].

Two traps cost us time. A library APK with native code must say `android:multiArch="true"`, or the installation is refused. And the application must contain at least one native library of its own: without it, it has no ABI, and the native directory of the library is not added to its path (`LoadedApk.java`).

An `<sdk-library>` (Android 13) resembles it, with a major version. It was made for the [SDK Runtime]{.idx key="SDK Runtime"}, which ran advertising code in a separate process. We installed one: it is required at installation, protected against removal, and *not loaded* into the application, whose loader does not know it. Google stopped the
program in October 2025; the documentation announces its removal [@fmt-sdkruntime]. Do not build on it.

### Native libraries {#sec-fmt-native}

The linker gives each application a [namespace](#ch-bionic): it may open its own libraries and those of the public list, `/system/etc/public.libraries.txt`. A product adds its own list, `/system/etc/public.libraries-COMPANY.txt`, whose libraries must have names that end with `.COMPANY.so` [@fmt-nativens]. Since the target level 31 the
application must name them in `<uses-native-library>` [@fmt-usesnative]. In our test, the application that forgot it received
`library ... is not accessible for the namespace "clns-9"`. The public list is a promise like a Java API, but without class loader and without check of versions: prefer to expose Java, or a service.

## Sharing without sharing classes {#sec-fmt-remote}

### A service {#sec-fmt-service}

The other way to have one copy is one *process*. The library runs in its own application, and the clients have only the AIDL interface:

```{.java include="04b-shared-library/app/Remote.java" snippet="remote"}
```

```console
    Hello client, from version 2
    runs version 2
    client in process 23269, code in process 23522 of org.example.greeting.service
    events connected disconnected died connected
```

Between the first call and this one, we updated the service: all the clients use the new version at once, without an installation. The price is in the last line. The process of the service was killed by the update; the connection *died* and the client had to bind again. A service can disappear at any time, each call may throw `RemoteException`, costs some tens of
microseconds instead of nanoseconds, and the interface must stay compatible with old clients ([chapter 25](#ch-aidl)). In exchange, the service can hold a permission, a device file, or a secret that the clients do not have. A class in a shared library cannot: it runs with the rights of the application that loads it.

For data rather than calls, a content provider does the same with less code.

### Loading a file {#sec-fmt-dynamic}

An application may create a [`DexClassLoader`]{.idx key="DexClassLoader"} for any file that it can read:

```{.java include="04b-shared-library/app/Dynamic.java" snippet="dynamic"}
```

A file that somebody else can replace becomes code with all the rights of the application, so the platform closes this door step by step [@fmt-dcl; @fmt-changes17]:

| Target level | Refused | Message on our device |
|:-------------|:------------------------------|:-----------------------------------------------------------|
| 34 (Android 14) | a DEX file that is still writable | `SecurityException: Writable dex file '...' is not allowed.` |
| 37 (Android 17) | a writable library given to `System.load()` | `UnsatisfiedLinkError: Attempt to load writable file: ...` |

: Restrictions of dynamic loading {#tbl-fmt-dynamic}

Call `setReadOnly()` *before* writing the content, and check a signature. Google Play forbids code that does not come from the store. On your own product, a feature module or a package update gives the same service, with the verification included.

## Which kind of sharing for which need {#sec-fmt-choice}

| Need | Solution | Copies | Who updates it | If it is absent |
|:-----------------------------------|:----------------------|:-----------|:--------------------|:--------------------------|
| one or two applications, one team | JAR or AAR, `static_libs` | one per application | each application | impossible |
| other companies build with it | AAR in a Maven repository | one per application | each application, when it wants | impossible |
| applications of the product, same release as the system | `java_sdk_library`, `<uses-library>` | one | the system update | refused, or `required="false"` |
| large library, exact version, outside of the system | `<static-library>` | one per version | nobody: new version, new manifest | refused |
| access to hardware, data, or a permission; correction for all at once | service, AIDL | one process | the update of its package | `bindService()` returns false |
| shared data | content provider | one process | the update of its package | a null cursor |
| existing C library, for native code | `public.libraries-COMPANY.txt` | one | the system update | refused, or `required="false"` |
| rare function of one application | feature module | one | the store | the code must ask for it |

: Choosing a way to share a library {#tbl-fmt-choice}

For a product, the usual answer is a combination, that of the framework itself: a small Java library, declared with `java_sdk_library`, contains a *manager* class without secrets; the work is in a service behind it. The clients see a stable Java API, the permissions are checked in one place, and the AIDL interface remains an internal detail that can change
with the system. [Chapter 37](#ch-new-service) builds exactly this.

::: {.history title="From the 2014 course"}
The slides on libraries showed `BUILD_JAVA_LIBRARY` in `Android.mk`, a JAR exported from Eclipse, and SDK add-ons, which gave the developers a ZIP file with the additional classes of a device. Their replacements are `java_library`, Gradle with a Maven repository, and
`java_sdk_library`, whose stubs one publishes like any other library. The element `<uses-library>` has not changed. The slide on JNI said that the package manager unpacks each `.so` file into the directory of the application: today it stays in the APK.
:::

::: exercises
1. Take the largest application of your device (`adb shell pm path`, `adb pull`) and run `apkmap.py layout` on it. How many bytes are lost in alignment? Are the DEX files stored? Which of its libraries are not ready for pages of 16 KB?
2. In `make-samples.sh`, remove `-P 16`, then `-0` for the library, one at a time. Does the installation succeed? And without `extractNativeLibs="false"` in the manifest?
3. Add a string in Breton to `sample/`. How many bytes does the table gain? Then add `--enable-sparse-encoding`: which conditions must be true for the encoding to change?
4. Write a third version of `library/Greeting.java` in which `hello()` takes a `CharSequence`. Which of the eight applications of the example still work without being compiled again? Verify.
5. Give `app-fallback` a class `Greeting` that differs from that of the system. Prove with `Loaders.java` which one runs. Can the application choose the other one?
6. A colleague proposes to copy `greeting.jar` from an HTTPS server into the files of the application and to load it with `DexClassLoader`. List what must be true for this to be as safe as an update of the package.
7. Your company has lost the key that signed an application installed on 10,000 devices of a customer. The platform key is still available. What can you do? What would the lineage have changed?
8. The signature v2 covers the whole file except the signing block, and yet the central directory moves when the block grows. How does the verifier obtain the same digest?
:::

## Going further {#sec-fmt-further}

The file `ResourceTypes.h` is the only complete description of the formats of resources, and its comments are good. For the signatures, read the pages of the Android documentation in the order of the schemes, then `tools/apksig`, the library behind `apksigner`, whose class `ApkVerifier` explains
each refusal. `bundletool` is open source and small enough to answer the questions that its documentation leaves open. The specification of the class loader context is in `art/runtime/class_loader_context.h`.
