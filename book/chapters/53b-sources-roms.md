# Repositories, ROMs, Vendor Files, and Application Sources {#ch-roms}

"Android" is not one download. Google publishes several thousand git repositories, each chip and phone maker publishes others, and volunteers assemble them into complete systems. Then come the files that nobody may publish freely, and the places where a device without Google Play finds its applications. This chapter answers four questions: where is each source code, which systems are built from it, where do the vendor files come from, and where do the applications come from. Every address was checked on December 24, 2026. This list ages quickly: check the date of the last commit before you depend on anything.

## The official server {#sec-roms-official}

[Chapter 9](#ch-source) shows how to download the platform. This section shows what else is on the same server. The host [`android.googlesource.com`]{.idx key="android.googlesource.com"} has 3169 public repositories. The platform uses only 1089 of them. The kernel, Android Studio, AndroidX, the NDK, and the emulator each have a manifest of their own, as [the figure](#fig-roms-hosts) shows.

![The official hosts, and the manifests that use them](figures/ch53b-hosts.pdf){#fig-roms-hosts width=100%}

### The hosts

| Address | Content |
|:--------------------------------|:------------------------------------------------------------|
| `android.googlesource.com` | The repositories. Read them with git, `repo`, or a browser |
| `android-review.googlesource.com` | [Gerrit]{.idx}: changes proposed, tested, and merged ([chapter 3](#ch-ecosystem)) |
| `cs.android.com` | [Code search]{.idx} with cross-references, by branch |
| `ci.android.com` | Results of the public builds: images, symbols, host tools, pinned manifests |
| `flash.android.com` | Installs an image on a Pixel phone from a browser |
| `chromium.googlesource.com` | Chromium, the source of the WebView |
| `boringssl.googlesource.com` | BoringSSL, copied into `external/boringssl` |
| `github.com/androidx`, `github.com/google/perfetto`, `github.com/google/android-cuttlefish`, `github.com/android/ndk` | Projects that Google also keeps on GitHub |

: The official hosts of Android {#tbl-roms-hosts}

The names on the server follow a few prefixes: `platform/` (2601 repositories), `kernel/` (205), `device/` (199), `toolchain/` (95), and `trusty/` (40). The [appendix](#app-repos) gives the complete list, by group. The server gives it too, in one request: `https://android.googlesource.com/?format=TEXT`, or `format=JSON` with the descriptions.

### One server, many manifests

A repository name says little. To know whether a repository is used, look for it in a [manifest]{.idx key="manifest!of other programs"}:

| Program | Repository and branch of the manifest | Projects | State in December 2026 |
|:---------------|:-------------------------------------------|:-----|:----------------------------|
| Platform | `platform/manifest`, `android-latest-release` | 1089 | Published in Q2 and Q4 |
| Common kernel | `kernel/manifest`, `common-android17-6.18` | 58 | Active, commits this week |
| Next kernel | `kernel/manifest`, `common-android-mainline` | 60 | Active, commits this week |
| AndroidX | `platform/manifest`, `androidx-main` | 52 | Active, commits this week |
| Android Studio | `platform/manifest`, `studio-main` | 49 | Active, commits this week |
| Emulator | `platform/manifest`, `emu-main-dev` | 76 | Active, commits this week |
| NDK | `platform/manifest`, `ndk-r30` | 27 | One branch per release |
| Trusty | `trusty/manifest`, `main` | 81 | No commit since March 2025. Trusty now comes with the platform |
| Generic bootloader | `kernel/manifest`, `uefi-gbl-mainline` | 35 | Last change in September |

: The manifests of the official server {#tbl-roms-manifests}

This table shows an important difference. The platform is developed inside Google and published twice a year. The [common kernel]{.idx key="kernel!common (ACK)"}, AndroidX, and Android Studio are developed in public, and you can follow each change. The branches `main` of many platform repositories still exist, but they stopped in March 2025. A bug fixed in the common kernel is visible the same day. A bug fixed in `frameworks/base` is visible six months later, or in the security branch.

Each program is downloaded in the same way:

```sh
repo init -u https://android.googlesource.com/kernel/manifest -b common-android17-6.18
repo sync -c -j4
```

The example `53b-repos` compares these manifests with the list of the server. It reads both files in the same way, and it keeps the pair (path in the tree, name on the server):

```{.python include="53b-repos/repos.py" snippet="load"}
```

The command `cover` takes the manifests one after the other, and counts the repositories that the previous ones did not use:

```{.python include="53b-repos/repos.py" snippet="cover"}
```

```console
$ ./repos.py cover server.txt platform.xml androidx.xml studio.xml ndk.xml emulator.xml \
      kernel-6.18.xml trusty.xml pixel9.xml
  1089   1089 new  platform.xml
    52     36 new  androidx.xml
    49     28 new  studio.xml
    27     10 new  ndk.xml
    76     26 new  emulator.xml
    58     28 new  kernel-6.18.xml
    81      5 new  trusty.xml
    82     69 new  pixel9.xml
  1878 repositories in no manifest
```

So more than half of the server is in none of these manifests: old devices, old prebuilt files, and one repository per Rust crate, a layout that was abandoned. When a search engine sends you to a repository of this server, check first that a living manifest uses it.

### What is no longer published {#sec-roms-pixel}

Until 2025, a Pixel phone was the reference device of AOSP: its device tree, its kernel, and an archive of its vendor files were public. This is no longer true. The reference target is now [Cuttlefish]{.idx}, the virtual device ([chapter 14](#ch-running)).

| File | What the server still has |
|:---------------------------|:------------------------------------------------------------------|
| Device trees `device/google/*` | Up to the Pixel 9 family, last tags of Android 15. Nothing for Pixel 10 and later |
| Kernels `kernel/google-modules/*` | Up to the Pixel 9a, last tags `android-16.0.0_r0.9`, June 2025 |
| Archives of drivers | Last archives for Android 15, May 2025 [@roms-drivers] |
| Complete factory images | Still published for each release [@pixel-factory-images] |

: The Pixel files on the public servers {#tbl-roms-pixel}

The kernel is under the GPL, so Google must still give its source code to the owners of the devices. Since Android 16, it does so on request, through a form, as an archive without the git history [@roms-pixel-kernel]. The documentation of the Pixel kernels covers the Pixel 6 to 9a only [@roms-pixel-doc]. The projects that support Pixel phones now build their device trees from the factory images. The section on [vendor files](#sec-roms-blobs) explains how.

### Mirrors {#sec-roms-mirrors}

Several universities in China keep a complete [mirror]{.idx key="mirror!of AOSP"} of the git server. They are useful in countries where the official host is slow or blocked. A mirror can be late, or wrong. A commit identifier is a hash of the content, so one comparison is enough:

```console
$ for u in https://android.googlesource.com \
           https://mirrors.tuna.tsinghua.edu.cn/git/AOSP \
           https://mirrors.bfsu.edu.cn/git/AOSP \
           https://mirrors.ustc.edu.cn/aosp \
           https://mirror.nju.edu.cn/git/aosp; do
>     git ls-remote $u/platform/manifest refs/heads/android-latest-release | cut -c1-12
> done
4d72de2fe043
4d72de2fe043
4d72de2fe043
4d72de2fe043
4d72de2fe043
```

The mirrors of Tsinghua University (TUNA), BFSU, USTC, and Nanjing University were up to date. The mirror of Shanghai Jiao Tong University, named in older guides, did not offer AOSP anymore. The organization `aosp-mirror` on GitHub has only 100 repositories, and it stopped in November 2025. Use it to link to a line of code, not to build. For a team, a [mirror of your own](#ch-source) is the better answer.

## The sources of the manufacturers {#sec-roms-vendors}

AOSP does not start on a real board. The board needs a kernel with its drivers, a device tree, and HAL implementations. These files come from the maker of the SoC, in a [BSP]{.idx key="BSP!sources"} (Board Support Package).

| SoC maker | Public source | State in December 2026 |
|:--------------|:---------------------------------------------|:-----------------------------------|
| Qualcomm | `git.codelinaro.org/clo/la` | Active. Replaces `source.codeaurora.org`, which is closed |
| NXP | `github.com/nxp-imx/imx-manifest` | Active: `imx-android-17`. The proprietary part is a separate archive |
| Texas Instruments | `git.ti.com/cgit/android` | Answers irregularly. See also the page of each SDK |
| Rockchip | `github.com/rockchip-linux/kernel` | Kernel active. The Android repositories (`rockchip-android`) are old |
| MediaTek | `github.com/MediaTek-Labs` | Boards for the Internet of Things. The phone BSP is under contract |
| Broadcom (Raspberry Pi) | `github.com/raspberry-vanilla` | Active: Android 17 for Pi 4 and Pi 5, by volunteers |
| RISC-V | `github.com/riscv-android-src`, `aosp-riscv` | Old forks (Android 10 to 12). A part of the work is in AOSP |

: Where the SoC makers publish {#tbl-roms-soc}

For Rockchip, Allwinner, and Amlogic, the complete Android BSP usually comes from the maker of the board, for example Radxa. The public sites of the last two did not answer when this table was made. For any of these chips, ask the supplier for three things before you choose the board: the Android version of the BSP, the kernel branch, and the date of the last security merge.

A device manufacturer distributes a modified Linux kernel, so the GPL obliges it to publish the source code of this kernel ([chapter 3](#ch-ecosystem)). It does not oblige it to publish anything else. Most publish one archive or one branch per model:

| Manufacturer | Address | Content |
|:--------------|:-------------------------------------|:---------------------------------------------|
| Samsung | `opensource.samsung.com` | One archive per firmware: kernel and some platform files |
| Xiaomi | `github.com/MiCode/Xiaomi_Kernel_OpenSource` | One branch per device |
| Sony | `opendevices.sony.net`, `github.com/sonyxperiadev` | AOSP device trees, kernels, binaries. Newest: Xperia 1 V and 5 V |
| Fairphone | `code.fairphone.com` | Build instructions, kernels, binaries, up to the Fairphone (Gen. 6) |
| Motorola | `github.com/MotorolaMobilityLLC` | Kernels |
| OnePlus | `github.com/OnePlusOSS` | Kernel manifests, by SoC and model |
| Nothing | `github.com/NothingOSS` | Kernels, by SoC |
| Oppo, Vivo, Realme | `github.com/oppo-source`, `vivo-source`, `realme-kernel-opensource` | Kernels |
| LG, Huawei | `opensource.lge.com`, `consumer.huawei.com/en/opensource` | Archives |

: Where the device manufacturers publish {#tbl-roms-oem}

Two manufacturers go beyond the obligation. Sony and Fairphone publish enough to build a complete system for some of their phones, with the binaries in a separate download. If you need a real phone as a development platform, begin with them.

::: warning
A phone is useful for development only if its [bootloader]{.idx key="bootloader!unlocking policy"} can be unlocked. This is less and less common. Samsung removed the option with One UI 8 in 2025, Xiaomi and OnePlus limit the number of devices per account, and HTC closes its service on December 31, 2026. A community list follows the policy of each manufacturer [@roms-unlock]. Check it before you buy.
:::

## The distributions {#sec-roms-distros}

A distribution, often called a [custom ROM]{.idx}, is AOSP plus a set of devices, changes in the framework, applications, and an update server. [Chapter 65](#ch-variants) describes the forks as products. Here, the question is practical: which source code is alive, for which devices, and with which guarantees. Few of them start from AOSP directly. Most add their changes to LineageOS, which brings the device trees ([figure](#fig-roms-family)).

![Which distribution is built on which source](figures/ch53b-family.pdf){#fig-roms-family width=88%}

### General distributions

| Name | Base | Google services | Source | State in December 2026 |
|:----------------|:--------------|:-----------------|:--------------------|:-------------------------|
| [LineageOS]{.idx} | Android 17 | none | `github.com/LineageOS` | 24.0 since October; weekly builds, 380 targets |
| crDroid | LineageOS 24 | added by the user | `github.com/crdroidandroid` | active, December 18 |
| Evolution X | LineageOS 24 | included | `github.com/Evolution-X` | active, December 23 |
| PixelOS | AOSP 17 QPR2 | included | `github.com/PixelOS-AOSP` | active, December 18 |
| Paranoid Android | AOSP 17 and CodeLinaro | not checked | `github.com/AOSPA` | last manifest in October |
| VoltageOS | AOSP 17 | not checked | `github.com/VoltageOS` | active, December 4 |
| AxionAOSP | LineageOS 24 | chosen at build | `github.com/AxionAOSP` | active, November 29 |
| RisingOS Revived | LineageOS 24 | included by default | `github.com/RisingOS-Revived` | active, December 17 |

: General distributions: more devices, more settings {#tbl-roms-general}

LineageOS is the center of this world. Its 24.0 release supports 247 build targets on Android 17, and older branches keep 133 more, with security patches [@roms-los24]. Its device trees and kernels are the best public documentation for many phones. It does not include Google applications, and it does not support a locked bootloader [@roms-los-faq].

### Distributions without Google

"Degoogled" covers two different things. The first is to remove the proprietary applications of Google, which AOSP does not contain anyway. The second is to replace the *services* behind them, because many applications fail without them. [microG]{.idx} is a free implementation of a part of Google Play services. The system must let microG present the signature of Google to the applications, a change called [signature spoofing]{.idx} [@roms-spoofing]. It is a hole in the model of [chapter 33](#ch-packages), so a serious distribution limits it to microG only.

| Name | Base | Devices | microG | Locked bootloader |
|:-----------------|:---------------|:------------------------|:-----------|:-------------------------|
| [/e/OS]{.idx} | LineageOS | about 300, 32 of them official | included | official builds only |
| iodéOS 8 | LineageOS 24 | over 50 | included, removable | Pixel, Fairphone, some Motorola |
| LineageOS for microG | LineageOS | as LineageOS | included | as LineageOS |
| Volla OS 16 | not stated | phones and tablet of Volla | included | not checked |
| CalyxOS 8 | AOSP 17 | Pixel, Fairphone, Motorola, Shift | optional | yes |

: Distributions without Google applications {#tbl-roms-degoogled}

These five projects are active in December 2026. /e/OS 4.5.2 came out on December 22, but with the security patches of November. Its official builds are of type `user`, and the community builds of type `userdebug`, a type made for development, in which `adb` can become root. LineageOS for microG states on its own page that its APEX files are signed with public [test keys]{.idx}, a problem open since Android 12 [@roms-losmicrog]. For this reason, do not use it for a product. CalyxOS stopped its releases in August 2025 and came back in July 2026 with new keys and a new signing system [@roms-calyx].

### Hardened distributions

| | [GrapheneOS]{.idx} | [CalyxOS]{.idx} |
|:-------------------|:---------------------------------------------|:-----------------------------------|
| Devices | Pixel 6a to 10a; Pixel 11 experimental | Pixel, Fairphone 4 to 6, some Motorola, SHIFTphone 8 |
| Base | `android-17.0.0_r2`, several releases a month | Android 17, monthly releases |
| Google services | Google Play as normal applications, in the sandbox | microG, optional |
| Main changes | Memory allocator, `exec` spawning, USB control, per-application switches | Privacy defaults, free applications, firewall |
| Verified Boot | Required, own key, attestation application | Yes, own key |
| License, source | MIT and AOSP licenses, `github.com/GrapheneOS` | `gitlab.com/CalyxOS` |

: The two hardened distributions that are active {#tbl-roms-hardened}

GrapheneOS supports few devices on purpose. Its requirements include a bootloader that locks again with another key, a secure element, memory tagging, and quick firmware updates from the manufacturer [@roms-graphene-faq]. In 2026, it announced a partnership with Motorola for devices in 2027. For an embedded product, it is above all a source of ideas and patches. Its hardened allocator, for example, is a separate project that works on any Linux system. [DivestOS]{.idx}, a third project of this kind, stopped in December 2024 [@roms-divest]. Its patches still circulate, but nobody updates them.

### Free software only

[Replicant]{.idx} removes every proprietary file, including those of the hardware. This is the most demanding goal, and the result shows the price. The last release, 6.0 0004 of June 2022, is based on Android 6.0 and supports at most 13 devices, and the functions that need a proprietary file are missing [@roms-replicant]. No development is visible today. The Free Software Foundation started LibrePhone, which studies the proprietary files of current phones. It is a research project, not a system that you can install.

### Boards, computers, televisions

| Name | Target | Base | State in December 2026 |
|:------------------|:-------------------------|:-------------------|:--------------------------------|
| raspberry-vanilla | Raspberry Pi 4 and 5 | AOSP 17 | active, December 14 |
| KonstaKANG | Raspberry Pi 5 | LineageOS 24, AOSP 17 | active; parts for non-commercial use only |
| [Emteria]{.idx} | Raspberry Pi, industrial boards | Android 17 | commercial product, with OTA and device management |
| [Waydroid]{.idx} | Container on a Linux desktop | LineageOS 20 | active: 1.6.3 in May |
| Bliss OS | PC (x86-64) | several | public images paused, development active |
| Android-x86 | PC | Android 9 and older | no release since 2022: abandoned |
| GloDroid | Boards with free drivers | AOSP | last commits in April |
| LineageOS for TV | Android TV boxes | LineageOS | active, as LineageOS |

: Systems for boards, computers, and televisions {#tbl-roms-boards}

For a first contact with a real board, raspberry-vanilla is the most instructive: a local manifest of a few lines on top of a tag of AOSP, and a device tree short enough to be read in an afternoon.

```sh
repo init -u https://android.googlesource.com/platform/manifest -b android-17.0.0_r2
curl -L --create-dirs -o .repo/local_manifests/manifest_brcm_rpi.xml \
  https://raw.githubusercontent.com/raspberry-vanilla/android_local_manifest/android-17.0/manifest_brcm_rpi.xml
repo sync
. build/envsetup.sh && lunch aosp_rpi5-cp4a-userdebug
make bootimage systemimage vendorimage && ./rpi5-mkimg.sh
```

### Generic system images

A [GSI]{.idx key="GSI!sources"} is a `system` image that runs on the vendor partition of any device that respects Treble ([chapter 26](#ch-hal)). It is the quickest way to try a new version on a device whose source code you do not have. Google publishes one for each release and each beta version, with or without Google services, for tests only [@roms-gsi]. [TrebleDroid]{.idx} publishes patches that correct the differences of many vendor partitions. Its source code follows Android 17, but its last published image is from June 2025 (Android 16), so a current one must be compiled.

::: {.history title="From the 2014 course"}
In 2014, the slides listed three forks: CyanogenMod, Replicant, and MIUI. CyanogenMod closed at the end of 2016, and its community continued the code as LineageOS. Replicant has made no release since 2022. MIUI became HyperOS, the system of Xiaomi. The advice of the slide is still good: a `diff` between a fork and AOSP is one of the best ways to learn how the framework works.
:::

### How to judge a distribution {#sec-roms-judge}

A distribution replaces the manufacturer as the source of all your security updates. The word "secure" on its page proves nothing. Five questions, each with a command, give a better answer. The last column is the output on the virtual device of this book, a development build that fails nearly all of them:

| Question | Property or command | This device |
|:-----------------------------------------|:----------------------------------------|:---------------|
| Is it a `user` build? | `ro.build.type` | `userdebug` |
| Is it signed with private keys? | `ro.build.tags` | `test-keys` |
| Is the bootloader locked, with a key? | `ro.boot.verifiedbootstate` | `orange` |
| How old are the patches of the framework? | `ro.build.version.security_patch` | `2026-12-05` |
| How old are the patches of the drivers? | `ro.vendor.build.security_patch` | `2026-12-05` |

: Five properties that say a lot about a ROM {#tbl-roms-judge}

- **The keys.** With `test-keys`, anybody can sign an update that the device accepts, because the private keys are in AOSP. Check the APEX files too, not only the property ([chapter 51](#ch-keys)).
- **Verified Boot.** `orange` means an unlocked bootloader: a modified system starts without an error. `yellow` is the best state for a third-party system: locked, with the key of the distribution. `green` is for the manufacturer only.
- **The two patch levels.** A volunteer can add the fixes of the framework to any device. Only the manufacturer can correct the modem, the GPU driver, and the TEE. When it stops, `ro.vendor.build.security_patch` stops too. Distributions name this honestly "extended support". A ROM that shows a recent date for the framework on a phone of 2018 is up to date on one half only.
- **The speed.** Compare the date of the last release with the monthly bulletin. Since 2026, the source of QPR1 and QPR3 is not published. CalyxOS states that it cannot update the proprietary parts of the Pixel in time for these versions.
- **The people.** Who holds the signing key, and what happens if this person leaves? CalyxOS stopped for eleven months for this reason: a person with access to the keys left, and the project had to replace them [@roms-calyx-letter].

## Services that build or publish images {#sec-roms-builders}

You do not always need 400 GB of disk. These services give an image without a complete local build:

| Service | What you get | State and limits |
|:----------------------------|:---------------------------------|:----------------------------------|
| `ci.android.com` | Images of AOSP: Cuttlefish, GSI, kernels, host tools | Official. The virtual device of this book comes from there |
| `flash.android.com` | A Pixel phone with a GSI or a preview | Official, in the browser |
| `download.lineageos.org` | Weekly builds of LineageOS | Signed by the project; list of builds and hashes |
| `docker-lineage-cicd` | A container that builds LineageOS for a list of devices | Active. Same machine requirements as a normal build |
| Emteria | Images composed in a web page | Commercial |
| `crave.io` | Remote build machines, with an offer for ROM developers | Commercial. The free service was not checked |
| `robotnix` | Reproducible builds described in Nix | The README says "currently unmaintained" |

: Services that build or publish images {#tbl-roms-builders}

The free machines of services such as GitHub Actions are too small for a complete platform build. A "ROM builder" template found there therefore needs a machine of your own. Look also at how it signs. With the test keys, the result is not secure. If it asks for your private key, remember that a service that signs for you can also sign without you.

To build a distribution yourself, the steps are always the same. This is LineageOS 24 for the Fairphone 5, whose code name is `FP5` [@roms-los-build]:

```sh
repo init -u https://github.com/LineageOS/android.git -b lineage-24.0 --git-lfs --no-clone-bundle
repo sync
source build/envsetup.sh
breakfast FP5        # downloads the device tree and the kernel, then selects the product
                     # vendor/fairphone/FP5 must exist: see the next section
brunch FP5           # builds the package that recovery installs
```

LineageOS asks for 64 GB of memory and 400 GB of disk for these versions. The result is signed with test keys until you follow the page on signing [@roms-los-sign]. Do this before the first installation: a device that already runs a build with other keys must be erased or migrated.

## Vendor files {#sec-roms-blobs}

### Why they exist

The command `breakfast` above stops with an error if a directory is missing: `vendor/fairphone/FP5`. This directory holds the [vendor files]{.idx key="vendor files"}, also called [blobs]{.idx key="blob|see{vendor files}"}: the binary files that make the hardware work and whose source code is not public. For the Fairphone 5, the list of LineageOS has 1171 files:

- **firmware**, loaded into another processor: modem, DSP, Wi-Fi, Bluetooth, GPU;
- **HAL implementations and libraries**, in `/vendor/lib64`: camera, OpenGL and Vulkan, DRM, fingerprint;
- **calibration and configuration**, in `/vendor/etc`: audio tables, camera tuning, thermal limits;
- **trusted applications**, for the TEE: KeyMint, Widevine;
- **images of small partitions**: `abl`, `tz`, `modem`, and others, needed to update the firmware.

The kernel and these files form one set. A HAL library calls the private `ioctl` numbers of one version of one driver. For this reason, the vendor files, the device tree, and the kernel must come from the same release of the manufacturer.

::: warning
**The legal position is simple. These files are not free software.** They belong to the manufacturer and its suppliers. Google writes about its own archives that they are "for use only on your personal devices and may not be redistributed by you" [@roms-drivers]. A repository on GitHub that collects such files does not give you a license, even if the repository has a license file. Extracting them from your own phone, for this phone, is the usual practice of developers. To sell a product, you need an agreement with the SoC maker or the module maker, which also gives you the updates and the right to redistribute.
:::

### From a factory image to a `vendor/` tree

[The diagram](#fig-roms-extract) shows the complete path. Two files of the device tree control it: `proprietary-files.txt`, the list, and `extract-files.py`, the exceptions.

```{.seq caption="From the image of the manufacturer to the vendor tree and the build" #fig-roms-extract}
participants: Maker, Images, Extractor, vendor/, Soong
Maker -> Images: factory image or OTA package (ZIP)
Images: payload.bin or super.img: find the partitions
Images -> Images: unpack, then read ext4 or EROFS
== extract-files.py, in the device tree ==
Extractor -> Images: each line of proprietary-files.txt
Images --> Extractor: the file, checked by SHA-1 if pinned
Extractor: fixups: rename, patch, add a library
Extractor -> vendor/: proprietary/, radio/
Extractor -> vendor/: Android.bp, FP5-vendor.mk, BoardConfigVendor.mk
== build ==
vendor/ -> Soong: prebuilt modules, namespaces
Soong --> vendor/: missing library: correct the list
```

The list has one file per line. The syntax is small, and these lines come from the real list of the Fairphone 5:

```
# Unpinned blobs from Fairphone/FP5/FP5:15/AQ3A.240912.001/VT34:user/release-keys
vendor/lib64/libadsprpc.so
vendor/lib64/egl/libEGL_adreno.so;SYMLINK=vendor/lib64/libEGL_adreno.so
vendor/lib64/com.qualcomm.qti.dpm.api@1.0.so;MODULE_SUFFIX=_vendor
system_ext/bin/wfdservice64|6b738758fe3d21d6d53d3fb522e1321b54592fa9
```

The first line names the exact build that the files come from. A colon renames the file. A hyphen before the name declares a module, so that other modules can link with it. After the bar, a SHA-1 hash *pins* a version: the file comes from another release or was modified, and the tool must not replace it [@roms-los-blobs].

The script contains what the list cannot say. A library compiled for the previous Android version often needs a symbol or a dependency that has changed. The tool corrects the ELF file:

```python
    'vendor/lib64/libmorpho_movie_stabilizer.so': blob_fixup()
        .clear_symbol_version('AHardwareBuffer_acquire'),
    'vendor/lib64/libwvhidl.so': blob_fixup()
        .add_needed('libcrypto_shim.so'),
```

You then run it on an image or on a connected device. The three commands below are for a LineageOS tree:

```sh
cd device/fairphone/FP5
./extract-files.py ~/images/FP5-factory.zip      # from the package of the manufacturer
./extract-files.py                               # or from the connected phone, through adb
./setup-makefiles.py                             # only rewrite the makefiles, from the list
```

### Where to find the files {#sec-roms-where}

The best source is always the image of the manufacturer, for the exact model, downloaded from its site. The other sources save time, but you cannot know who touched the files.

| Source | Content | Remarks |
|:------------------------------|:-----------------------------------|:---------------------------------|
| Your own device | What runs today | Needs root for some files |
| Factory image, OTA package | All the partitions | Google, Fairphone, and others publish them. See `examples/44-payload` |
| Binary archive of the maker | A `vendor/` tree ready to use | Sony, Fairphone, NXP, old Pixel archives |
| [`TheMuppets`]{.idx key="TheMuppets"} (GitHub, GitLab) | One repository per LineageOS device | 457 projects for `lineage-24.0` |
| `proprietary_vendor_*` | Same format, by other developers | Quality varies; read the commit messages |
| Firmware dumps | All the files of a firmware, in git | `dumps.tadiphone.dev`, by manufacturer |
| [`adevtool`]{.idx key="adevtool"} | A tool, not files | GrapheneOS: builds the tree from the Pixel images |

: Where vendor files come from {#tbl-roms-blobs}

**TheMuppets** centralizes the output of `extract-files.py` for the devices of LineageOS. A local manifest adds one device:

```xml
<!-- .repo/local_manifests/muppets.xml -->
<manifest>
  <project name="TheMuppets/proprietary_vendor_fairphone_FP5" path="vendor/fairphone/FP5"
           remote="github" revision="lineage-24.0" clone-depth="1" />
</manifest>
```

The largest groups are Xiaomi (86 projects), Motorola (69), Samsung (65), and OnePlus (55). Each repository contains `Android.bp`, the two makefiles, `proprietary/`, and often `radio/` with the firmware images. The large files use Git LFS: without the option `--git-lfs` of `repo init`, you get text files of three lines, and the build fails with strange ELF errors.

**adevtool** answers the end of the Pixel device trees. It downloads the factory image of one build, compares it with what AOSP builds, and writes the difference as a vendor module, with the files, the makefiles, and the missing properties. It then checks the result against a list of hashes [@roms-adevtool]:

```sh
yarn install --cwd vendor/adevtool
source build/envsetup.sh
adevtool generate-all -d tokay          # result in vendor/$VENDOR/$DEVICE
```

**Dump tools** such as DumprX and `dumpyara` accept nearly any package format of any manufacturer. They unpack all the partitions, the boot images, the configuration of the kernel, and the device tree blobs, which is the right start for a device that nobody supports. The public collections of dumps are made with them. They are good for reading, for example to compare the `init.rc` files of two phones. They are a poor source for a build, because the origin of each file is lost.

### The rest of the set

With the files, take the device tree and the kernel of the same origin:

| Part | LineageOS name | Contains |
|:---------------|:--------------------------------------------|:------------------------------------|
| Device tree | `android_device_fairphone_FP5` | Makefiles, list, SELinux, overlays, `fstab` |
| Kernel | `android_kernel_fairphone_qcm6490` | Source, or prebuilt GKI with modules |
| Vendor files | `proprietary_vendor_fairphone_FP5` | The result of the extraction |

: The three parts that make a device {#tbl-roms-set}

The file `lineage.dependencies` of the device tree names the other repositories, and `breakfast` downloads them. In your own product, replace it with an explicit manifest, with fixed revisions ([chapter 9](#ch-source)).

## Application stores and repositories {#sec-roms-stores}

### Who signs the application?

Without Google Play, a device still installs applications. The important question about a store is not its size but its signature. Android accepts an update only with the certificate of the installed version ([chapter 33](#ch-packages)). So whoever holds the key controls the application on the device, for its whole life. [The figure](#fig-roms-trust) shows the possible cases.

![The ways of an APK to the device, and who signs it](figures/ch53b-trust.pdf){#fig-roms-trust width=100%}

There is a practical consequence. An application from F-Droid and the same application from Google Play often have different signatures. You cannot update one with the other: you must uninstall it first, and lose its data.

### Free software repositories and clients

| Name | Who signs | Content and checks | State in December 2026 |
|:-----------------|:-------------------|:-----------------------------|:------------------------|
| [F-Droid]{.idx} | F-Droid, or the developer if reproducible | Built from source; 5169 packages | client 2.0 since November |
| [IzzyOnDroid]{.idx} | developer | Packages of the developers, scanned; 1406 applications | active |
| Guardian Project | the project | Its own applications | active |
| [Accrescent]{.idx} | developer | Key pinned before the first installation | alpha, 0.30 |
| [Obtainium]{.idx} | developer | Not a store: follows release pages (GitHub, GitLab, sites) | active |
| Droid-ify, Neo Store | as the repository | Clients for F-Droid repositories | active |
| [Aurora Store]{.idx} | as Google Play | Client of Google Play, without its application | active, 4.8.6 |

: Free software stores and clients. None of them requires an account, and all the clients are open source {#tbl-roms-free}

F-Droid is the reference for a device without Google. It compiles each application from its public source, on its own servers, and refuses proprietary libraries. This moves the trust from hundreds of developers to one organization, which holds one key per application. [Reproducible builds]{.idx} remove this last point: if the build of F-Droid is identical to the APK of the developer, F-Droid distributes it with the signature of the developer [@roms-fdroid-repro]. The price of this method is time. An update can arrive several days after the release.

IzzyOnDroid and Obtainium make the opposite choice: the file of the developer, at once, without a build. Aurora Store is different again. It uses the servers of Google Play with an anonymous account or yours, without any agreement with Google, so it can stop working at any time. It is a tool for your own phone, not for a product.

### Commercial stores and mirrors

| Store | Who signs | Checks, account, remarks |
|:--------------------|:----------------------|:--------------------------------------------------------|
| Google Play | Google or developer | Needs a certified device and an agreement ([chapter 3](#ch-ecosystem)) |
| Samsung Galaxy Store | developer, or store for a bundle | Samsung devices |
| Huawei AppGallery | store or developer | Replaces Google Play on Huawei devices |
| Xiaomi GetApps | not checked | Xiaomi devices |
| Amazon Appstore | store, always | Closed on Android phones since August 20, 2025. Fire tablets and Fire TV only |
| [Aptoide]{.idx} | developer, if "Trusted" | Several stores in one; the badge means scanned and signed by the author |
| [APKMirror]{.idx} | developer | Mirror. Compares each certificate with the previous versions |
| APKPure | developer, as claimed | Mirror. Its own client contained malware in April 2021 |
| RuStore | developer | Russia. The signature must match the other stores |

: Commercial stores and mirrors {#tbl-roms-commercial}

Other stores exist, and their signing rules were not checked for this book: Uptodown, the Epic Games Store, ONE store in Korea, and the Chinese stores of Tencent, Oppo, Vivo, and Honor. China has no Google Play, so an application there is published in several stores at once.

The case of APKPure deserves attention. The applications of the site were not modified. The *client*, version 3.17.18, included an advertising library that installed other programs [@roms-apkpure]. A store client has the permission to install packages, so it is the most sensitive application of a device. Choose it with more care than the applications themselves.

This book does not list the sites that distribute "cracked" or "modded" applications: these copies are illegal, and because they are signed again with an unknown key, nothing proves what was added to them.

### Verify a file before you install it {#sec-roms-verify}

The site says nothing reliable about an APK, but its certificate does. The tool `apksigner` of the SDK verifies the signature and prints the certificate:

```console
$ apksigner verify --print-certs journal.apk
Signer #1 certificate DN: CN=Test key of the examples
Signer #1 certificate SHA-256 digest: 69fb4ccc670d16ea08ea44ef08d919cf60823a2b51a9e26c[...]
```

The first command proves only that the file is intact since its signature. Anybody can sign. The decision comes from the comparison of the SHA-256 digest with a value from *another* source:

1. the site or the source repository of the developer, if it publishes the digest;
2. the version already installed: `adb shell dumpsys package NAME` prints the digest in the line `signatures=`;
3. the index of a repository that you trust, such as F-Droid;
4. another mirror, as a last resort: two mirrors may have copied the same bad file.

Do it once. After the first installation, Android refuses any other certificate. The example `04-apk` reads the signing block without the SDK and shows what is really signed.

### The verification of developers by Google {#sec-roms-verification}

[Chapter 3](#sec-eco-verification) introduces this program. It changes the life of all the stores of this section, so here is its exact state at the end of 2026 [@roms-verif-distributors; @roms-verif-faq]:

| Date | Step |
|:-------------------------|:-----------------------------------------------------------------------|
| September 30, 2026 | In force in Brazil, Indonesia, Singapore, and Thailand, for seven stores: Google Play, Galaxy Store, Honor, Oppo, Xiaomi, Transsion, Vivo |
| January 2027 | Start in the rest of the world, with the same stores |
| March 2027 | All the other stores and sources of installation |

: The calendar of the developer verification {#tbl-roms-verif}

The rule applies to *certified* devices with Android 8 or later, and Google Play services enforce it. The package name and the certificate must be registered by a developer whose identity Google has verified. For other applications, three ways stay open: `adb install`; the "advanced flow", in which the user enables the developer options, restarts, waits one day, and confirms; and the stores managed by a company. A free account without identity papers allows up to 50 devices. F-Droid and other projects oppose the program, because an author must give an identity to Google to be installed easily on most phones in the world [@roms-keepopen].

A second program changes the installation itself. Since December 1, 2026, on Android 17 QPR2 and in some regions, a [registered app store]{.idx} installs applications without the confirmation of each one, and updates them in the background. The store pays a yearly fee, sends its complete catalog to Google for analysis, and from June 2027 must pass a security certification [@roms-ras]. In AOSP, this is the role `android.app.role.REGISTERED_APP_STORE`, with the permission `INSTALL_PACKAGES_AS_REGISTERED_APP_STORE`.

None of this is active on a device built from AOSP. The mechanism is there, but no verifier is configured. You can try it, because the shell can impose a result:

```console
$ adb shell pm get-developer-verification-service-provider
No verification service provider specified.
$ adb shell pm set-developer-verification-result org.example.journal 3 2
$ adb shell pm install -r /data/local/tmp/j53b.apk
Failure [INSTALL_FAILED_VERIFICATION_FAILURE: Verifier rejected the installation]
$ adb shell pm install -r /data/local/tmp/j53b.apk
Success
```

The imposed result is used once, so the second installation succeeds. A manufacturer who wants a real check writes this service ([chapter 3](#sec-eco-verification)).

### Your own repository {#sec-roms-own}

A manufacturer does not need a public store. A closed product needs a place that serves a few applications, and a client that has the right to install them. Three designs are common:

- **Put them in the image**, and update them with the system. This is the simplest, and often enough ([chapter 38](#ch-customizing)).
- **Write a small manager**, a privileged application that reads a signed list and calls `PackageInstaller`. The example `31b-appmanager` is one ([chapter](#ch-system-apps)).
- **Serve an F-Droid repository**, a set of static files behind any web server, and install an F-Droid client. You get versions, signatures, several devices, and a known format, without writing a server.

The third design takes ten minutes. The tool is `fdroidserver`, a package of Debian and of PyPI:

```sh
mkdir apps && cd apps
fdroid init                         # creates config.yml, keystore.p12, and repo/
cp ~/journal.apk repo/
fdroid update --create-metadata     # reads the APK files, writes and signs the index
rsync -a repo/ server:/srv/www/fdroid/repo/
```

Two files matter in the result. [`entry.json`]{.idx key="F-Droid!index"} is short and signed (in `entry.jar`). It contains the hash of `index-v2.json`, which describes the applications:

```json
{"timestamp": 1798132604000, "version": 20002,
 "index": {"name": "/index-v2.json", "sha256": "6d10ad1a...27f4", "size": 1085,
           "numPackages": 1},
 "diffs": {}}
```

The client downloads `entry.jar`, checks its signature with the fingerprint that it received with the address of the repository, and then checks the hash of the index, and the hash of each APK. Therefore the web server does not need to be trusted: it can be any mirror. The index of F-Droid itself is 79 MB, so `diffs` lists small files that contain only the changes since the previous versions.

::: warning
Two keys now protect your devices: the key of the repository, in `keystore.p12`, and the key of each application. Keep both outside the web server, with a backup. If you lose the first, each device must add the repository again, with the new fingerprint. If you lose the second, no update is possible. Also, `fdroid init` writes the name of the build machine in the certificate of the repository, which is public: give a neutral name with `--repo-keyalias`, and look at the result with `keytool -list -v`.
:::

::: exercises
1. Download the list of the server and the manifest with the example `53b-repos`. How many repositories of `platform/hardware` are not in the manifest? Choose one, and find the date of its last commit with gitiles.
2. Run `./repos.py compare` on the manifests `android17-release` and `android17-qpr2-release`. How many repositories were added and removed in six months? Which directory changed the most?
3. Choose a phone that you own. Find its kernel source at the manufacturer, its LineageOS device tree, and its line in `muppets.xml`. Is each of the three for the same Android version?
4. In the file `proprietary-files.txt` of this phone, count the files by first directory. Which HALs have no source code?
5. A ROM for a phone of 2019 announces "December 2026 security patches". Which command shows what is missing, and what is the risk for a user who opens only trusted applications?
6. Take one application from F-Droid and from another source. Compare the certificates with `apksigner`. Are they the same? What does this say about the build?
7. Create a repository with `fdroid init` and one APK. Change one byte of the APK, then of `index-v2.json`. Which check fails in each case, and why can the attacker not repair it?
8. Your company wants to sell a payment terminal based on a phone SoC. A developer proposes to use the files of TheMuppets, "because they work". Write the answer in five lines.
:::

## Going further {#sec-roms-further}

The wiki of LineageOS is the best practical guide on device trees and extraction, whatever the distribution [@roms-los-blobs]. The page of GrapheneOS on its build describes a complete chain, from the signed tag to the signed update [@roms-graphene-build]. The documentation of F-Droid explains the format of the index, the signatures, and the server [@roms-fdroid-api]. To follow the calendar of the verification program, read the official page for distributors and its dates, not the summaries of the press [@roms-verif-distributors].
