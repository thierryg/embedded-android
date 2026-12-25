# The Workflow of an OTA {#ch-ota}

This chapter follows one update from the end of the build to the clean-up on the device: which file
each step reads, which command makes it, what the package contains byte by byte, what
`update_engine` does with it, and what happens when somebody pulls the plug in the middle. The
principles (slots, snapshots, merge, checkpoint) are in [chapter 53](#ch-updates), the application
that the user sees in [chapter 39](#ch-system-apps). The commands were executed with the build of this book; the
packages were installed on its second virtual device with the scripts of `examples/44-ota`.

::: {.history title="From the 2014 course"}
The course updated a running Linux file by file: `rsync` over SSH, or the packages of `dpkg` and RPM. For Android, the package of that time was
a ZIP file with new files, binary patches, and a program, `updater-script`, that `recovery` executed on the only copy of the system. One
[section](#sec-ota-nonab) shows what remains of it.
:::

## The chain on one page {#sec-ota-chain}

![From the build to the devices](figures/ch44a-chain.pdf){#fig-ota-chain width=88%}

The central object is not the package. It is the *signed target-files archive*: every package, full or
incremental, today or in two years, is computed from it. A team that keeps only its images and its packages
cannot make an incremental update any more, because `ota_from_target_files` needs the exact images that
the devices run and the metadata that describes them. Archive it before you publish the build.

| Step | Command | Input | Output |
|:--------------|:----------------------------|:-----------------------------|:--------------------------|
| Build | `m dist` | sources | `*-target_files.zip`, images |
| Sign | `sign_target_files_apks` | target-files, keys | signed target-files |
| Factory images | `img_from_target_files` | signed target-files | `*-img.zip` |
| Package | `ota_from_target_files` | one or two target-files | `ota.zip` |
| Verify | `check_ota_package_signature`, devices | package | a decision |
| Publish | your server | package, description | an HTTPS address |

: The steps and their commands {#tbl-ota-steps}

All these programs are in `otatools.zip`, another product of `m dist` (or `m otatools-package`): a
release machine needs this archive, not the source tree [@aosp-sign-builds].

## From the build to a signed target-files {#sec-ota-target}

The [target-files]{.idx key="OTA!target-files"} archive of our device has 2.7 GB. It contains each
partition twice: as a tree of files (to sign the applications again) and as an image, plus the
directory `META/`, which carries the decisions of the build system to the release tools:

| File of `META/` | Content | Used for |
|:-----------------------------|:-------------------------------------|:---------------------------------|
| `misc_info.txt` | 171 variables: AVB arguments, keys, sizes, types of file systems | everything |
| `ab_partitions.txt` | list of `AB_OTA_PARTITIONS`, one per line | content of a package |
| `dynamic_partitions_info.txt` | groups of `super`, Virtual A/B parameters | manifest of the payload |
| `apkcerts.txt`, `apexkeys.txt` | the key of each application and module | signing again |
| `otakeys.txt` | extra keys that may sign packages | `otacerts.zip` |
| `postinstall_config.txt` | programs to run before the restart | manifest |
| `care_map.pb` | blocks in use of each file system | verification after the restart |
| `apex_info.pb` | versions of the modules, compressed or not | space needed on `/data` |
| `update_engine_config.txt` | major and minor version of the payload | limits of the generator |
| `*_filesystem_config.txt`, `file_contexts.bin` | owner, mode, label of each file | building the images again |

: The directory META of a target-files archive {#tbl-ota-meta}

`misc_info.txt` answers most questions about a build that you receive without its sources:

```console
$ ./remote-zip.sh get "$base/$product-target_files-$CF_BUILD.zip" tf '^META/misc_info.txt$'
$ grep -E 'virtual_ab|vbmeta_key|rollback_index |dev_cert|partial' tf/META/misc_info.txt
avb_vbmeta_args=--padding_size 4096 --rollback_index 1796428800
avb_vbmeta_key_path=external/avb/test/data/testkey_rsa4096.pem
default_system_dev_certificate=build/make/target/product/security/testkey
partial_ota_update_partitions_list=product system system_ext vbmeta_system init_boot
virtual_ab=true
virtual_ab_compression=true
virtual_ab_compression_factor=65536
virtual_ab_compression_method=lz4
virtual_ab_cow_version=3
```

(`remote-zip.sh`, one of our examples, reads a member of a ZIP archive that stays on its server: 2.7 GB would be much
to download for 171 lines.)

### Signing

A build is signed with the test keys of AOSP. Their private halves are public: a product that ships
with them accepts packages, applications, and system images from anyone. Replacing them is a separate step, on a
separate machine, so that the build server never sees the keys:

```console
$ sign_target_files_apks -o -d /safe/keys \
    --avb_vbmeta_key /safe/keys/avb.pem --avb_vbmeta_algorithm SHA256_RSA4096 \
    --extra_apex_payload_key com.android.art.apex=/safe/keys/art.pem \
    --extra_apks com.android.art.apex=/safe/keys/art \
    opal-target_files.zip signed-target_files.zip
```

The tool opens the archive, signs each APK and APEX with the key that corresponds to its test key,
changes the tag `test-keys` to `release-keys` in the fingerprints, builds the images again, and signs
them for Verified Boot. The mapping `-d DIRECTORY` replaces four families:

| Key of the build | Replaced by | Signs |
|:-----------------|:--------------------|:------------------------------------------------------|
| `testkey` | `DIRECTORY/releasekey` | ordinary applications, **and the OTA packages** |
| `platform` | `DIRECTORY/platform` | applications with the identity of the system |
| `shared`, `media` | same names | contacts, media provider |
| others | `-k OLD=NEW` | network stack, SDK sandbox, NFC, Bluetooth... |

: Keys replaced by the signing step {#tbl-ota-keys}

- `-o` is the option that is forgotten most often. It replaces the *certificates that the device will accept*
  (`/system/etc/security/otacerts.zip`, in the system and in recovery). Without it, the new system
  still trusts the public test key, and refuses *your* next package.
- Look for test keys that remain. `check_target_files_signatures.py` lists the certificate of every
  APK of the archive.
- The AVB keys, the rotation of the keys, and the use of a hardware module are in [chapter
  42](#sec-keys-release).

We did not sign the whole build of this book again: this needs the complete archive. The commands
follow the documentation of the tool.

## Creating the packages {#sec-ota-create}

Two independent questions define a package:

- **How is the content described?** *Full*: the complete new images. *Incremental* (or *delta*): the
  difference from one precise build.
- **Which partitions?** *Complete*: all those of `ab_partitions.txt`. *Partial*: some of them.

This makes four kinds, and [the example]{.idx key="OTA!kinds of packages"} makes all of them. Version 2 of our
system differs from version 1 by one text file in `system_dlkm`:

| Package | Command (without the keys) | Size | Installs over |
|:----------------|:--------------------------------------|---------------:|:------------------|
| full, complete | `ota_from_target_files v2 out.zip` | 1,191,034,223 | any older build |
| incremental, complete | `... -i v1 v2 out.zip` | 129,002 | v1 only |
| full images, partial | `... --partial "system_dlkm ..." v2 out.zip` | 7,515,590 | builds with the same other partitions |
| incremental, partial | `... --partial "..." -i v1 v2 out.zip` | 36,115 | v1 only |

: The four kinds of packages, for the same change {#tbl-ota-kinds}

```{.bash include="44-ota/make-packages.sh" snippet="package"}
```

The complete packages need every image. The script takes them from the full package that the build
server publishes, with `ota_extractor`, which is a useful tool in itself: it converts a full package back
into images that `fastboot` can flash.

```{.bash include="44-ota/make-packages.sh" snippet="complete"}
```

The generator refuses the obvious mistakes. With an older build as target, for example:

```text
Downgrade detected based on timestamp check: pre: 1796846935, post: 1796760535.
Need to specify --override_timestamp OR --downgrade to allow building the incremental.
```

By default it also executes the VINTF compatibility check of the target files (`checkvintf`: do the
framework, the HALs, and the kernel fit together?). Our script switches it off, because it downloads only a
part of the archive. **Never do this in a product**: a partial update of `vendor` alone is
precisely the case where the check finds a fatal error.

### Partial updates {#sec-ota-partial}

A [partial update]{.idx key="OTA!partial"} changes, for example, only the kernel (`boot`, `system_dlkm`,
`vbmeta`), or only `system`. Rules:

1. The payload must have the minor version 7 or more: an `update_engine` that is too old refuses it.
2. Every changed partition comes with the `vbmeta` that contains its digest. `system` without
   `vbmeta_system` gives a device that does not start.
3. With `--partial=` and no list, the tool takes `BOARD_PARTIAL_OTA_UPDATE_PARTITIONS_LIST` of the board.
   The makefiles then also produce a package `*-partial-ota.zip`.
4. The generator removes the other images from its copy of the target-files, and filters the lists
   and the care map in the same way.

What happens to the partitions that are not in the list? The slot must be complete, so the *device* adds
them. The log of the installation shows both cases:

```console
libsnapshot: product_b isn't included in the payload, skipping the cow creation.
partition_update_generator_android: system_dlkm has included in payload
partition_writer: Opening /dev/block/by-name/boot_b partition without O_DSYNC
partition_writer: Applying 1 operations to partition "boot"
```

A dynamic partition costs nothing: the table of `super` for slot B points to the same sectors. A
static one is copied from slot A to slot B, with a hash. The payload of our partial package
has 10 operations for two partitions; the device executed 16, six of them for `boot`, `init_boot`,
`vendor_boot`, and three `vbmeta`, which took 3.5 of the 14 seconds.

### The options that matter

| Option | Effect | Use |
|:----------------------------|:---------------------------------------------|:------------------------------|
| `-i OLD` | incremental from this build | monthly updates |
| `-k KEY` | key of the package | always: the default is the test key |
| `--wipe_user_data` | `POWERWASH=1`: recovery erases `/data` | change of encryption, resale |
| `--downgrade` | allows an older target; implies the wipe | return from a beta |
| `--override_timestamp` | allows an older *date*, no wipe | builds of two branches in reverse order |
| `--spl_downgrade` | allows an older security patch level | laboratory only |
| `--full_ota_partitions LIST` | full images for these, incremental for the others | a partition that somebody modified |
| `--vabc_compression_param` | `lz4`, `zstd,9`, `none` for the snapshot | less space in `/data`, slower |
| `--compression_factor 256k` | bigger groups in the snapshot | less space, more memory at read |
| `--disable_vabc` | uncompressed snapshots | sources before Android 12 |
| `--vabc_cow_version` | format 2 or 3 of the snapshot | old `snapuserd` on the device |
| `--force_minor_version N` | only the operations that version N knows | devices with an old `update_engine` |
| `--enable_lz4diff`, `--enable_zucchini`, `--enable_puffdiff` | algorithms allowed | memory and time of the generator |
| `--skip_postinstall` | no program before the restart | with a wipe |
| `--include_secondary` | a second payload, for `system_other` | preloaded odex files |
| `--custom_image P=FILE` | adds a partition that the build does not know | firmware |

: Options of ota_from_target_files {#tbl-ota-options}

The options `--full_radio`, `--full_bootloader`, `--two_step`, `--block`, and `--verify` exist only
for [devices without slots](#sec-ota-nonab). `create_brick_ota.py` makes an unusual package: a
signed list of partitions to erase, bound to a product and optionally to serial numbers, for a stolen device
(`ota-type=BRICK`). Do not leave one on a public server.

## What delta_generator does {#sec-ota-delta}

`ota_from_target_files` is a Python program that prepares arguments. The work is done by
[`delta_generator`]{.idx key="commands!delta_generator"}, compiled from the same sources as
`update_engine` (`system/update_engine/payload_generator`). It describes each new partition as a list
of *operations* on blocks of 4 KB:

| Operation | Data in the package | The device computes |
|:---------------------------|:-------------------------|:----------------------------------------|
| `REPLACE`, `REPLACE_BZ`, `REPLACE_XZ`, `REPLACE_ZSTD` | new blocks, compressed | decompresses |
| `ZERO`, `DISCARD` | none | zeros |
| `SOURCE_COPY` | none | copies old blocks to a new place |
| `SOURCE_BSDIFF`, `BROTLI_BSDIFF` | binary patch | old + patch |
| `PUFFDIFF` | patch of *decompressed* deflate data | inflate, patch, deflate again |
| `ZUCCHINI` | patch that understands machine code | addresses corrected, then patch |
| `LZ4DIFF_BSDIFF`, `LZ4DIFF_PUFFDIFF` | patch of decompressed EROFS blocks | the same with LZ4 |

: Operations of a payload {#tbl-ota-operations}

![How delta_generator describes one partition](figures/ch44a-delta.pdf){#fig-ota-delta width=66%}

Three ideas explain the result of [the figure](#fig-ota-delta):

- **Blocks first, files after.** Most of an image is unchanged and costs one line in the manifest per
  group of blocks. In our complete incremental, 499,566 blocks (1.9 GB) are described by 523 operations
  `SOURCE_COPY`, and the changed file by 21,834 bytes.
- **The file system is a hint.** The generator reads EROFS or ext4 to know that these blocks are
  `libc.so`, and compares them with the old `libc.so`, wherever it was. It even looks into the APEX files. A
  partition whose format it does not know is compared as one object.
- **Everything is tried.** Each algorithm works in parallel; the smallest result wins, or the plain
  compressed data if no patch is smaller. The limits are 200 MB for bsdiff and 150 MB for puffdiff and zucchini.

For a full package, the image is cut into pieces of 8 MB (2048 blocks), each compressed with bzip2 and xz;
the smaller result is kept, or the raw data. The full package of our device has 267 operations: 238
`REPLACE_XZ`, 14 `REPLACE_BZ`, and 15 `REPLACE`, for data that was already compressed.

What makes an incremental package big is therefore not the number of changes, but *data that is
compressed inside the image*: one changed byte changes all the compressed bytes after it. PUFFDIFF and
LZ4DIFF exist for this case, and [the measurements](#sec-ota-sizes) show its price.

The [minor version]{.idx key="OTA!minor version"} says which operations the *old* system can execute,
because the old `update_engine` installs the new system: 4 brotli, 5 puffdiff, 6 hash trees
computed on the device, 7 partial updates, 8 zucchini, 9 lz4diff, 10 zstd. The tool
takes the lower one of the two builds. A new algorithm therefore helps from the second update on.

The generator also simulates the snapshot, and writes its size in the manifest (`estimate_cow_size`,
`estimate_op_count_max`). The device reserves this space before the download, so that *disk full* appears
in the first seconds, and not after 1 GB.

## Inside the package {#sec-ota-package}

```console
$ unzip -l incremental.zip
      807  META-INF/com/android/metadata
      973  META-INF/com/android/metadata.pb
     3451  apex_info.pb
      160  care_map.pb
    26958  payload.bin
      149  payload_properties.txt
     1675  META-INF/com/android/otacert
```

| Member | Content | Reader |
|:---------------------------------|:-------------------------------------|:-------------------------------|
| `metadata`, `metadata.pb` | conditions and offsets, as text and as protobuf | server, updater, recovery |
| `payload.bin` | everything that will be written | `update_engine` |
| `payload_properties.txt` | hash and size of the payload and of its header | updater, given to `update_engine` |
| `care_map.pb` | blocks to read after the restart | `update_verifier` |
| `apex_info.pb` | modules to decompress: space to reserve | updater (`allocateSpace()`) |
| `otacert` | certificate of the signer | `RecoverySystem.verifyPackage()` |
| comment of the archive | signature of the whole file | the same, and recovery |

: The members of an A/B package {#tbl-ota-members}

The archive does not compress its members (except the certificate), for one reason: a client can read
`payload.bin` *inside* the package, by ranges, without storing anything. The metadata gives the
positions, padded with spaces because they describe the file that contains them:

```console
$ unzip -p incremental.zip META-INF/com/android/metadata
ota-streaming-property-files=payload.bin:5670:26958,payload_properties.txt:32686:149,
    apex_info.pb:1965:3451,care_map.pb:5463:160,metadata:69:807,metadata.pb:944:973
ota-required-cache=0
ota-type=AB
post-build=generic/aosp_cf_x86_64_only_phone/vsoc_x86_64_only:17/CP4A.261205.010/17174557:...
post-build-incremental=17174557
post-sdk-level=37
post-security-patch-level=2026-12-05
post-timestamp=1796846935
pre-build=generic/aosp_cf_x86_64_only_phone/vsoc_x86_64_only:17/CP4A.261205.010/17174557:...
pre-build-incremental=17174557
pre-device=vsoc_x86_64_only
```

`pre-device` and `pre-build` are conditions, `post-*` is the result. (Our two builds have the same
number because our script does not change `system`; a real build number would change here.)

### The payload, field by field

```{.stack caption="payload.bin, format 2; all integers are big-endian" #fig-ota-payload}
Header, 24 bytes [blue]: `CrAU` | version 2 (8 bytes) | size of manifest (8) | size of its signature (4) *2
Manifest [green]: protobuf `DeltaArchiveManifest`: partitions, operations, conditions
Signature of the manifest [red]: protobuf `Signatures`
Data of the operations [yellow]: compressed blocks and patches, in the order of use
Signature of everything [red]: protobuf `Signatures`
```

| Field of the manifest | Meaning |
|:----------------------------------|:------------------------------------------------------------|
| `block_size` | 4096 |
| `minor_version` | 0: full; 2 to 10: incremental |
| `partitions[]` | name, hash and size (old, new), operations, post-install, hash tree, COW estimate |
| `max_timestamp` | a system that is newer than this date refuses the payload |
| `dynamic_partition_metadata` | groups, `snapshot_enabled`, compression, COW version and factor |
| `partial_update` | the device completes the slot itself |
| `apex_info[]` | modules and their decompressed size |
| `security_patch_level` | patch level of the new system |
| `signatures_offset`, `signatures_size` | position of the last signature |

: Main fields of the manifest (`system/update_engine/update_metadata.proto`) {#tbl-ota-manifest}

The example `44-payload` parses this format without any library, in Python and with `awk`. An operation
names its data, its hash, and the blocks that it reads and writes, as *extents* (first block, number of
blocks):

```console
$ ./payload.py ops incremental.zip system_dlkm
0    BROTLI_BSDIFF      20952  to 0+1 2+1 2271+1 2273+2 2294+11 ...  from 0+1 ... 2314+1
1    SOURCE_COPY            0  to 1+1  from 1+1
2    SOURCE_COPY            0  to 3+2048  from 3+2048
3    SOURCE_COPY            0  to 2051+220  from 2051+220
4    BROTLI_BSDIFF        215  to 2272+1  from 429+1139 2272+1
5    SOURCE_COPY            0  to 2305+1  from 2305+1
6    SOURCE_COPY            0  to 2307+7  from 2307+7
7    ZERO                   0  to 2315+24  from -
8    SOURCE_COPY            0  to 2339+1  from 2339+1
```

`payload.py apply` executes the operations on a file, and is the best way to understand them; it does
in 100 lines what `update_engine` does with more precautions.

### Two signatures, two reasons

The first signature covers the header and the manifest only. The device verifies it *before* it
allocates space or writes a block, when it has downloaded some kilobytes. The second one covers the
whole payload. Between them, each operation carries the SHA-256 of its data: a corrupted byte is detected
8 MB later at most, not after the last gigabyte.

The signature does not need the private key on the machine that makes the package. With
[`--payload_signer`]{.idx key="OTA!signature without the key"}, the tool sends two digests of 32 bytes to a
program of yours:

```{.bash include="44-ota/make-packages.sh" snippet="signer"}
```

```console
$ ./make-packages.sh --signer
7515590 $AA_WORK/ota/signed-outside.zip
2026-12-24T17:33:05Z testkey 05d2ba1e5430a33edf6396f6d9a496a78d71af4630c8fde92ede83a2dc106b9b
2026-12-24T17:33:05Z testkey 7ae06c20ccb59e3fc65e4d3bd82b3b282a6a7e6eadfd0298929da732ace3f959
```

The program receives `-in FILE -out FILE` after your arguments (the help text also announces `-inkey`,
but the code does not send it). `signer.sh` uses a file as key and writes a journal; a
product calls its signing service, or `openssl` with a PKCS #11 token. The signature of the whole
archive is made by `signapk`, which needs the key of `-k`: it can be a second key, or be left out
with `--no_signing` if no client of yours verifies the archive (the payload keeps its own
signatures). `payload_signer.py IN.zip OUT.zip` signs a finished package again.

## Real sizes and times {#sec-ota-sizes}

A text file is not a realistic change. These are three official releases of the GKI kernel for arm64
(`android17-6.18`): two releases of the same quarter, and two of successive quarters. Generation on
4 processors:

| Partition image | Full | Same quarter | | Next quarter | |
|:------------------------------------|--------:|--------:|------:|--------:|------:|
| `boot`, kernel not compressed, 44 MB | 12.8 MB | 2.0 MB | 111 s | 7.7 MB | 169 s |
| `boot`, kernel in lz4, 21 MB | 16.9 MB | 4.6 MB | 72 s | 13.1 MB | 111 s |
| `system_dlkm` in EROFS, 16.7 MB | 6.9 MB | 4.1 MB | 11 s | 5.7 MB | 16 s |

: Size of real packages for kernel partitions, and time to generate the incremental {#tbl-ota-gki}

- *Compress in the package, not in the image.* The lz4 kernel saves 23 MB of flash per slot, but its
  packages are larger in the three cases, 2.3 times for the monthly update.
- *Modules are a bad case*: 59% of the full size for a small update. They are compressed by EROFS, and each one contains
  addresses, a signature, and a version string that change at every build.
- *A new quarter is almost a new kernel.* At 60 to 82% of the full size, the incremental package is hardly worth
  its own tests.

The complete full package of the device, partition by partition:

| Partition | Image | In the package | Snapshot (estimate) |
|:-------------|--------------:|--------------:|--------------:|
| `system` | 1,195,532,288 | 712,167,140 | 966,842,197 |
| `product` | 292,982,784 | 209,018,964 | 285,330,126 |
| `vendor` | 283,328,512 | 108,876,944 | 179,921,407 |
| `system_ext` | 240,738,304 | 114,567,940 | 182,818,499 |
| `boot` | 67,108,864 | 19,399,036 | none: a real slot |

: The full package, in bytes {#tbl-ota-full}

Ways to keep packages small, in the order of their effect: change fewer partitions; build
reproducibly (dates and absolute paths in binaries defeat every algorithm: compare two builds of the
same source with `target_files_diff.py`); keep the same toolchain in a maintenance branch; ship large
data (maps, voices, models) as an application or by your own server; compile the kernel uncompressed.

## Verify before you publish {#sec-ota-verify}

| Check | Command | Finds |
|:-----------------------------|:------------------------------------------|:-------------------------------|
| Signatures | `check_ota_package_signature CERT.pem PACKAGE` | wrong key |
| Content | `payload.py info PACKAGE` | forgotten partition, wrong date, wipe |
| Result, on the host | `ota_extractor`, `payload.py apply` + digest | bug of the generator |
| Acceptance | `ota.sh check PACKAGE` | wrong source build, on a device |
| Installation | `ota.sh stream PACKAGE`, restart, tests | everything else |

: Verification of a package {#tbl-ota-verify}

```console
$ check_ota_package_signature testkey.x509.pem incremental.zip
Whole package signature VERIFIED
Verifying A/B OTA payload signatures...
Payload signatures VERIFIED
$ ./ota.sh check incremental.zip
Payload is applicable.
$ ./ota.sh check other-key.zip
onPayloadApplicationComplete(ErrorCode::kDownloadMetadataSignatureMismatch (26))
$ ./ota.sh check other-source.zip
Payload is not applicable.
```

`check` calls `update_engine_client --verify`, which reads the first kilobytes of the payload, verifies the first signature,
and compares the digests of the old partitions. It writes nothing. It has one blind spot, found with our package
`older.zip`: it does not compare the dates, and answers *applicable* for a package that the installation refuses.

The last line of the table is the only complete test. Install *each* package that you publish, from
its real source version, with user data, on real hardware, and read the version afterwards. This is
the reason not to publish too many incrementals.

## Distribution {#sec-ota-distribute}

A server of updates is a server of files with three properties: HTTPS, range requests (`206 Partial
Content`), and a stable address for each version. `examples/44-ota/serve.c` is the smallest one:

```{.c include="44-ota/serve.c" snippet="range"}
```

It has no intelligence, and should not have any. The decision *which package for which device* belongs to a
description, a small JSON file or an API, that the updater reads first:

| Field of the description | Why |
|:----------------------------------------|:-------------------------------------------------------|
| address, offset, size, properties | the four arguments of `applyPayload()` |
| `pre-build` | the updater refuses a package for another build before the download |
| version, date, patch level | shown to the user, compared with the running system |
| size of the snapshot, of the modules | asks for free space first |
| percentage and salt | staged rollout |
| urgency, allowed networks, deadline | policy |
| **signature and expiry date** | the payload is signed, but this file is not: see below |

: What the server tells the updater {#tbl-ota-manifest-server}

[Chapter 39](#sec-sa-release) contains such a file, its generator, and the client. A signed payload does
not protect the choice: an attacker who controls the server can offer nothing (and *freeze* the devices on an old
version), or offer an old release. Sign the description, and give it a short life.

![Which packages a server keeps](figures/ch44a-graph.pdf){#fig-ota-graph width=92%}

**Which incrementals?** Each pair of builds needs a package, a test, and storage. The
usual answer is [the figure](#fig-ota-graph): incrementals from the last two or three versions and from the
factory version, which waits in warehouses, and one full package for all the others. Chains
(v2 to v3 to v4) cost one restart per link; allow them only for a device that cannot store the full snapshot. Use
the statistics: if fewer than 1% of the devices run v2, they take the full package.

**Staged rollout.** The server, or better the device, computes `hash(device identifier + campaign) mod
100` and compares it with the current percentage. The value is stable for a campaign, and changes
with the next one, so that the same users are not always the first. A usual plan: laboratory, 1% for two
days, 10% for three days, 50%, 100%. Between two steps, compare the rate of successful starts and of crashes with that
of the devices that were not updated. Stop at the first deviation: nothing repairs a merged slot.

**Load.** 100,000 devices and a full package of 1.2 GB are 120 TB; with the 129 KB of an ideal
incremental, 13 GB. Use a content delivery network for the packages (they are signed, public, and immutable: cache them for ever), your
own server for the description, and spread the requests over a day with a random delay.

**Resume.** `update_engine` uses `Range: bytes=N-` and expects `206`. A proxy that answers `200` with the
whole file breaks the resume. After a transfer error it waits
20 seconds and tries again, 20 times at most, then reports `kDownloadTransferError (9)`.

## Installation, action by action {#sec-ota-install}

A client calls [`android.os.UpdateEngine`]{.idx key="UpdateEngine (Java)"}: `bind(callback)`, then
`applyPayload(url, offset, size, headers)`. The job of this client (when to update, which network,
what to show, when to restart) is a subject of its own: [a complete updater](#ch-system-apps) shows one
way. From a shell, `update_engine_client` makes the same call; this is all that our `ota.sh` does:

```{.bash include="44-ota/ota.sh" snippet="update"}
```

The *headers* are the lines of `payload_properties.txt`, plus optional orders to the engine:

| Header | Effect |
|:-----------------------------|:------------------------------------------------------------|
| `FILE_HASH`, `FILE_SIZE`, `METADATA_HASH`, `METADATA_SIZE` | identity of the payload; also the key for the resume |
| `SWITCH_SLOT_ON_REBOOT=0` | installs, but does not activate the slot: `setShouldSwitchSlotOnReboot()` later |
| `RUN_POST_INSTALL=0` | skips the optional post-install programs |
| `NETWORK_ID` | the network to use (`Network.getNetworkHandle()`), for example only Wi-Fi |
| `POWERWASH=1` | erases `/data` at the restart |
| `AUTHORIZATION`, `USER_AGENT` | sent to the server |

: Headers of applyPayload() {#tbl-ota-headers}

![The status that update_engine gives to its client](figures/ch44a-status.pdf){#fig-ota-status width=62%}

Inside, the daemon executes a pipeline of *actions*, each in its class. The times are those of our
incremental partial package, streamed to the second device, 13 seconds in total:

| Start (s) | Action | What it does |
|------:|:-----------------------------|:--------------------------------------------------------|
| 0.0 | `ApplyPayload()` | refuses if a merge runs, or if an update waits for its restart; compares the hash with a stored position |
| 0.8 | `UpdateBootFlagsAction` | marks the running slot good |
| 0.8 | `CleanupPreviousUpdateAction` | finishes the merge of the previous update |
| 1.0 | `InstallPlanAction` | hands over the plan: source slot A, target slot B |
| 1.0 | `DownloadAction` | makes slot B **unbootable**, then downloads and writes |
| 1.2 | . . . `DeltaPerformer` | manifest complete; its signature is verified against `otacerts.zip` |
| 1.3 | . . . `libsnapshot` | allocates and maps the snapshots (2.1 s) |
| 5.5 | . . . operations | 16 of them: read old blocks, compute, write |
| 10.8 | . . . end of the download | hash and signature of the whole payload |
| 11.0 | `FilesystemVerifierAction` | reads each new partition again (0.8 s), compares with the manifest |
| 11.8 | `PostinstallRunnerAction` | runs the programs, then **makes slot B active** (0.8 s) |

: The actions of update_engine, with the times of a real installation {#tbl-ota-actions}

The download and the installation are one action: the data are written while they arrive, and no file
contains the whole payload. The verification reads the partitions back from the storage: an error
of the memory or of the flash is found here, not after the restart.

```{.seq caption="Installation" #fig-ota-install}
participants: Updater, update_engine, Server, libsnapshot, Boot HAL
Updater -> update_engine: applyPayload(url, offset, size, headers)
update_engine -> Boot HAL: setSlotAsUnbootable(B)
update_engine -> Server: Range: bytes=5670-
Server --> update_engine: header, manifest, signature
update_engine: signature, date, digests of slot A
update_engine -> libsnapshot: CreateUpdateSnapshots(manifest)
libsnapshot --> update_engine: COW devices for slot B
Server --> update_engine: data, operation after operation
update_engine -> libsnapshot: COPY, REPLACE, XOR, ZERO + resume label
update_engine --> Updater: onStatusUpdate(DOWNLOADING, 0.42)
update_engine: reads slot B again: hash of each partition
update_engine: post-install programs of slot B
update_engine -> Boot HAL: setActiveBootSlot(B)
update_engine --> Updater: onPayloadApplicationComplete(kSuccess)
```

### The space {#sec-ota-space}

The new snapshots are placed first in the free part of `super`, then in files under
`/data/gsi/ota`. An updater should ask before the download: `UpdateEngine.allocateSpace()` with the
properties of the package reserves the space for the compressed modules, and answers how many bytes the user must
free (`getFreeSpaceRequired()`).
`kNotEnoughSpace (60)` is the late version of the same answer. For the full package of our device, the estimates of
the generator add up to 1,634 MB, against 2,025 MB for the images: a full package needs almost as much
room as a second system.

### Writing

For a dynamic partition, `VABCPartitionWriter` translates the operations of the payload into those of
the COW format ([chapter 53](#sec-updates-virtual)). A binary patch is computed at this moment, and its result is stored as
XOR or as compressed blocks: nothing is patched after the restart. For a static partition, the blocks of
the other slot are written directly.

The daemon runs with the task profile `OtaProfiles` (few processors, low priority for the storage, energy saving).
During the installation of the complete package (1.2 GB in two minutes), it used 73% of one processor and 14 to 36 MB
of memory; the free memory of the device did not change.

### Post-install: the applications

`FilesystemVerifierAction` closes the content. Then `PostinstallRunnerAction` mounts the new
partitions on `/postinstall` and executes the programs of `postinstall_config.txt` *from the new
system, on the old kernel*, in the restricted domain `postinstall`. Two are usual:

- `otapreopt_script`: the compiled code of the applications depends on the boot class path, which is new. On
  this device the script only announces the update to ART Service (`pm art on-ota-staged --slot _b`), which
  compiles later, in a job when the device is idle and charging, with the compiler of the new system:
  [Pre-reboot Dexopt]{.idx key="ART!Pre-reboot Dexopt"}. Before Android 15, the script compiled everything
  at this moment, and *FINALIZING* was the longest phase.
- `checkpoint_gc`: asks f2fs to collect its garbage, so that the checkpoint of the first start has room.

Both are `OPTIONAL`: their failure does not cancel the update. An own program (a firmware
for a microcontroller, for example) is added with `AB_OTA_POSTINSTALL_CONFIG`; remember that the old version still runs, and may
have to run again.

## Restart and first start {#sec-ota-first}

The updater restarts the device with `PowerManager.reboot("ota")` or, better, at night with
[Resume on Reboot]{.idx key="Resume on Reboot"}. Without it, a device with a lock screen waits for its user after the
restart: alarms, calls, and messages of most applications need the credential-encrypted storage.

```{.seq caption="Resume on Reboot, with a server" #fig-ota-ror}
participants: Updater, system_server, KeyMint, Server
Updater -> system_server: RecoverySystem.prepareForUnattendedUpdate()
system_server: at the next unlock: encrypts the synthetic password with K_s
system_server -> KeyMint: encrypts again with K_k
Updater -> system_server: rebootAndApply(reason, slotSwitch)
system_server -> Server: K_s, for a short time
== restart into the new version ==
system_server -> Server: K_s back
system_server -> KeyMint: decrypts; K_k and K_s are destroyed
system_server: unlocks the storage; the screen stays locked
```

The first start of the new version, with the times (seconds since the kernel) of the second device:

| Time | Event |
|:-----|:--------------------------------------------------------------------------|
| before 0 | The bootloader decrements the tries of slot B, verifies `vbmeta_b`, starts the kernel |
| 2.5 | `init`, first stage: `/metadata/ota/snapshot-boot` exists: `snapuserd` starts, maps the snapshots |
| 3.3 | `snapuserd` reads all the blocks of each changed partition through dm-verity (76 ms for 9 MB) |
| 6.5 | `/data` is mounted with a checkpoint |
| 26.2 | `sys.boot_completed`; the checkpoint is committed; slot B is *successful* |
| 28.1 | `update_engine`: *Attempting to initiate merge* |
| 31.5 | *MergeCompleted in 3410ms*; slot A becomes unbootable; `snapuserd` stops |

: The first start of the new version {#tbl-ota-first}

The end of the merge has a trap for the author of an updater. The daemon announces it to every bound client with the status
`IDLE`, then with `onPayloadApplicationComplete(0)`: the same callback, and the same *success*, as the end of an installation
(`TerminateUpdateAndNotify()` in `update_attempter_android.cc`). A client that was started again by the restart then believes that a new
update waits. It must accept this callback only if it has itself started an installation; the
[state machine of our updater](#sec-sa-states) does so.

The second line is the reason for the tries: a block that cannot be read makes dm-verity restart the
device. Before `snapuserd` did this work, the program `update_verifier` read the blocks listed in
`/data/ota_package/care_map.pb`, which the updater had copied there. The program and its `.rc` file are still in this build,
but no action starts it any more.

What did the example prove? `whole-cycle.sh` does the complete cycle with a partial package, on the
second device, and compares:

```{.bash include="44-ota/whole-cycle.sh" snippet="partial"}
```

```console
== a partial package: system_dlkm and its vbmeta
ok   slot before
ok   the package is installed
ok   the next start uses the other slot
ok   the partitions that are not in the package were copied to slot b
ok   slot after the restart
ok   content of the new version
ok   the snapshot is merged
ok   slot a cannot start any more
```

And the complete packages, with all the partitions, on the same device:

| | Full, 1,191,034,223 bytes | Incremental, 129,002 bytes |
|:--------------------------------|-----------------:|-----------------:|
| Space for the snapshots | 1,651 MB | 50 MB |
| Preparation of the partitions | 2.3 s | 3.3 s |
| Download and writing | 124 s | 16 s |
| Verification | 6 s | 27 s |
| Post-install | 9 s | 12 s |
| First start: `boot_completed` | 12 s | |
| Merge | 21 s | |

: The complete packages on the second virtual device {#tbl-ota-complete}

The incremental package is 9,000 times smaller, and takes one minute instead of two and a half: the device still reads, compares, and
verifies 2 GB of partitions. On a real product, the flash decides these times, not the network.


## Interrupted, at every step {#sec-ota-interrupt}

| Interruption | State | Afterwards |
|:---------------------------|:-------------------------------------|:-------------------------------------|
| Network lost | the last label is in the COW | retries, then error 9; the same `applyPayload()` continues |
| `update_engine` killed, or restart during the download | position in `/data/misc/update_engine/prefs` | the same |
| Another payload offered | the hash differs | the position is forgotten, starts again |
| Power cut during post-install | slot B not active | the old version starts; installed again |
| After the end, before the restart | slot B active | the update waits; `resetStatus()` cancels it |
| First start fails | tries decremented | after the last: slot A, `/data` as before |
| After the commit, before the merge | slot B successful | nothing: the merge begins at the next start |
| During the merge | `/metadata/ota/state`: *merging* | continues at the next start |
| Wipe of `/data` during the merge | snapshots in `/data` would be lost | recovery finishes the merge first |

: What an interruption does {#tbl-ota-interruptions}

The [resume]{.idx key="OTA!resume"} works per *operation*, not per byte. We killed `update_engine` during the
download of `full.zip`, at 68% of 7.5 MB:

```console
17:16:14.579  delta_performer: Completed 0/9 operations (0%), 4505600/7506862 bytes downloaded
17:16:15.640  main: A/B Update Engine starting
17:16:17.099  delta_performer: Failed to resume update update-state-next-operation invalid: 0
17:16:17.104  Starting a new update http://127.0.0.1:8088/package.zip size: 7506862
```

The first operation of this small package is almost all of it (6,782,680 bytes for the first 8 MB of the image),
and it was not complete: the engine started from zero.
With the complete package, killed at 40%, the second call continues:

```
17:59:17.248 delta_performer: Completed 115/267 operations (43%), 452591616/1191023687 ...
17:59:21.545 delta_performer: Resuming after 116/267 operations (43%), 455766099/1191023687 ...
17:59:21.560 vabc_partition_writer: Resuming update on partition `system` op index 70
serve:       206 bytes 455773142-1191030729, sent 735257588 in 57.1 s
```

The last line comes from the server: the first 38% of the package were not sent again.

## Errors {#sec-ota-errors}

`onPayloadApplicationComplete()` receives a number
(`system/update_engine/common/error_code.h`). Zero is the success: of an installation, or of the
[merge after the restart](#sec-ota-first). The other useful ones:

| Code | Name | Usual cause |
|---:|:---------------------------------------|:------------------------------------------------------|
| 1 | `kError` | see the log: often a snapshot that cannot be created |
| 5 | `kPostinstallRunnerError` | a post-install program that is not optional failed |
| 9 | `kDownloadTransferError` | network, server, or a proxy without ranges |
| 10, 11 | `kPayloadHashMismatchError`, `...Size...` | the file on the server is not the described one |
| 12 | `kDownloadPayloadVerificationError` | signature of the whole payload |
| 15 | `kNewRootfsVerificationError` | the written partition is wrong: memory or flash fault |
| 20 | `kDownloadStateInitializationError` | the old partition cannot be read or is modified |
| 21, 23 | `...MetadataMagicString`, `...ManifestParse...` | the offset does not point to `payload.bin` |
| 26 | `kDownloadMetadataSignatureMismatch` | signed with a key that is not in `otacerts.zip` |
| 28 | `kDownloadOperationExecutionError` | patch or decompression failed |
| 29 | `kDownloadOperationHashMismatch` | incremental for another source build |
| 45 | `kUnsupportedMinorPayloadVersion` | package made for a newer `update_engine` |
| 47 | `kFilesystemVerifierError` | the new partition cannot be read |
| 48 | `kUserCanceled` | `cancel()` |
| 51 | `kPayloadTimestampError` | the package is older than the system |
| 52 | `kUpdatedButNotActive` | success, with `SWITCH_SLOT_ON_REBOOT=0` |
| 60 | `kNotEnoughSpace` | snapshots do not fit in `super` + `/data` |
| 61 | `kDeviceCorrupted` | the merge failed |
| 64 | `kOverlayfsenabledError` | `adb remount` was used on this device |
| 65, 66 | `kUpdateProcessing`, `kUpdateAlreadyInstalled` | called twice |

: Error codes of update_engine {#tbl-ota-errors}

We produced four of them on the second device. `other-source.zip`: 29 after 2.9 seconds, when the first copy
read a block that is not the expected one. `other-key.zip`: 26 after 0.4 s. `older.zip`: 51 after
0.4 s. A second package before the restart: 66 at once. After each refusal the running system is untouched, but slot B
is *unbootable*: until a successful update, this device has no spare version.

Where to look, in this order:

```console
# logcat -b all -s update_engine:* snapuserd:* init:* vold:* Checkpoint:*
# ls /data/misc/update_engine_log/          the same log, one file per run of the daemon
# update_engine_client --follow             status and progress of a running update
# snapshotctl dump                          state of each snapshot
# bootctl get-active-boot-slot; bootctl get-snapshot-merge-status
# ls -l /metadata/ota /metadata/ota/snapshots
```

## By cable: sideload and recovery {#sec-ota-recovery}

The same package installs without the running system. In recovery, `adb sideload` serves the file
from the computer block by block; recovery verifies the signature of the whole archive against its own
copy of `otacerts.zip`, then checks the metadata:

1. `pre-device` is this device, and the serial number is in the list, if there is one;
2. the type is `AB` for an A/B device;
3. `pre-build` and `pre-build-incremental` are the installed version (an incremental package);
4. `post-timestamp` is not older than the system, unless `ota-downgrade=yes`;
5. the build tag is the same: a `release-keys` device does not accept a `test-keys` package;
6. the security patch level does not go down.

Then it starts `update_engine_sideload`, the same library as the daemon, linked into one program that
finds its payload in a local file. The other slot is written, and after the restart the merge takes place as usual. A
factory reset from recovery while a merge runs is dangerous for the snapshots in `/data`; recovery finishes the merge
first, which is why the wipe can take minutes after an update.

Recovery accepts one more certificate than the system, if you want:
`PRODUCT_EXTRA_RECOVERY_KEYS`, for a repair center.

### Devices without slots {#sec-ota-nonab}

The generator still writes packages for old products (`PRODUCT_OTA_FORCE_NON_AB_PACKAGE`,
`--force_non_ab`), and `bootable/deprecated-ota` contains the program that installs them:

| Element | Non-A/B | A/B |
|:-----------------------|:--------------------------------------------|:-----------------------------|
| Installed by | recovery, device not usable | `update_engine`, in the background |
| Recipe | `updater-script` (language *edify*), executed by `update-binary` of the package | manifest |
| Data | `system.new.dat.br` (new blocks), `system.patch.dat` | operations |
| Order of the blocks | `system.transfer.list`: `new`, `move`, `bsdiff`, `imgdiff`, `zero`, `erase`, `stash`, `free` | extents |
| Temporary space | blocks saved (*stash*) in `/cache` | COW |
| Package | in `/data`; [`uncrypt`]{.idx key="commands!uncrypt"} writes the list of its blocks to `/cache/recovery/block.map`, because recovery cannot decrypt files | streamed |
| Start | command in `/cache/recovery/command` and `misc` | active slot |
| Options | `--two_step` (recovery first), `--full_radio`, `--full_bootloader` | |
| Resume after a power cut | last command recorded in `/cache` | position in `prefs` |
| New system does not start | no way back | the other slot |

: Updates without slots, compared {#tbl-ota-nonab}

The interesting idea was the transfer list: an update *in place* must never overwrite a block that a
later command still reads. The tool sorts the commands, and saves the blocks of cycles. The merge
of Virtual A/B has inherited exactly this problem, and the same solution.

## Enabling updates in a product {#sec-ota-enable}

Updates need cooperation from the board file to the server. The table goes through the layers from
the bottom to the top. *Check* is a command on a running device; the last column is what you see when the
line is missing.

| Item | Where, value | Check | If it is missing |
|:------------------------|:------------------------------|:---------------------------|:--------------------------|
| **Bootloader** | | | |
| Two slots, counters, *successful* | bootloader + `misc` | `fastboot getvar all` | no rollback |
| Name of the slot | `androidboot.slot_suffix` | `getprop ro.boot.slot_suffix` | `update_engine` is not started |
| `fastboot set_active`, state of the merge | bootloader, HAL | `fastboot set_active other` | no repair; broken merges |
| Verified Boot, rollback index | libavb, tamper-evident storage | `getprop ro.boot.vbmeta.device_state` | old versions accepted |
| **Partition table** | | | |
| `boot`, `init_boot`, `vendor_boot`, `dtbo`, `vbmeta*`: `_a` and `_b` | GPT | `ls /dev/block/by-name` | error 7 or 20 |
| `misc`, `metadata` (16 MB or more) | GPT, one copy | same | no state, no snapshots |
| `super` | one copy + reserve | `lpdump` | error 60 |
| **Kernel** | | | |
| `BLK_DEV_DM`, `DM_VERITY`, `DM_SNAPSHOT` | GKI: yes | `zcat /proc/config.gz` | no start |
| `BLK_DEV_UBLK` or `DM_USER`, `IO_URING` | GKI: yes | same | snapshots without compression |
| `F2FS_FS` with checkpoint | GKI: yes | same | no protection of `/data` |

: What updates need, below Android {#tbl-ota-enable-low}

| Item | Where, value | Check | If it is missing |
|:------------------------|:------------------------------|:---------------------------|:--------------------------|
| **BoardConfig.mk** | | | |
| A/B | `AB_OTA_UPDATER := true` (default) | `ro.build.ab_update` | a non-A/B package |
| Partitions | `AB_OTA_PARTITIONS` | `ro.vendor.build.ab_ota_partitions` | an old image that never changes |
| `super` | `BOARD_SUPER_PARTITION_SIZE`, `_GROUPS`, sizes | `lpdump` | build error |
| Recovery | `BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT` | `adb reboot recovery` | no sideload |
| Partial packages | `BOARD_PARTIAL_OTA_UPDATE_PARTITIONS_LIST` | `misc_info.txt` | `--partial=` fails |
| **device.mk** | | | |
| Dynamic partitions | `PRODUCT_USE_DYNAMIC_PARTITIONS` | `ro.boot.dynamic_partitions` | no Virtual A/B |
| Virtual A/B | inherit `vabc_features.mk` | `ro.virtual_ab.enabled`, `.compression.enabled` | full A/B, or huge snapshots |
| Snapshot format | `PRODUCT_VIRTUAL_AB_COMPRESSION_METHOD`, `_COW_VERSION` | `snapshotctl dump` | default values |
| Boot control HAL | `com.android.hardware.boot`, and `...boot-service.default_recovery` | `bootctl get-number-slots` | errors when the slot changes |
| Sideload | `update_engine_sideload` | `adb sideload` | "Installation aborted" |
| Post-install | `AB_OTA_POSTINSTALL_CONFIG`, `checkpoint_gc` | `postinstall_config.txt` | slow first start |
| Keys | `PRODUCT_DEFAULT_DEV_CERTIFICATE`, `PRODUCT_EXTRA_OTA_KEYS` | `otacerts.zip` | error 26, or everyone can sign |
| **fstab** | | | |
| Logical partitions | `logical,slotselect,first_stage_mount,avb` | `/vendor/etc/fstab.*` | the old version starts again |
| `/metadata` | `first_stage_mount,formattable` | `mount` | snapshots not found |
| `/data` | `checkpoint=fs`, f2fs | `vdc checkpoint supportsCheckpoint` | broken data after a rollback |
| **Client** | | | |
| Updater | privileged application, own domain | `dumpsys package` | nothing happens |
| Permissions | `RECOVERY`, `ACCESS_CACHE_FILESYSTEM`, `REBOOT` + allowlist | same | `SecurityException` |
| SELinux | `update_engine_service`, `ota_package_file` | `logcat`, `avc:` | the service is "not found" |
| Directory | `/data/ota_package` | `ls -ld` | only for packages that are not streamed |
| Server | HTTPS, ranges, signed description | `curl -r 0-99 -I` | error 9 |

: What updates need, in the product {#tbl-ota-enable-high}

You do not have to add `update_engine`, `update_verifier`, `otapreopt_script`, `snapuserd` (in the system and in
the generic ramdisk), or `otacerts`: the generic system makefiles contain them. Four traps:

- **Which file of `virtual_ab_ota/` to inherit?** The directory has a history:
  `launch.mk` (Android 11, no compression), `launch_with_vendor_ramdisk.mk` and `compression.mk` (12),
  `android_t_baseline.mk` (13). For any device launched since Android 14, `vabc_features.mk`, alone.
- **`PRODUCT_SHIPPING_API_LEVEL` stays at the version of the launch.** It selects defaults (COW version 3
  from 35 on), and the XOR feature needs 33. Raising it at an upgrade enables features that the first ramdisk
  of the devices in the field does not have.
- **The recovery needs its own copies** of the boot control HAL and of the certificates.
- **The state must survive.** `misc` and `metadata` must never be in `AB_OTA_PARTITIONS`, in a factory
  "refresh" script, or erased by `fastboot -w` variants of your tools during a merge.

### The files of the board `opal`

```{.make include="44-ota/aosp/device/example/opal/BoardConfig-ota.mk" snippet="board"}
```

```{.make include="44-ota/aosp/device/example/opal/device-ota.mk" snippet="device"}
```

The policy of the updater is easy to forget, because AOSP has no example of it. There, only
`system_server`, `gmscore_app`, and the applications with the UID `system` may talk to `update_engine`. An
updater that is signed by the platform and privileged, but has its own UID, gets *service not found*. It needs a domain:

```{.te include="44-ota/aosp/device/example/opal/sepolicy/opal_updater.te" snippet="updater"}
```

### An audit of a device or of a product

`ota-audit.sh` (and `ota-audit.py`, with the same output) reads these facts from a running
device, compares them with a file of rules, and explains each missing item. It also reads the makefiles
of a product directory:

```console
$ ./ota-audit.sh device
OK       build     the build is A/B (ro.build.ab_update): true
OK       build     list of updated partitions: boot,init_boot,odm,...
OK       build     every partition of the list has two slots: none
OK       build     dynamic partitions: true
OK       build     Virtual A/B: true
OK       build     compressed snapshots: true
OK       build     snapshots managed by snapuserd: true
OK       boot      the bootloader gives the slot (androidboot.slot_suffix): _a
OK       boot      the boot control HAL answers: 2
OK       boot      the running slot is marked successful: yes
OK       boot      partition misc: yes
OK       boot      /metadata is mounted: yes
OK       programs  update_engine runs: running
OK       programs  update_verifier: yes
OK       programs  snapuserd: yes
OK       programs  otapreopt_script: yes
OK       fstab     slotselect on the logical partitions: none
OK       fstab     first_stage_mount on the logical partitions: none
OK       fstab     avb on the logical partitions: none
OK       fstab     checkpoint on /data: fs
OK       kernel    device mapper: yes
OK       kernel    dm-verity: yes
OK       kernel    block device served by a process: yes
OK       client    /data/ota_package: system:cache 770
OK       client    certificates of the packages (otacerts.zip): 1
MISSING  client    an application with the permission RECOVERY
                   -> AOSP has no updater: write one, privileged, with its allowlist
WARNING  product   the packages are not signed by the test key: yes
                   -> PRODUCT_DEFAULT_DEV_CERTIFICATE still points to the public key of AOSP
WARNING  product   the bootloader is locked: unlocked
                   -> an unlocked device accepts any image: normal for development only
OK       state     dm-verity is enforcing: enforcing
OK       state     no overlay on the partitions: 0
OK       state     no merge in progress: none
28 ok, 2 warnings, 1 missing
$ ./ota-audit.sh product aosp/device/example/opal
...
16 ok, 0 warnings, 0 missing
```

The device of this book is a correct *platform* and an incomplete *product*: AOSP contains no
application that installs updates, its packages are accepted if they are signed with a key that everybody
has, and its bootloader is open.

## Troubleshooting and checklist {#sec-ota-checklist}

| Symptom | Look at | Usual reason |
|:----------------------------------|:----------------------------|:----------------------------------|
| `applyPayload` never answers | `logcat -s update_engine` | `CLEANUP_PREVIOUS_UPDATE`: waits for the merge |
| "Can't find service" | `avc: denied { find }` | domain of the updater |
| Works with `adb`, fails with the application | `avc: denied`, address `http://` | policy; or cleartext and the network identifier |
| Error 29 on a few devices only | `snapshotctl dump`, version | they do not run the version that they announce, or were remounted |
| Error 60 | `df /data`, `lpdump` | full telephone; estimate too large: `zstd`, factor 256 KB |
| The old version is back after the restart | `bootctl`, `ro.boot.bootreason`, `console-ramoops` | kernel or `init` failure; fstab without `slotselect` |
| ... and the update is offered again, for ever | the updater | it must remember a version that failed |
| First start very slow | `dumpsys package dexopt` | post-install skipped, or not finished |
| Device slow after an update | `ps`, `snapshotctl dump` | merge of a full package; it ends |
| Recovery: "signature verification failed" | keys of recovery | signed without `-o`, or recovery not updated |
| Incremental as big as the full one | `payload.py info` | compressed data; build not reproducible |

: Troubleshooting {#tbl-ota-trouble}

Before the first device leaves the factory:

- [ ] The factory image accepts a package signed with the release key, and refuses the test key.
- [ ] `ota-audit.sh device` reports nothing missing on the release build (`userdebug` variant).
- [ ] An update installs with 500 MB of free space, and gives a clear message with 50 MB.
- [ ] Power cut during the download, during the first start, and during the merge: tested 100 times each, by a
      relay, on real hardware.
- [ ] A version that does not start comes back alone, with the data of the user.
- [ ] A device two years old, with an expired certificate and a wrong clock, can still be updated.
- [ ] Target-files, keys, and symbols of the factory build are archived in two places.
- [ ] The campaign can be stopped, and somebody has the right to stop it at night.

::: exercises
1. Run `make packages` in `examples/44-ota`, then `payload.py info` and `payload.py ops` of `44-payload` on
   both packages. Explain each operation of the incremental one.
2. Install `incremental.zip` on the second device with `ota.sh stream`, and follow it with `logcat -s
   update_engine`. Fill the table of the actions with your own times.
3. Stream `full.zip` at 300 KB/s (`ota.sh stream full.zip 300`), kill `update_engine` in the
   middle, and start again. From which byte does the second transfer begin? Why?
4. Write the description file of a campaign for four source versions, and the 10 lines of shell that
   choose the package for a device from its `pre-build`.
5. Your new version needs a new firmware in a microcontroller. Design it so that a rollback of Android
   still works: which program writes the firmware, when, and who verifies the version?
6. A build has an own partition `calib` that must never change, and an own partition `dsp` that must follow the
   system. What do you write in `BoardConfig.mk`, in the fstab, and in the partition table?
7. The private key of the packages is stolen. The keys of Verified Boot are safe. What can the thief do, and in
   which order do you react?
:::
