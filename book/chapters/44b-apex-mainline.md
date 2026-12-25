# APEX Modules and Mainline {#ch-apex}

An update of the whole system needs a new build, a test of everything, and a restart into another slot. A module
replaces one part, for example the time zones or the Bluetooth stack, on devices with different builds. This chapter
answers four questions: what is in the file, what `apexd` does with it, how a bad module is removed again, and
which parts of your own product deserve to be modules. The module that the examples change is `com.android.tzdata`.

::: {.history title="From the 2014 course"}
For live updates, the course proposed the package managers of the Linux distributions: `dpkg`, RPM, or the small `dpkg` of BusyBox.
Android had only the complete image and the applications. A module is between the two: a package with a name and a version, as in a
distribution, but one file, signed, and never unpacked.
:::

## One image, two signatures {#sec-apex-format}

An APK contains files that the package manager extracts or maps one by one. A library in an APK cannot be used by a
daemon that starts before the package manager. An [APEX]{.idx key="APEX!format"} contains a *file system image*, which
the kernel can mount very early. The archive is an APK, because this gives a name, a version, and an installer for free:

```{.stack caption="com.android.tzdata.apex: 962,560 bytes" #fig-apex-file}
ZIP entries: apex_payload.img (stored)|apex_pubkey|apex_manifest.pb|AndroidManifest.xml
Inside the image: ext4 or EROFS: /etc/tz/...|hash tree|vbmeta: signature
Signing block: signature v3 of the archive
Directory: ZIP central directory
```

The image is not compressed, and begins at a multiple of 16 KB: it is mounted [*from inside the archive*]{.idx key="APEX!loop mount"}. The size of the file is a multiple
of 4096, for a reason that comes [below](#sec-apex-start). The image ends with the same structures as a partition ([chapter 51](#ch-keys)), and the same tool reads them:

```sh
$ unzip -q com.android.tzdata.apex -d parts
$ avbtool info_image --image parts/apex_payload.img
Image size:               864256 bytes
Original image size:      843776 bytes
Algorithm:                SHA256_RSA4096
    Hashtree descriptor:
      Tree Size:             12288 bytes
      Root Digest:           42282341aaf2cfa9b7e691316449d999c30f0befc294c0315916e7a8693ec53c
    Prop: apex.key -> 'com.android.tzdata'
```

Two signatures protect two readers:

| | Signature of the image | Signature of the archive |
|:--|:----------------------|:-------------------------|
| Format | AVB, one RSA key per module | APK signature v3, one certificate |
| Verified by | `apexd`, at each start | the package manager, at installation |
| Compared with | `apex_pubkey` of the *factory* file of the same name | certificate of the installed module |
| Protects | every read, with dm-verity | the installation, the identity of the package |

: The two signatures of a module {#tbl-apex-signatures}

The second line contains the most important rule: *a module can only be updated by the holder of the key of its
factory version*, and a module without a factory version cannot be installed. (AOSP prepares an exception, the
*brand-new APEX*, whose public key must be in a read-only partition; it is disabled on this build.)

`apex_manifest.pb` holds the name, the version, and what the dynamic linker needs to know: `provideNativeLibs`,
`requireNativeLibs`, `jniLibs`. The flag `supportsRebootlessUpdate` permits a replacement without restart.

A *compressed* APEX (`.capex`) is a second archive around the first one. It saves space in `/system`, but the module must be
decompressed on `/data` at the first start: this is the space that `allocateSpace()` reserves before
[an OTA](#sec-ota-space). Our build does not use it.

### Open one, make one

`deapexer list` and `deapexer extract` open a module on the workstation; on a device it is simpler: `ls -R /apex/NAME`. In the build,
one block of `Android.bp` makes a module: [chapter 11](#ch-androidbp) builds one for `opal`. Outside of the build, the
steps are visible. `make-apex.sh` opens the module of the device and adds a file:

```{.sh include="44b-apex/make-apex.sh" snippet="unpack"}
```

Then it closes it again. Each file needs an owner, a mode, and an SELinux label, because nobody will set them later:

```{.sh include="44b-apex/make-apex.sh" snippet="pack"}
```

The device accepts this module, because its keys are in the source tree. A product that keeps them lets anybody
replace its C library: check yours with `apex_pubkey`, module by module, and see [the release keys](#sec-keys-release).

## What apexd does at each start {#sec-apex-start}

```
0.684 apexd: Started. subcommand = --bootstrap
0.711 apexd-bootstrap: No sessions to revert/activate.
0.764 apexd-bootstrap: Activated 88 packages. duration=52ms
```

These lines of the kernel log come from our device, 0.7 second after the start of the kernel. All modules are mounted
before `/data` exists. This is recent. For years, there were two rounds: a few *bootstrap* modules first
(`runtime`, `i18n`, `tzdata`, `virt`, `vndk`), and the others after the mount of `/data`, where the updates are; hence
the two mount namespaces of [chapter 18](#ch-init). Now, an updated module is [*pinned*]{.idx key="APEX!pinned"}: `apexd` asks f2fs for the list of the
blocks of the file (`FIEMAP`), saves it in `/metadata/apex/images`, and at the next start makes a dm-linear device directly on these blocks. (Our first module had 913,736 bytes, and was refused: *Extent is not sector-aligned*. `signapk` has the option `--align-file-size`; our script fills the archive itself.)
The virtual devices of an OTA use [the same method](#sec-ota-space). `apexd --dump` shows the mode:

```
config: file_backed_mount=true mount_before_data=true uses_pinned_apex=true
```

![Which file becomes active](figures/ch44b-choice.pdf){#fig-apex-choice width=66%}

Three consequences of the [figure](#fig-apex-choice):

- **An OTA wins if it is newer.** After an OTA with version 7 in `/system`, a version 6 on `/data` is ignored, then deleted. The
  version numbers of your modules must therefore grow with your builds.
- **A damaged update is not fatal.** If the activation fails, `apexd` marks the session as failed, returns to the previous list, and restarts;
  as a last resort, it activates the factory version.
- **`/apex/NAME` is a bind mount** of `/apex/NAME@VERSION`. Always use the first path.

After the mount, others continue: `init` reads the `.rc` files of the modules ([`perform_apex_config`]{.idx}), `linkerconfig` writes one linker
namespace per module, [`derive_classpath`]{.idx} computes `BOOTCLASSPATH` from the fragments in each module, and `derive_sdk` computes the
[SDK extensions](#ch-sdk).

## Mainline: the modules of Android {#sec-apex-mainline}

[Mainline]{.idx} is the list of modules that Google updates on certified devices, through the Play Store, every month, without the
manufacturer. The *format* is open to all; the *service* is for devices with Google's applications. Their modules are signed by
Google, and named `com.google.android.*`; those of AOSP are `com.android.*`, and nobody updates them but you.

`modules.sh` reads `/apex/apex-info-list.xml` and the content of each module of the device:

```
$ ./modules.sh 'android.(art|bt|tzdata|virt|wifi|tethering|hardware.boot)$'
com.android.art           372899999 system      33172 ext4  factory B=5 S=1 I=4 L=29 A=0
com.android.bt            372899999 system      29424 ext4  factory B=1 S=0 I=0 L=2 A=1
com.android.hardware.boot 1         vendor        572 ext4  factory B=0 S=0 I=1 L=0 A=0
com.android.tethering     372899999 system      31668 ext4  factory B=4 S=0 I=1 L=27 A=2
com.android.tzdata        372899999 system        940 ext4  factory B=0 S=0 I=0 L=0 A=0
com.android.virt          372899999 system      66564 erofs factory B=1 S=1 I=3 L=18 A=3
com.android.wifi          372899999 system      20092 ext4  factory B=1 S=0 I=1 L=14 A=3
7 modules, 178 MB, 6 of them in system
```

The columns are the name, the version, the partition, the size in KB, and the file system of the image. *B* and *S* count the jars in the class paths of all applications and of `system_server`, *I* the services of `init`, *L* the native
libraries, *A* the applications.

| Family | Modules of our device |
|:-------|:----------------------|
| Runtime | `runtime` (C library, linker), `art`, `i18n` (ICU), `tzdata`, `conscrypt` (TLS), `sdkext`, `vndk.v31` to `v34` |
| Connectivity | `tethering` (Connectivity, eBPF), `resolv`, `wifi`, `bt`, `nfcservices`, `uwb`, `ipsec`, `cellbroadcast`, `telephonycore` |
| Media | `media` (extractors), `media.swcodec`, `mediaprovider` |
| Permissions, privacy | `permission`, `adservices`, `ondevicepersonalization`, `healthfitness`, `appsearch`, `devicelock` |
| System | `adbd`, `os.statsd`, `scheduling`, `configinfrastructure`, `crashrecovery`, `rkpd`, `extservices`, `profiling`, `uprobestats`, `webapp` |
| Machines | `virt`, `compos` ([chapter 52](#ch-avf)), `neuralnetworks`, `npumanager` |

: The modules of AOSP on the device {#tbl-apex-mainline}

They are the parts that parse data from outside (media, Bluetooth, Wi-Fi, TLS) and the parts that applications depend on. The other
50 modules of the device come from `vendor`, `product`, and `system_ext`: HALs, and old VNDK libraries for old vendor images. They
are never updated alone; APEX is used here as a *container*, which gives each HAL its own copy of its libraries.

What a manufacturer may not do: change the source of a Mainline module on a certified device. A bug in `wifi` is corrected
in AOSP, not in your tree. On a product without certification, you may change everything, and must then update everything.

## Installation {#sec-apex-install}

A module is usually in use when its new version arrives. The normal path is a [staged session]{.idx key="staged session"}: verified
now, active after the next restart.

```{.seq caption="A staged installation" #fig-apex-staged}
participants: Installer, system_server, apexd, init, Watchdog
Installer -> system_server: session: APEX, staged
system_server -> apexd: submitStagedSession
apexd: verifies: key, version, every block through dm-verity
apexd --> system_server: VERIFIED
system_server -> apexd: markStagedSessionReady
== restart, /data with a checkpoint ==
init -> apexd: apexd-bootstrap
apexd: ACTIVATED: mounts the new version
system_server -> apexd: boot completed: SUCCESS
Watchdog: crashes during the next days?
```

A session may contain several modules and applications ([*train*]{.idx key="APEX!train"}): all are activated, or none. The commands are those of applications:

```sh
$ adb install --staged com.android.tzdata-2.apex      # or: pm install --apex --staged FILE
$ adb shell pm list staged-sessions
```

`module-cycle.sh` does this on the second device. It first tries three modules that must fail:

```
$ pm install --apex --staged other-key.apex
Error [-22] [apexd verification failed : public key doesn't match the pre-installed one]
$ pm install --apex --staged corrupt.apex
Error [-22] [apexd verification failed : Can't verify /dev/block/dm-18; corrupted?: I/O error]
$ pm install --apex --non-staged com.android.tzdata-2.apex
Failure [INSTALL_FAILED_INTERNAL_ERROR: APEX installation failed:
 ... does not support non-staged update]
```

Then the real one:

```
$ pm install --apex --staged --enable-rollback com.android.tzdata-2.apex
Success. Reboot device to apply staged session
$ pm list packages --apex-only --show-versioncode com.android.tzdata     # after the restart
package:com.android.tzdata versionCode:372900000
$ cat /apex/com.android.tzdata/etc/opal.txt
opal: time zones, version 2
$ grep ' /apex/com.android.tzdata ' /proc/mounts                    # before: /dev/block/loop5
/dev/block/dm-19 /apex/com.android.tzdata ext4 ro,dirsync,seclabel,nodev,noatime 0 0
```

The factory module was a loop device on a file of `/system`, which has its own dm-verity. The new one is a dm-verity device on a dm-linear device on the blocks of `/data`.

**Without a restart.** If the manifest permits it, and if the module has no library or JNI code used by others, `apexd` stops the services of
the module, unmounts it, and mounts the new version. `--force-non-staged` skips the conditions, for tests only:

```
$ pm install --apex --force-non-staged com.android.tzdata-2.apex
Success
$ logcat -d -s apexd
20.544 installAndActivatePackage() received by ApexService, path: ...base.apex force : 1
20.611 Unmounting /apex/com.android.tzdata
20.692 Copied new apex com.android.tzdata from ... to the image com.android.tzdata_0.apex
20.704 Mapped the image com.android.tzdata_0.apex as /dev/block/dm-21
20.741 Installation succeeded from ...base.apex to /dev/block/dm-21
```

Two tenths of a second. But a program that had opened a file of the old version keeps it: the old mount is only detached (`MNT_DETACH`). If
its device is still used, `apexd` leaves the file, and deletes it at the next start.

### Who may install

`adb` may, on every build. An application needs `INSTALL_PACKAGES`, and its name in a configuration of the system, in
`/product/etc/sysconfig` for example. Otherwise the answer is *Update of APEX package ... is not allowed*:

```xml
<config>
    <!-- This installer may use staged sessions, and update the modules of Mainline. -->
    <whitelisted-staged-installer package="org.example.opal.updater" isModulesInstaller="true" />
    <!-- It may also update this module of the vendor. -->
    <allowed-vendor-apex package="org.example.opal.hal" installerPackage="org.example.opal.updater" />
    <rollback-whitelisted-app package="org.example.opal.hal" />
</config>
```

AOSP contains none of these lines, and no program that downloads modules. `INSTALL_PACKAGES` goes in the permission allowlist, as for
[every privileged application](#ch-system-apps).

## The way back {#sec-apex-rollback}

Three mechanisms watch three different moments:

| Moment | Who sees the problem | Who acts |
|:-------|:---------------------|:---------|
| Activation | `apexd` cannot verify or mount the file | `apexd`: previous list, restart |
| First start | `init`: a program with updatable parts crashes 4 times (`sys.init.updatable_crashing`); or no `boot_completed` after 10 minutes | `apexd`: revert of the session, restart |
| Next days | [`PackageWatchdog`]{.idx}: 5 crashes or ANRs in one minute, or 5 restarts of `system_server` in ten | `RollbackManager` |

: Who removes a bad module {#tbl-apex-rollback}

Each state of a session is a file in `/metadata/apex/sessions`, so that a power cut never leaves a doubt:

![A staged session](figures/ch44b-sessions.pdf){#fig-apex-sessions width=100%}

During the first start, `/data` is in [checkpoint mode](#sec-updates-checkpoint), as after an OTA: if the session is reverted, the
data are restored too. For this reason, a device without checkpoints accepts only one staged session at a time.

[RollbackManager]{.idx} covers the days that follow. An installation with `--enable-rollback` keeps the old version, and a copy of the data of
the applications of the module, for at most 60 days; [`RollbackPackageHealthObserver`]{.idx} uses them automatically during the first 14
days. The watchdogs and these policies are themselves in a module, `com.android.crashrecovery`. By hand:

```
$ pm rollback-app com.android.tzdata
Success. Reboot device to apply staged session
$ dumpsys rollback                                                  # after the restart
1087561302:
  -state: committed
  -isStaged: true
  -packages:
    com.android.tzdata 372900000 -> 372899999 [0]
```

The old version comes back as a staged session, from the copy that was kept: `/proc/mounts` still shows a dm device, not the file of `/system`.

A native crash does not say which module is guilty. The observer then rolls back *all* recent updates with a low impact. This is a good
reason to install few things at once. Rollback of *applications* uses the same service, and works without a restart.

The mechanism does not reach the platform. If a module writes a new file format outside of `/data/misc/apexdata/NAME`, its old version
finds data that it does not understand. This is a rule for the author of the module, not for the installer.

## Your own modules {#sec-apex-own}

| Question | OTA of the platform | Module | Application |
|:---------|:--------------------|:-------|:------------|
| Native daemon or HAL | yes | yes | no |
| Library for others | yes | with a stable C API | no |
| Java in the boot class path | yes | yes, with a stable API | no |
| Kernel, bootloader, SELinux policy | yes | no | no |
| Restart | yes | usually | no |
| Test needed | all | the module on each supported build | the application |
| Rollback of the data | f2fs checkpoint | checkpoint, then copies | copies |

: Where does this code belong? {#tbl-apex-where}

Good candidates in an embedded product: the driver daemon of a sensor that changes often, a model for recognition, a set of
certificates, a codec. Bad candidates: code that needs a new kernel driver, and code that ten others link against.

The price of the format is *stability*. A module that runs on two versions of the platform may only use stable interfaces: the NDK, stable
AIDL ([chapter 25](#ch-aidl)), the module API of the SDK. In `Android.bp`, `updatable: true` with `min_sdk_version` makes the build refuse
everything else. `updatable: false` drops this check: correct for a container that travels only with the OTA.

Several variants of one HAL can be in the image, and the bootloader chooses. Our device has four modules for the name
`com.android.hardware.keymint`; `ro.boot.vendor.apex.com.android.hardware.keymint` selects one of them. One image for several boards
is a good reason to put a HAL in a module, even without any update.

What to verify before the first update in the field:

1. The keys: one AVB key per module, not those of AOSP; archived with the platform keys. `sign_target_files_apks`
   replaces them with `--extra_apks NAME=CERTIFICATE` and `--extra_apex_payload_key NAME=KEY.pem`.
2. The versions: a number that only grows, in the module *and* in the OTA.
3. The space: `/data` holds the old and the new version until the next start.
4. The order: a module that is staged when an OTA arrives is lost. `apexd` refuses sessions from another build fingerprint
   (*APEX build fingerprint has changed*), and your updater must install it again.
5. The return: install version *n* + 1, crash it, and look at `dumpsys rollback`.

::: exercises
1. With `modules.sh`, list the modules that put a jar in the boot class path. Why are they also the modules that need a restart?
2. Mount `apex_payload.img` on your workstation with `sudo mount -o loop,ro`. What is missing compared with `/apex/com.android.tzdata`?
3. Change one byte of `com.android.tzdata-2.apex` after the signature. Which of the two signatures refuses it first? Make a module
   that passes this one and fails at the other.
4. Compare `cat /proc/mounts | grep tzdata` and `dmctl table` before and after `module-cycle.sh`. Which layers appear?
5. A module contains version 12 of a database format, and its previous version knows only 11. Describe a safe sequence of two updates.
6. Your HAL is in a module with `updatable: false`. A colleague installs a new version with `adb` on a test device, then flashes nothing for
   a month and installs an OTA. Which version runs?
:::
