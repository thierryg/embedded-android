# The Git Repositories of AOSP {#app-repos}

This appendix lists the repositories of `android.googlesource.com` in December 2026. The server has 3169 public repositories. The manifest of the branch `android-latest-release` (Android 17 QPR2) uses 1089 of them. The first section lists these 1089 projects by directory of the source tree. The second section lists the other 2080 repositories by position on the server. [Chapter 66](#ch-roms) explains which ones are alive, and [chapter 9](#ch-source) explains the manifest.

The script `examples/53b-repos/repos.py` wrote both lists. These commands write them again from the server:

```sh
./repos.py fetch server server.txt
./repos.py fetch platform/manifest:android-latest-release manifest.xml
./repos.py appendix manifest.xml server.txt template.md groups.txt > 92-aosp-repositories.md
```

## The projects of the manifest {#sec-repos-manifest}

A name is the path in the source tree, without its first directory. The repository on the server is `platform/PATH`, or `PATH` for `device/`, `kernel/`, and `trusty/`. When the rule does not apply, the name on the server follows in parentheses. For example, the project `build/make` is the repository `platform/build`:

```sh
git clone -b android-latest-release https://android.googlesource.com/platform/build
```

**At the first level: 10.** The runtime (`art`, `libcore`, `libnativehelper`; `dalvik` holds what remains of the first virtual machine), the C library (`bionic`), the compatibility tests (`cts`), and the SDK and platform development files.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

art, bionic, cts, dalvik, development, libcore, libnativehelper, pdk, platform_testing, sdk

```{=latex}
\par\endgroup\medskip
```

**`bootable/`: 4.** Recovery, the generic bootloader library, and the prebuilt ramdisk parts.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

deprecated-ota, libbootloader, prebuilts, recovery

```{=latex}
\par\endgroup\medskip
```

**`build/`: 5.** The build system: Soong, Blueprint, the product configuration (`make`), and the release flags (`release`).

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

blueprint, make (platform/build), pesto, release, soong

```{=latex}
\par\endgroup\medskip
```

**`developers/`: 2.** The samples shipped with the SDK and the scripts that build them.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

build, samples/android

```{=latex}
\par\endgroup\medskip
```

**`device/`: 26.** Board configurations: Cuttlefish and the emulator, generic targets, reference boards, and Android TV devices.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

amlogic/yukawa, amlogic/yukawa-kernel, common, generic/arm64, generic/armv7-a-neon, generic/art, generic/car, generic/common, generic/goldfish, generic/trusty, generic/x86, generic/x86_64, google/atv, google/common/etm, google/contexthub, google/cuttlefish, google/cuttlefish_prebuilts, google/cuttlefish_vmm, google/sdv, google/sdv_display_safety, google_car, linaro/dragonboard, linaro/dragonboard-kernel, linaro/hikey, linaro/hikey-kernel, sample

```{=latex}
\par\endgroup\medskip
```

**`external/`: 549.** Projects that exist outside Android, with an `Android.bp` file and local patches. This is half of the manifest.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

AFLplusplus, FP16, FXdiv, Little-CMS, MPAndroidChart, OpenCL-CLHPP, OpenCL-CTS, OpenCL-Headers, OpenCL-ICD-Loader, OpenCSD, SPIRV-Headers, SPIRV-Tools, TestParameterInjector, XMP-Toolkit-SDK, XNNPACK, aac, abseil-cpp, accessibility-test-framework, accompanist, acpica, android-browser-helper, android-key-attestation, android_onboarding, androidplot, angle, animal-sniffer, anonymous-counting-tokens, antlr, apache-commons-bcel, apache-commons-compress, apache-commons-exec, apache-commons-io, apache-commons-lang, apache-commons-math, apache-harmony, apache-http, apache-velocity-engine, apache-xml, arm-neon-tests, arm-optimized-routines, arm-trusted-firmware, auto, avb, aws-crt-java, aws-eventstream-java, aws-sdk-java-v2, bazelbuild-remote-apis, bc, bcc, blktrace, boringssl, bouncycastle, bpftool, brotli, bsdiff, bzip2, cairo, caliper, capstone, cblas, cbor-java, chromium-trace, chromium-webview, chromiumos-config, clang, cldr, clpeak, clspv, clvk, cn-cbor, combo-breaker, compiler-rt, connectedappssdk, conscrypt, coreboot, cpu_features, cpuinfo, cronet, crosvm, curl, dagger2, deqp, deqp-deps/SPIRV-Headers, deqp-deps/SPIRV-Tools, deqp-deps/amber, deqp-deps/glslang, dexmaker, dlmalloc, dng_sdk, dnsmasq, doclava, dokka, double-conversion, downloader, drm_hwcomposer, dtc, dynamic_depth, e2fsprogs, easymock, eigen, elfutils, emboss, emma, epson-inkjet-printer-escpr, erofs-utils, error_prone, escapevelocity, ethtool, exfatprogs, exoplayer, expat, f2fs-tools, failsafe, fastrpc, fdlibm, fec, federated-compute, ff-a-acs, fft2d, fhir/spec/r4, fio, firebase-messaging, flac, flashrom, flatbuffers, fmtlib, fonttools, freetype, fsck_msdos, fsverity-utils, gemmlowp, geojson-jackson, geonames, gf-fonts, gflags, giflib, glide, glslang, gmmlib, go-cmp, golang-protobuf, google-auth-library-java, google-benchmark, google-breakpad, google-cloud-java, google-fruit, google-highway, google-java-format, google-smali, googleapis, googletest, gptfdisk, grpc-grpc, grpc-grpc-java, gsc-utils, gson, gturri-aXMLRPC, gturri-jISO8601, guava, guice, gwp_asan, hafnium, hamcrest, harfbuzz_ng, hplip, hyphenation-patterns, iamf_tools, icing, icu, igt-gpu-tools, image_io, impress-prebuilts, ims, intel-linux-microcode-data-files, intel-pmt-metadata, iperf3, iproute2, iptables, iputils, iw, jackson-annotations, jackson-core, jackson-databind, jacoco, jakarta.inject, jarjar, java-diff-utils, javaparser, javapoet, javasqlite, javassist, jazzer-api, jcommander, jctools, jemalloc_new, jetpack-camera-app, jimfs, jipp, jline, jmustache, jsilver, jsmn, json-schema-validator, jsoncpp, jsoup, jspecify, jsr305, jsr330, junit, junit-params, jxmpp, kernel-headers, keyattestation, kmod, kotlin-compose-compiler, kotlin.metadata, kotlinc, kotlinpoet, kotlinx.atomicfu, kotlinx.coroutines, kotlinx.metadata, kotlinx.serialization, ksoap2, ksp, ktfmt, leakcanary2, leveldb, lfi/disarm, lfi/fadec, lfi/lfi-bind, lfi/lfi-runtime, lfi/lfi-verifier, lfi/rlbox, lfi/rlbox-lfi, libaom, libavc, libbackup, libbpf, libbrillo, libburnia/libburn, libburnia/libisoburn, libburnia/libisofs, libcamera, libcap, libcap-ng, libchrome, libchrome-gestures, libconfig, libcups, libcupsfilters, libcxx, libcxxabi, libdav1d, libdisplay-info, libdivsufsort, libdrm, libese, libevent, libexif, libffi, libfuse, libgav1, libgsm, libhevc, libjpeg-turbo, libjxl, libkmsxx, liblc3, libldac, libmnl, libmonet, libmpeg2, libnetfilter_conntrack, libnfnetlink, libnl, libogg, libopenapv, libopus, libpalmrejection, libpcap, libpciaccess, libphonenumber, libpng, libppd, libprotobuf-mutator, libsrtp2, libtextclassifier, libtraceevent, libtracefs, libudev-zero, libultrahdr, liburing, libusb, libutf, libva, libva-utils, libvpx, libwebm, libwebsockets, libxaac, libxkbcommon, libxml2, libyaml, libyuv, licenseclassifier, linux-firmware, linux-kselftest, llvm, llvm-libc, lottie, ltp, lua, lz4, lzma, marisa-trie, mbedtls, mesa3d, mime-support, minidns, minigbm, minijail, mksh, ml_dtypes, mobile-data-download, mobly-bundled-snippets, mobly-snippet-lib, mockftpserver, mockito, mockito-kotlin, mockwebserver, modp_b64, moshi, mp4parser, mpdecimal, ms-tpm-20-ref, mtools, musl, nanohttpd, nanopb-c, naver-fonts, neon_2_sse, neven, newfs_msdos, nist-pkits, nist-sip, nos/host/generic, noto-fonts, nullaway, oauth, obex, objenesis, oboe, obstack, oj-libjdwp, okhttp, okio, one-true-awk, open-dice, opencensus-java, opencl-kernel-profiler, opencl/llvm-project, opentelemetry-java, opentelemetry-semconv, openthread, openwrt-prebuilts, openxr-sdk, opus-experimental, ot-br-posix, ow2-asm, owasp/java-encoder, owasp/sanitizer, pandora/mmi2grpc, parameter-framework, pciutils, pcollections, pcre, pdfium, perfetto, perfmark, pffft, piex, pigweed, pixman, ply, pogreb, private-join-and-compute, protobuf, pthreadpool, puffin, python/absl-py, python/apitools, python/asn1crypto, python/bumble, python/cachetools, python/cpplint, python/cpython3, python/dateutil, python/enum34, python/fdt, python/google-api-python-client, python/google-auth-library-python, python/httplib2, python/ipaddress, python/jinja, python/mako, python/markupsafe, python/mobly, python/mypy, python/mypy-extensions, python/oauth2client, python/parse_type, python/pathspec, python/pexpect, python/pillow, python/portpicker, python/ptyprocess, python/pyasn1, python/pyasn1-modules, python/pyee, python/pyfakefs, python/pyserial, python/python-api-core, python/pyyaml, python/rsa, python/six, python/snippet-uiautomator, python/timeout-decorator, python/typing, python/typing_extensions, python/uritemplates, python/watchdog, qdl, qpdf, rappor, regex-re2, replicaisland, rmi4utils, rnnoise, robolectric, roboto-flex-fonts, roboto-fonts, roboto-mono, rootdev, rust/android-crates-io, rust/autocxx, rust/beto-rust, rust/crabbyavif, rust/crates/openssl, rust/crates/v4l2r, rust/cros-libva, rust/cxx, rust/ninja-to-soong, rust/pica, rust/rutabaga_gfx, ruy, s2-geometry-library-java, sandboxed-api, scapy, scrypt, scudo, sdk-platform-java, sdv/vsomeip, seccomp-tests, selenium, selinux, setfilters, setupcompat, setupdesign, sg3_utils, shaderc/spirv-headers, shflags, skia, sl4a, slf4j, smack, snakeyaml, sonic, sonivox, spdx-tools, speex, sqlite, squashfs-tools, starlark-go, stg, strace, stressapptest, subsampling-scale-image-view, swiftshader, tagsoup, tcpdump, tensorflow, testng, tflite-support, threetenbp, timezone-boundary-builder, tink, tink-java, tinyalsa, tinyalsa_new, tinycompress, tinyxml2, toolchain-utils, toybox, tpm2-tss, trace-cmd, tremolo, trusty/arm-trusted-firmware (trusty/external/trusted-firmware-a), trusty/bootloader (trusty/external/trusty), trusty/headers (trusty/external/headers), trusty/lk (trusty/lk/common), trusty/musl (trusty/external/musl), truth, turbine, ublksrv, unicode, usb-ids, uwb, v4l-utils, v4l2_codec2, vboot_reference, virtio-media, vixl, vkoverhead, vogar, volley, vulkan-headers, vulkan-profiles, vulkan-shader-profiler, vulkan-utility-libraries, vulkan-validation-layers, walt, wayland, wayland-protocols, webp, webrtc, wireless-regdb, wmediumd, wpa_supplicant_8, wuffs-mirror-release-c, wycheproof, xmp_toolkit, xz-embedded, xz-java, yapf, zlib, zopfli, zstd, zucchini, zxing

```{=latex}
\par\endgroup\medskip
```

**`frameworks/`: 36.** The Java framework and its native services (`base`, `native`, `av`), the HAL interfaces of the framework, and the support libraries.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

av, base, compile/libbcc, compile/mclinker, compile/slang, ex, hardware/interfaces, layoutlib, libs/binary_translation, libs/gsma_services, libs/modules-utils, libs/native_bridge_support, libs/service_entitlement, libs/systemui, minikin, multidex, native, opt/bitmap, opt/calendar, opt/car/services, opt/car/setupwizard, opt/chips, opt/colorpicker, opt/localepicker, opt/net/ims, opt/net/voip, opt/net/wifi, opt/photoviewer, opt/setupwizard, opt/telephony, opt/timezonepicker, opt/tv/tvsystem, opt/vcard, proto_logging, rs, wilhelm

```{=latex}
\par\endgroup\medskip
```

**`hardware/`: 27.** HAL interfaces (`interfaces`) and the HAL implementations that Google or the vendors publish.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

broadcom/libbt, broadcom/wlan, google/apf, google/av, google/camera, google/gfxstream, google/interfaces, interfaces, invensense, libhardware, libhardware_legacy, nxp/keymint, nxp/nfc, nxp/nxp_mcu_loader, nxp/secure_element, nxp/uwb, nxp/weaver, qcom/wlan, ril, samsung/nfc, sdv/interfaces, st/nfc, st/secure_element, st/secure_element2, synaptics/wlan, telink/atv/refDesignRcu, ti/am57x

```{=latex}
\par\endgroup\medskip
```

**`kernel/`: 25.** Kernel configurations, kernel tests, and prebuilt GKI kernels. The kernel source is not in this manifest.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

configs, prebuilts/6.1/arm64, prebuilts/6.1/x86_64 (kernel/prebuilts/6.1/x86-64), prebuilts/6.12/arm64, prebuilts/6.12/x86_64 (kernel/prebuilts/6.12/x86-64), prebuilts/6.18/arm64, prebuilts/6.18/x86_64 (kernel/prebuilts/6.18/x86-64), prebuilts/6.6/arm64, prebuilts/6.6/x86_64 (kernel/prebuilts/6.6/x86-64), prebuilts/common-modules/trusty/6.12/arm64, prebuilts/common-modules/trusty/6.18/arm64, prebuilts/common-modules/trusty/6.6/arm64, prebuilts/common-modules/virtual-device/6.1/arm64, prebuilts/common-modules/virtual-device/6.1/x86-64, prebuilts/common-modules/virtual-device/6.12/arm64, prebuilts/common-modules/virtual-device/6.12/x86-64, prebuilts/common-modules/virtual-device/6.18/arm64, prebuilts/common-modules/virtual-device/6.18/x86-64, prebuilts/common-modules/virtual-device/6.6/arm64, prebuilts/common-modules/virtual-device/6.6/x86-64, prebuilts/common-modules/virtual-device/mainline/arm64, prebuilts/common-modules/virtual-device/mainline/x86-64, prebuilts/mainline/arm64, prebuilts/mainline/x86_64 (kernel/prebuilts/mainline/x86-64), tests

```{=latex}
\par\endgroup\medskip
```

**`packages/`: 163.** Applications, Mainline modules, content providers, and system services written in Java or Kotlin.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

apps/AvatarPicker, apps/BasicSmsReceiver, apps/Browser2, apps/Calendar, apps/Camera2, apps/Car/CalendarPrebuilt, apps/Car/Cluster, apps/Car/DataSubscriptionReference, apps/Car/DebuggingRestrictionController, apps/Car/DialerPrebuilt, apps/Car/DriverUIPrebuilt, apps/Car/LatinIME, apps/Car/Launcher, apps/Car/LinkViewer, apps/Car/LocalMediaPlayer, apps/Car/MediaPrebuilt, apps/Car/MessengerPrebuilt, apps/Car/Notification, apps/Car/Provision, apps/Car/RadioPrebuilt, apps/Car/References, apps/Car/RotaryController, apps/Car/RotaryImePrebuilt, apps/Car/Settings, apps/Car/SettingsIntelligence, apps/Car/SystemUI, apps/Car/SystemUpdater, apps/Car/Templates, apps/Car/TemplatesPrebuilt, apps/Car/VoiceControl, apps/Car/systemlibs, apps/CarrierConfig, apps/CellBroadcastReceiver, apps/CertInstaller, apps/Contacts, apps/ContactsPicker, apps/DeskClock, apps/DevCamera, apps/DeviceDiagnostics, apps/Dialer, apps/DocumentsUI, apps/EmergencyInfo, apps/EyeDropper, apps/Gallery, apps/Gallery2, apps/HTMLViewer, apps/ImsServiceEntitlement, apps/KeyChain, apps/Launcher3, apps/Login, apps/ManagedProvisioning, apps/Messaging, apps/Multiuser, apps/Music, apps/MusicFX, apps/OnDeviceAppPrediction, apps/PersonalContext, apps/PhoneCommon, apps/PrivateSpace, apps/Protips, apps/Provision, apps/QuickAccessWallet, apps/QuickSearchBox, apps/SafetyRegulatoryInfo, apps/SampleLocationAttribution, apps/SecureElement, apps/Settings, apps/SettingsIntelligence, apps/SpareParts, apps/Stk, apps/StorageManager, apps/SystemUIAuxiliary, apps/SystemUIGo, apps/TV, apps/Tag, apps/Test/connectivity, apps/ThemePicker, apps/Traceur, apps/TvFeedbackConsent, apps/TvSettings, apps/TvSystemUI, apps/UniversalMediaPlayer, apps/VirtualGamepad, apps/WallpaperPicker2, inputmethods/LatinIME, inputmethods/LeanbackIME, modules/AdServices, modules/AppSearch, modules/ArtPrebuilt, modules/Bluetooth, modules/CaptivePortalLogin, modules/CellBroadcastService, modules/ConfigInfrastructure, modules/Connectivity, modules/CrashRecovery, modules/DeviceLock, modules/DnsResolver, modules/ExtServices, modules/Files, modules/GenericBootstrappingArchitecture, modules/GeoTZ, modules/Gki, modules/Graphics, modules/HealthFitness, modules/IPsec, modules/ImsMedia, modules/ImsStack, modules/IntentResolver, modules/Media, modules/ModuleMetadata, modules/NetworkStack, modules/NeuralNetworks, modules/Nfc, modules/NpuManager, modules/OnDevicePersonalization, modules/Permission, modules/Profiling, modules/RemoteKeyProvisioning, modules/RuntimeI18n, modules/Scheduling, modules/SdkExtensions, modules/StatsD, modules/Telecom, modules/Telephony, modules/ThreadNetwork, modules/UprobeStats, modules/Uwb, modules/Virtualization, modules/WebApp, modules/WebViewBootstrap, modules/Wifi, modules/adb, modules/common, modules/desktop/Serviceability, modules/vndk, providers/BlockedNumberProvider, providers/BookmarkProvider, providers/CalendarProvider, providers/CallLogProvider, providers/ContactsKeysProvider, providers/ContactsProvider, providers/DownloadProvider, providers/MediaProvider, providers/PartnerBookmarksProvider, providers/TelephonyProvider, providers/TvProvider, providers/UserDictionaryProvider, screensavers/Basic, screensavers/PhotoTable, services/AlternativeNetworkAccess, services/BuiltInPrintService, services/Car, services/CrossDeviceSync, services/DeviceAsWebcam, services/DroidfoodAttestationFixer, services/Iwlan, services/Mms, services/Mtp, services/QualifiedNetworksService, services/Telecomm, services/Telephony, services/display_safety, wallpapers/LivePicker

```{=latex}
\par\endgroup\medskip
```

**`prebuilts/`: 79.** Compilers, SDK versions, module binaries, and tools that are used without being rebuilt.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

abi-dumps/ndk, abi-dumps/platform, abi-dumps/vndk, android-emulator, asuite, bazel/common, build-tools, bundletool, checkcolor, checkstyle, cipd, clang-tools, clang/host/darwin-x86, clang/host/linux-arm64, clang/host/linux-x86, cmake/linux-x86, cmdline-tools, devtools, gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8, gcc/linux-x86/host/x86_64-w64-mingw32-4.8, go/darwin-x86, go/linux-arm64, go/linux-x86, gradle-plugin, jdk/jdk21, jdk/jdk25, jdk/jdk8, ktlint, manifest-merger, maven_repo/bumptech, metalava, misc, module_sdk/AdServices, module_sdk/AppSearch, module_sdk/Bluetooth, module_sdk/ConfigInfrastructure, module_sdk/Connectivity, module_sdk/CrashRecovery, module_sdk/DeviceLock, module_sdk/Files, module_sdk/Graphics, module_sdk/HealthFitness, module_sdk/IPsec, module_sdk/Media, module_sdk/MediaProvider, module_sdk/Nfc, module_sdk/NpuManager, module_sdk/OnDevicePersonalization, module_sdk/Permission, module_sdk/Profiling, module_sdk/RemoteKeyProvisioning, module_sdk/Scheduling, module_sdk/SdkExtensions, module_sdk/StatsD, module_sdk/Telephony, module_sdk/UprobeStats, module_sdk/Uwb, module_sdk/WebApp, module_sdk/WebViewBootstrap, module_sdk/Wifi, module_sdk/art, module_sdk/conscrypt, ndk, qemu-kernel, r8, remoteexecution-client, runtime, rust, rust-toolchain/darwin, rust-toolchain/linux-arm64, rust-toolchain/linux-musl-x86, rust-toolchain/linux-x86, sdk, siso, tools, vndk/v31, vndk/v32, vndk/v33, vndk/v34

```{=latex}
\par\endgroup\medskip
```

**`system/`: 88.** The native base of the system: init, adb, vold, SELinux policy, OTA, Keystore interfaces, and logging.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

acpi/bert_collector, apex, authgraph, bpf, bpfprogs, ca-certificates, chre, connectivity/wificond, core, dmesgd, extras, fs/casefolding_remover, fs/fs_mgr, gatekeeper, gsid, hardware/interfaces, hwservicemanager, incremental_delivery, keymaster, keymint, lfi, libartpalette, libbase, libcppbor, libfmq, libhidl, libhwbinder, libprocinfo, librustutils, libskuconfig, libsysprop, libueventd-rs, libufdt, liburingutils, libvintf, libziparchive, linkerconfig, logging, media, memory/amemdiff, memory/guardian, memory/libdmabufheap, memory/libion, memory/libmeminfo, memory/libmemtrack, memory/libmemunreachable, memory/libwrapfd, memory/lmkd, memory/mmd, netd, nvram, secretkeeper, secure_element, security, see/authmgr, sepolicy, server_configurable_flags, software_defined_vehicle/automotive_services, software_defined_vehicle/common, software_defined_vehicle/health_monitor, software_defined_vehicle/lifecycle_management, software_defined_vehicle/middleware, software_defined_vehicle/orchestration, software_defined_vehicle/platform, software_defined_vehicle/samples, software_defined_vehicle/sdv_gateway, software_defined_vehicle/service_bundles_registry, software_defined_vehicle/some_ip, software_defined_vehicle/telemetry, software_defined_vehicle/tools, software_defined_vehicle/update_manager, software_defined_vehicle/vpm, software_defined_vehicle/vsidl, teeui, testing/gtest_extras, timezone, tools/aidl, tools/hidl, tools/mkbootimg, tools/sysprop, tools/xsdc, unwinding, update_engine, usb, usb_info_tools, vold, weaver, zygote

```{=latex}
\par\endgroup\medskip
```

**`test/`: 15.** Compatibility test suites and test harnesses.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

app_compat/csuite, catbox, cts-root, dittosuite, mlts/benchmark, mlts/models, robolectric-extensions, suite_harness, vts, vts-testcase/hal, vts-testcase/kernel, vts-testcase/nbu, vts-testcase/performance, vts-testcase/security, vts-testcase/vndk

```{=latex}
\par\endgroup\medskip
```

**`toolchain/`: 1.** Profiles for profile-guided optimization. The compiler sources are not in this manifest.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

pgo-profiles

```{=latex}
\par\endgroup\medskip
```

**`tools/`: 37.** Tools for the development computer: tests, API signatures, repository hooks, simulated radios.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

aadevtools, acloud, apifinder, apksig, apkzlib, asuite, carrier_settings, content_addressed_storage/prebuilts, currysrc, deviceinfra/prebuilts, dexter, doc_generation, external/fat32lib, external_updater, libpts, lint_checks, loganalysis, mainline, metalava, ndkports, netsim, platform-compat, repohooks, rootcanal, rr_prebuilt, security, strictdeps, test/connectivity, test/desktop/mobly, test/mobly_extensions, test/mobly_snippets, test/openhst, tradefederation/contrib, tradefederation/core (platform/tools/tradefederation), tradefederation/prebuilts, treble, trebuchet

```{=latex}
\par\endgroup\medskip
```

**`trusty/`: 22.** The Trusty TEE: the kernel, its libraries, and its applications.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

device/arm/generic-arm64, device/arm/vexpress-a15, device/common, device/desktop, device/nxp/imx7d, device/x86/generic-x86_64, hardware/nxp (trusty/lk/nxp), host/common, kernel (trusty/lk/trusty), user/app/authmgr (trusty/app/authmgr), user/app/avb (trusty/app/avb), user/app/cast-auth (trusty/app/cast-auth), user/app/confirmationui (trusty/app/confirmationui), user/app/gatekeeper (trusty/app/gatekeeper), user/app/keymaster (trusty/app/keymaster), user/app/keymint (trusty/app/keymint), user/app/sample (trusty/app/sample), user/app/secretkeeper (trusty/app/secretkeeper), user/app/storage (trusty/app/storage), user/base (trusty/lib), user/desktop, vendor/google/aosp

```{=latex}
\par\endgroup\medskip
```


## The other repositories of the server {#sec-repos-server}

These repositories are not in the platform manifest. Other manifests use some of them: the kernel, Android Studio, AndroidX, the NDK, the emulator, and Trusty. Most of the others are history: old devices, old versions of prebuilt files, and external projects that the platform no longer needs. A name in this list says nothing about its state. Look at the date of the last commit of the branch that you need.

**`kernel/common/`: 1.** The Android Common Kernel, with one branch per KMI.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

kernel/common

```{=latex}
\par\endgroup\medskip
```

**`kernel/common-modules/`: 5.** Modules that are built outside the common kernel tree.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

binder, trusty, virtio-msg, virtual-device, wonder

```{=latex}
\par\endgroup\medskip
```

**`kernel/devices/`: 19.** Kernel configurations and device trees of the Pixel phones and watches.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

google/akita, google/bluejay, google/caimito, google/comet, google/common, google/eos, google/felix, google/gs101, google/gs201, google/lynx, google/p11, google/pantah, google/raviole, google/seluna, google/shusky, google/tangorpro, google/tegu, google/zuma, google/zumapro

```{=latex}
\par\endgroup\medskip
```

**`kernel/google-modules/`: 69.** Drivers of the Tensor SoCs used in Pixel phones.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

amplifiers, aoc, aoc-ipc, bluetooth/broadcom, bluetooth/qcom, bluetooth/synaptics, bms, display, display/common, display/panels/caimito, display/panels/tegu, display/samsung, display/watch/mcu-offload, edgetpu, edgetpu/abrolhos, edgetpu/janeiro, edgetpu/rio, fingerprint/fpc, fingerprint/goodix, fingerprint/qcom/qfs4008, gps/broadcom/bcm47765, gpu, gxp/gs201, gxp/zuma, hdcp/samsung, i3c/exynos, lwis, misc, nanohub, nfc, perf, power/mitigation, power/reset, radio/samsung/s5300, radio/samsung/s5400, raviole-device, rotary-encoders, sensors/hall_sensor, soc/gs, soc/msm, sound/mcu, sound/mcu_mic_codec, touch/common, touch/common_wearable, touch/focaltech_touch, touch/fts_touch, touch/goodix_touch, touch/himax_touch, touch/novatek_touch, touch/parade_touch, touch/sec_touch, touch/synaptics_touch, trusty, typec, uwb, uwb-diags, uwb/qorvo/dw3000, uwb/qorvo/qm35, video/gchips, wlan/bcmdhd/bcm43752, wlan/bcmdhd/bcm4383, wlan/bcmdhd/bcm4389, wlan/bcmdhd/bcm4390, wlan/bcmdhd/bcm4398, wlan/qcom/wcn6740/cnss2, wlan/qcom/wcn6740/wlan, wlan/syna/dhd43752p, wlan/syna/dhd4381, wlan/wlan_ptracker

```{=latex}
\par\endgroup\medskip
```

**`kernel/msm-modules/`: 19.** Drivers for Qualcomm SoCs: Wi-Fi, touch screen, modem, graphics.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

kernel/msm-modules, bt, data-kernel, datarmnet, datarmnet-ext, fts_touch, fts_touch_s5, graphics, mm, mmrm, modem, qca-wfi-host-cmn, qcacld, sec_touch, securemsm, touch, wlan, wlan-fw-api, wlan-platform

```{=latex}
\par\endgroup\medskip
```

**`kernel/msm-extra/`: 18.** Audio, camera, display, and video drivers for Qualcomm SoCs, with their device trees.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

kernel/msm-extra, audio-devicetree, bt-devicetree, camera-devicetree, camera-kernel, config, data-devicetree, dataipa, devicetree, display-devicetree, display-drivers, drivers, graphics-devicetree, mmrm-devicetree, nfc-devicetree, video-devicetree, video-driver, wlan-devicetree

```{=latex}
\par\endgroup\medskip
```

**`kernel/prebuilts/`: 16.** Prebuilt kernels and tools of older versions.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

4.19/arm64, 5.10/arm64, 5.10/x86-64, 5.15/arm64, 5.15/x86-64, 5.4/arm64, 5.4/x86-64, build-tools, common-modules/virtual-device/4.19/arm64, common-modules/virtual-device/4.19/x86-64, common-modules/virtual-device/5.10/arm64, common-modules/virtual-device/5.10/x86-64, common-modules/virtual-device/5.15/arm64, common-modules/virtual-device/5.15/x86-64, common-modules/virtual-device/5.4/arm64, common-modules/virtual-device/5.4/x86-64

```{=latex}
\par\endgroup\medskip
```

**`kernel/`: 33.** Manifests, build tools, tests, and the kernels of devices that are no longer maintained (for example `msm`, `tegra`, `omap`).

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

agents, amlogic-tv-modules/dhd-driver, amlogic-tv-modules/mali-driver, amlogic-tv-modules/media_modules, amlogic-tv-modules/optee_linuxdriver, amlogic-tv-modules/wifi_rtl8822BS, arcvm-modules/common, arm64, bcm, build, build/bootstrap, common-patches, cuttlefish-modules, exynos, exynos-modules/config, exynos-modules/devicetree, exynos-modules/drivers, goldfish, goldfish-modules, gs, hikey-linaro, hikey-modules, lk, manifest, mediatek, msm, omap, samsung, superproject, tegra, tools/interceptor, x86, x86_64

```{=latex}
\par\endgroup\medskip
```

**`device/google/`: 100.** Board files of the Nexus and Pixel devices, up to the Pixel 9 generation, and of reference devices.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

accessory/adk2012, accessory/adk2012_demo, accessory/arduino, accessory/demokit, akita, akita-kernel, akita-kernels/5.15, akita-kernels/6.1, akita-sepolicy, barbet, barbet-kernel, barbet-sepolicy, bluejay, bluejay-kernel, bluejay-kernels/5.10, bluejay-kernels/6.1, bluejay-sepolicy, bonito, bonito-kernel, bonito-sepolicy, bramble, bramble-kernel, bramble-sepolicy, caimito, caimito-kernels/6.1, caimito-sepolicy, comet, comet-kernels/6.1, comet-sepolicy, coral, coral-kernel, coral-sepolicy, crosshatch, crosshatch-kernel, crosshatch-sepolicy, cuttlefish_common, cuttlefish_kernel, debugcable, dragon, dragon-kernel, felix, felix-kernel, felix-kernels/5.10, felix-kernels/6.1, felix-sepolicy, fuchsia, gs-common, gs101, gs101-sepolicy, gs201, gs201-sepolicy, lynx, lynx-kernel, lynx-kernels/5.10, lynx-kernels/6.1, lynx-sepolicy, marlin, marlin-kernel, muskie, pantah, pantah-kernel, pantah-kernels/5.10, pantah-kernels/6.1, pantah-sepolicy, phantasm, raviole, raviole-kernel, raviole-kernels/5.10, raviole-kernels/6.1, redbull, redbull-kernel, redbull-sepolicy, redfin, redfin-kernel, redfin-sepolicy, shusky, shusky-kernel, shusky-kernels/5.15, shusky-kernels/6.1, shusky-sepolicy, sunfish, sunfish-kernel, sunfish-sepolicy, taimen, tangorpro, tangorpro-kernel, tangorpro-kernels/5.10, tangorpro-kernels/6.1, tangorpro-sepolicy, tegu, tegu-kernels/6.1, tegu-sepolicy, trout, vrservices, wahoo, wahoo-kernel, zuma, zuma-sepolicy, zumapro, zumapro-sepolicy

```{=latex}
\par\endgroup\medskip
```

**`device/`: 73.** Board files of other manufacturers and of older generic targets.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

aaeon/upboard, asus/deb, asus/flo, asus/flo-kernel, asus/fugu, asus/fugu-kernel, asus/grouper, asus/tilapia, casio/koi-uboot, freescale/picoimx, generic/armv7-a, generic/brillo, generic/goldfish-opengl, generic/mini-emulator-arm64, generic/mini-emulator-armv7-a-neon, generic/mini-emulator-mips, generic/mini-emulator-mips64, generic/mini-emulator-x86, generic/mini-emulator-x86_64, generic/mips, generic/mips64, generic/opengl-transport, generic/qemu, generic/uml, generic/vulkan-cereal, htc/common, htc/dream, htc/dream-sapphire, htc/flounder, htc/flounder-kernel, htc/passion, htc/passion-common, htc/sapphire, huawei/angler, huawei/angler-kernel, imagination/creatorci41, intel/edison, intel/minnowboard, lge/bullhead, lge/bullhead-kernel, lge/hammerhead, lge/hammerhead-kernel, lge/mako, lge/mako-kernel, linaro/bootloader/OpenPlatformPkg, linaro/bootloader/arm-trusted-firmware, linaro/bootloader/edk2, linaro/poplar, linaro/poplar-kernel, marvell/abox_edge, mediatek/wembley-sepolicy, moto/common, moto/shamu, moto/shamu-kernel, moto/stingray, moto/wingray, pifoundation/rpi3, qcom/dragonboard, rockchip/kylin, samsung/crespo, samsung/crespo4g, samsung/maguro, samsung/manta, samsung/toro, samsung/toroplus, samsung/torospr, samsung/tuna, samsung_slsi/arndale, sony/lt26, ti/beagle-x15, ti/beagle-x15-kernel, ti/bootloader/uboot, ti/panda

```{=latex}
\par\endgroup\medskip
```

**`trusty/`: 13.** Trusty sources outside the platform manifest.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

trusty, app/nvram, device/nxp/imx6ul, device/nxp/imx8m, external/qemu, external/qemu-keycodemapdb, external/qemu-libslirp, external/qemu-meson, host/aidl, interfaces, manifest, prebuilts/aosp, superproject

```{=latex}
\par\endgroup\medskip
```

**`toolchain/`: 94.** Sources of the compilers: LLVM, Rust, Go, JDK, and the old GCC and binutils.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

android_rust, avr-libc, benchmark, binutils, build, capnproto, cargo-deny, cargo-vet, ccache, clang, clang-tools-extra, cloog, common, compiler-rt, expat, gcc, gcc-12.2.0, gdb, glibc, gmp, gmp-6.2.1, go, gold, isl, jack, jack-server, jdk/build, jdk/jdk11, jdk/jdk17, jdk/jdk21, jdk/jdk25, jdk/jdk9, jdk/jdk9_corba, jdk/jdk9_hotspot, jdk/jdk9_jaxp, jdk/jdk9_jaxws, jdk/jdk9_jdk, jdk/jdk9_langtools, jdk/jdk9_nashorn, jill, libcxx, libcxxabi, lld, llvm, llvm-project, llvm_android, m4, make, manifest, mclinker, mingw, mpc, mpc-1.2.1, mpfr, mpfr-4.1.0, nasm, ndk-kokoro, ndk_chromite_config, openmp_llvm, perl, polly, ppl, prebuilts/ndk-darwin/r21, prebuilts/ndk-darwin/r23, prebuilts/ndk-darwin/r25, prebuilts/ndk-darwin/r27, prebuilts/ndk-darwin/r30, prebuilts/ndk/r13, prebuilts/ndk/r14, prebuilts/ndk/r15, prebuilts/ndk/r16, prebuilts/ndk/r17, prebuilts/ndk/r18, prebuilts/ndk/r19, prebuilts/ndk/r20, prebuilts/ndk/r21, prebuilts/ndk/r23, prebuilts/ndk/r24, prebuilts/ndk/r25, prebuilts/ndk/r26, prebuilts/ndk/r27, prebuilts/ndk/r30, prebuilts/ndk/releases, prebuilts/sysroot/platform/riscv64-linux-android, python, riscv_gnu_toolchain, rr, rustc, sccache, sed, superproject, valgrind, xz, yasm

```{=latex}
\par\endgroup\medskip
```

**`tools/`: 7.** Tools with their own release cycle, first of all `repo`.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

aospstats, fetch_artifact, manifest, plugin-testing, presubmit-automerger/test1, repo, superproject

```{=latex}
\par\endgroup\medskip
```

**`platform/frameworks/`: 33.** AndroidX (`support`) and libraries that left the platform.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

compile/linkloader, compile/llvm-ndk-cc, data, data-binding, janktesthelper, libs/net, media/libvideoeditor, mff, ml, opt/bluetooth, opt/carddav, opt/com.google.android, opt/com.google.android.googlelogin, opt/datetimepicker, opt/emoji, opt/gamedevicets, opt/gamesdk, opt/inputconnectioncommon, opt/inputmethodcommon, opt/mailcommon, opt/mms, opt/net/ethernet, opt/net/ike, opt/net/lowpan, opt/sherpa, opt/widget, policies/base, support, support-golden, testing, uiautomator, volley, webview

```{=latex}
\par\endgroup\medskip
```

**`platform/hardware/bsp/`: 34.** Board support packages of Brillo and Android Things, two discontinued systems for connected devices.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

bootloader/intel/edison-u-boot, bootloader/nxp/uboot-imx, bootloader/rockchip/rk-u-boot, broadcom, freescale, imagination, intel, kernel/common/v4.1, kernel/common/v4.4, kernel/freescale, kernel/freescale/picoimx-3.14, kernel/imagination/v4.1, kernel/intel, kernel/intel/broxton-v4.4, kernel/intel/edison-v3.10, kernel/intel/edison-v4.4, kernel/intel/minnowboard-v3.14, kernel/marvell, kernel/marvell/pxa-v3.14, kernel/mediatek/mt8516-v4.4, kernel/nxp/imx-v4.1, kernel/nxp/imx-v4.9, kernel/qcom, kernel/qcom/qcom-msm-v3.10, kernel/qcom/qcom-msm-v4.9, kernel/qcom/qcom-msm8x09-v3.10, kernel/qcom/qcom-msm8x53-v3.18, kernel/raspberrypi/pi-v4.1, kernel/raspberrypi/pi-v4.4, kernel/rockchip, kernel/rockchip/rk-v4.4, marvell, qcom, rockchip

```{=latex}
\par\endgroup\medskip
```

**`platform/hardware/`: 93.** HAL implementations for older SoCs and for the Pixel phones.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

akm, generic/goldfish, google, google/aemu, google/atv/refDesignRcu/atmosic, google/atv/refDesignRcu/realtek, google/atv/refDesignRcu/telink, google/display/common, google/easel, google/gchips, google/graphics/common, google/graphics/gs101, google/graphics/gs201, google/graphics/zuma, google/graphics/zumapro, google/pixel, google/pixel-sepolicy, google/trusty, intel/audio_media, intel/bootstub, intel/common/bd_prov, intel/common/libmix, intel/common/libstagefrighthw, intel/common/libva, intel/common/libwsbm, intel/common/omx-components, intel/common/utils, intel/common/wrs_omxil_core, intel/img/hwcomposer, intel/img/libdrm, intel/img/psb_headers, intel/img/psb_video, intel/sensors, knowles/athletico/sound_trigger_hal, marvell/bt, mediatek, msm7k, nvidia/audio, nvidia/tegra124, qcom/audio, qcom/bootctrl, qcom/bt, qcom/camera, qcom/data/ipacfg-mgr, qcom/display, qcom/gps, qcom/keymaster, qcom/media, qcom/msm8960, qcom/msm8994, qcom/msm8996, qcom/msm8998, qcom/msm8x09, qcom/msm8x26, qcom/msm8x27, qcom/msm8x74, qcom/msm8x84, qcom/neuralnetworks/hvxservice, qcom/power, qcom/sdm710/data/ipacfg-mgr, qcom/sdm710/display, qcom/sdm710/gps, qcom/sdm710/media, qcom/sdm710/thermal, qcom/sdm710/vr, qcom/sdm845/bt, qcom/sdm845/data/ipacfg-mgr, qcom/sdm845/display, qcom/sdm845/gps, qcom/sdm845/media, qcom/sdm845/thermal, qcom/sdm845/vr, qcom/sensors, qcom/sm7150/display, qcom/sm7150/gps, qcom/sm7150/media, qcom/sm7150/vr, qcom/sm7250/display, qcom/sm7250/gps, qcom/sm7250/media, qcom/sm8150/data/ipacfg-mgr, qcom/sm8150/display, qcom/sm8150/gps, qcom/sm8150/media, qcom/sm8150/thermal, qcom/sm8150/vr, qcom/sm8150p/gps, samsung_slsi/exynos5, ti/omap3, ti/omap4-aah, ti/omap4xxx, ti/wlan, ti/wpan

```{=latex}
\par\endgroup\medskip
```

**`platform/packages/`: 97.** Applications and modules that were removed, renamed, or merged into another repository.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

apps/AccountsAndSyncSettings, apps/AlarmClock, apps/Benchmark, apps/Bluetooth, apps/Browser, apps/Calculator, apps/Camera, apps/Car/BugReport, apps/Car/BugReportPrebuilt, apps/Car/Calendar, apps/Car/CompanionDeviceSupport, apps/Car/Dashcam, apps/Car/Dialer, apps/Car/DriverUI, apps/Car/Hvac, apps/Car/LensPicker, apps/Car/Media, apps/Car/Messenger, apps/Car/MultiDisplay, apps/Car/Overview, apps/Car/Radio, apps/Car/SensitiveAppLock, apps/Car/Stream, apps/Car/UserManagement, apps/Car/externallibs, apps/Car/libs, apps/Car/tests, apps/ContactsCommon, apps/Email, apps/ExactCalculator, apps/Exchange, apps/FMRadio, apps/Gallery3D, apps/GlobalSearch, apps/GoogleSearch, apps/IM, apps/IdentityCredentialSupport, apps/InCallUI, apps/Launcher, apps/Launcher2, apps/LegacyCamera, apps/McLauncher, apps/Mms, apps/Nfc, apps/OneTimeInitializer, apps/PackageInstaller, apps/Phone, apps/RemoteProvisioner, apps/RetailDemo, apps/SmartCardService, apps/SoundRecorder, apps/SpeechRecorder, apps/StudioManager, apps/Sync, apps/Terminal, apps/TimeZoneData, apps/TimeZoneUpdater, apps/UnifiedEmail, apps/Updater, apps/VideoEditor, apps/VoiceDialer, apps/WallpaperPicker, experimental, inputmethods/OpenWnn, inputmethods/PinyinIME, modules/ANGLE, modules/ApiExtensions, modules/BootPrebuilt/5.10/arm64, modules/BootPrebuilt/5.4/arm64, modules/Cronet, modules/Input, modules/MediaSwCodec, modules/NetworkPermissionConfig, modules/PermissionController, modules/SEPolicy, modules/Sharesheet, modules/TestModule, modules/Tethering, providers/ApplicationsProvider, providers/DrmProvider, providers/GoogleContactsProvider, providers/GoogleSubscribedFeedsProvider, providers/ImProvider, providers/ManagementProvider, providers/WebSearchProvider, screensavers/WebView, services/EasService, services/LockAndWipe, services/NetworkRecommendation, wallpapers/Basic, wallpapers/Galaxy4, wallpapers/HoloSpiral, wallpapers/ImageWallpaper, wallpapers/MagicSmoke, wallpapers/MusicVisualization, wallpapers/NoiseField, wallpapers/PhaseBeam

```{=latex}
\par\endgroup\medskip
```

**`platform/system/`: 38.** Native components that were removed or moved to a module.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

adb, ashmemd, attestation, bluetooth, bt, bvb, connectivity/apmanager, connectivity/dhcp_client, connectivity/shill, connectivity/wifilogd, crash_reporter, cros-codecs, desktop/adb-dbc-bridge, desktop/ap, desktop/ec, desktop/fingerprint, desktop/intel-pmt, desktop/security, firewalld, iorap, iot/attestation, iot/mtdutils, iot/tools, keyguard, memory/mm_eventsd, metricsd, nativepower, nfc, peripheralmanager, tools/bpt, tpm, tpm_manager, trunks, ucontainer, weaved, webservd, wifi, wlan/ti

```{=latex}
\par\endgroup\medskip
```

**`platform/tools/`: 44.** Android Studio, the Gradle plugin, the emulator, and other tools for developers.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

adt/eclipse, adt/idea, analytics-library, appbundle, base, bdk, build, buildSrc, camera, cmake-utils, content_addressed_storage/src, dctv-tracedb, dokka-devsite-plugin, emulator, external/bazelbuild-rules-kotlin, external/go/src/github.com/go-gl-legacy/gl, external/go/src/github.com/go-gl/glfw, external/go/src/github.com/golang/protobuf, external/go/src/golang.org/x/net, external/go/src/golang.org/x/tools, external/gradle, google_prebuilts/studio/sdk/remote, gpu, gpu-profiler/idea, gradle, gradle-recipes, idea, lightbuild, motodev, multitest_transport, repohooks-trampoline, studio/cloud, studio/google/appindexing, studio/google/cloud/testing, studio/google/cloud/tools, studio/google/login, studio/google/play, studio/google/samples, studio/google/services, studio/translation, swing-testing, swt, test/graphicsbenchmark, tradefed_cluster

```{=latex}
\par\endgroup\medskip
```

**`platform/test/`: 13.** Test projects outside the platform manifest.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

AfwTestHarness, app_compat/c-suite, framework, graphics, mts, p2pts, sts, vti/alert, vti/dashboard, vti/fuzz_test_serving, vti/test_serving, vts-testcase/fuzz, vts-testcase/hal-trace

```{=latex}
\par\endgroup\medskip
```

**`platform/build/`: 7.** Experiments and tools of the build system, such as Bazel and Kati.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

abfs, bazel, bazel_common_rules, docker, kati, orchestrator, trunk_release

```{=latex}
\par\endgroup\medskip
```

**`platform/external/rust/crates/`: 468.** One repository per Rust crate. Nearly all of them were replaced by the single repository `platform/external/rust/android-crates-io`.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

aarch64-paging, acpi, addr2line, adler, ahash, aho-corasick, aliasable, android_log-sys, android_logger, anes, annotate-snippets, anyhow, arbitrary, arc-swap, argh, argh_derive, argh_shared, arrayvec, ash, asn1-rs, asn1-rs-derive, asn1-rs-impl, async-stream, async-stream-impl, async-task, async-trait, atomic, atomic-polyfill, atty, axum, axum-core, base64, bencher, bincode, bindgen, bindgen-cli, bit_field, bitflags, bitreader, bstr, buddy_system_allocator, bytemuck, bytemuck_derive, byteorder, bytes, bzip2, bzip2-sys, camino, cast, cbindgen, cc, cesu8, cexpr, cfg-if, chrono, ciborium, ciborium-io, ciborium-ll, clang-sys, clap, clap_complete, clap_derive, clap_lex, cobs, codespan-reporting, combine, command-fds, compiler_builtins, config, configparser, const-oid, const_fn, cortex-a, coset, cov-mark, crc32fast, criterion, criterion-plot, critical-section, crossbeam-channel, crossbeam-deque, crossbeam-epoch, crossbeam-queue, crossbeam-utils, csv, csv-core, darling, darling_core, darling_macro, dashmap, data-encoding, debug_tree, der, der-oid-macro, der-parser, der_derive, derive-getters, derive_arbitrary, displaydoc, dlmalloc, document-features, downcast, downcast-rs, drm, drm-ffi, drm-fourcc, either, enum-as-inner, enumn, env_logger, epoll, equivalent, errno, etherparse, fallible-iterator, fallible-streaming-iterator, fastrand, fixedbitset, flagset, flate2, fnv, foreign-types, foreign-types-macros, foreign-types-shared, form_urlencoded, fragile, fs-err, futures, futures-channel, futures-core, futures-executor, futures-io, futures-macro, futures-sink, futures-task, futures-test, futures-util, fxhash, gbm, gdbstub, gdbstub_arch, getopts, getrandom, gimli, glam, glob, googletest, googletest_macro, gpio-cdev, grpcio, grpcio-compiler, grpcio-sys, h2, half, hash32, hashbrown, hashlink, heapless, heck, hermit-abi, hex, hickory-proto, hound, http, http-body, httparse, httpdate, hyper, hyper-timeout, icu_capi, ident_case, idna, indexmap, inflector, ini, inotify, inotify-sys, instant, intrusive-collections, ipnet, itertools, itoa, jni, jni-sys, json5, kernlog, lazy_static, lazycell, libbpf-rs, libbpf-sys, libc, libfuzzer-sys, libloading, libm, libsqlite3-sys, libtest-mimic, libusb1-sys, libz-sys, linked-hash-map, linkme, linkme-impl, litrs, lock_api, log, lru-cache, lz4_flex, macaddr, managed, maplit, matches, matchit, maybe-async, memchr, memmap2, memoffset, merge, merge_derive, miette, miette-derive, mime, minimal-lexical, mio, mls-rs, mls-rs-codec, mls-rs-codec-derive, mls-rs-core, mls-rs-crypto-traits, mls-rs-uniffi, mockall, mockall_derive, moveit, named-lock, nix, no-panic, nom, num-bigint, num-complex, num-derive, num-integer, num-traits, num_cpus, num_enum, num_enum_derive, object, octets, oid-registry, once_cell, oneshot-uniffi, oorandom, openmls, openmls_traits, openssl-macros, os_str_bytes, ouroboros, ouroboros_macro, p9, p9_wire_format_derive, parking_lot, parking_lot_core, paste, paste-impl, pathdiff, pdl-compiler, pdl-runtime, peeking_take_while, percent-encoding, percore, pest, pest_derive, pest_generator, pest_meta, petgraph, pin-project, pin-project-internal, pin-project-lite, pin-utils, pkcs1, pkcs8, pkg-config, plotters, plotters-backend, plotters-svg, poll_token_derive, portable-atomic, postcard, ppv-lite86, predicates, predicates-core, predicates-tree, prettyplease, proc-macro-error, proc-macro-error-attr, proc-macro-hack, proc-macro-nested, proc-macro2, protobuf, protobuf-codegen, protobuf-json-mapping, protobuf-parse, protobuf-support, psci, ptr_meta, ptr_meta_derive, quiche, quickcheck, quote, rand, rand_chacha, rand_core, rand_hc, rand_xorshift, rayon, rayon-core, regex, regex-automata, regex-syntax, remain, remove_dir_all, ring, ron, rusb, rusqlite, rust-stemmers, rustc-demangle, rustc-demangle-capi, rustc-hash, rustc_version, rusticata-macros, rustix, rustversion, ryu, same-file, scopeguard, sec1, semver, serde, serde-xml-rs, serde_cbor, serde_derive, serde_json, serde_spanned, serde_test, serde_yaml, sharded-slab, shared_child, shared_library, shlex, siphasher, slab, smallvec, smccc, smoltcp, socket2, spin, spki, stable_deref_trait, standback, static_assertions, strsim, structopt, structopt-derive, strum, strum_macros, syn, syn-mid, sync_wrapper, synstructure, tempfile, termcolor, terminal-size, termtree, textwrap, thiserror, thiserror-impl, thread_local, threadpool, tikv-jemalloc-sys, tikv-jemallocator, time, time-macros, time-macros-impl, tinyjson, tinytemplate, tinyvec, tinyvec_macros, tinyvec_string, tls_codec, tls_codec_derive, tock-registers, tokio, tokio-io-timeout, tokio-macros, tokio-openssl, tokio-stream, tokio-test, tokio-util, tokio-vsock, toml, toml_datetime, toml_edit, tonic, tower, tower-layer, tower-service, tracing, tracing-attributes, tracing-core, tracing-subscriber, try-lock, tungstenite, twox-hash, ucd-trie, ucs2, uds, uefi, uefi-macros, uefi-raw, uguid, unicode-bidi, unicode-ident, unicode-normalization, unicode-segmentation, unicode-width, unicode-xid, uniffi, uniffi_checksum_derive, uniffi_core, uniffi_macros, uniffi_meta, unsafe-libyaml, untrusted, url, userfaultfd, userfaultfd-sys, utf-8, uuid, version_check, vhost, vhost-device-vsock, vhost-user-backend, virtio-bindings, virtio-drivers, virtio-queue, virtio-vsock, vm-memory, vmm-sys-util, vmm_vhost, vsock, vsprintf, vulkano, walkdir, want, wasi, weak-table, webpki, which, winapi, winnow, x509-cert, x509-parser, xml-rs, yaml-rust, zerocopy, zerocopy-derive, zeroize, zeroize_derive, zip, zune-inflate

```{=latex}
\par\endgroup\medskip
```

**`platform/external/`: 509.** External projects used by other manifests, or no longer used.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

ARMComputeLibrary, AntennaPod/AntennaPod, AntennaPod/AudioPlayer, AntennaPod/afollestad, ComputeLibrary, GhostAWT, ImageMagick, Mako, Microsoft-GSL, Microsoft-unittest-cpp, Reactive-Extensions/RxCpp, SPIRV-Reflect, ThrowTheSwitch-Unity, abi-compliance-checker, abi-dumper, actionbarsherlock, adeb, adhd, adt-infra, aehd, aes, alsa-lib, android-clat, android-cmake, android-kotlin-demo, android-mock, android-nn-driver, android-studio-gradle-test, annotation-tools, ant-glob, apache-apr, apache-apr-util, apache-log4cxx, apache-qp, apple-coreaudiosamples, archive-patcher, arduino, arduino-ide, argp-standalone, armnn, astc-codec, astl, autoconf, automotive-design-compose-protos, autotest, avahi, bart, bazel-contrib-bazel_features, bazel-contrib-rules_devicetree, bazel-contrib-supply-chain, bazel-skylib, bazelbuild-apple_support, bazelbuild-bazel-central-registry, bazelbuild-kotlin-rules, bazelbuild-platforms, bazelbuild-remote-apis-sdks, bazelbuild-rules-proto, bazelbuild-rules_android, bazelbuild-rules_cc, bazelbuild-rules_fuzzing, bazelbuild-rules_go, bazelbuild-rules_java, bazelbuild-rules_license, bazelbuild-rules_pkg, bazelbuild-rules_python, bazelbuild-rules_rust, bazelbuild-rules_shell, bazelbuild-rules_testing, berkeley-softfloat-3, berkeley-testfloat-3, bison, bloaty, bluetooth/bluedroid, bluetooth/bluez, bluetooth/glib, bluetooth/hcidump, bluez, boost, bvb, c-ares, catch2, cef, ceres-solver, checkpolicy, checkstyle, cherry, chromite, chromium, chromium-crossbench, chromium-libpac, chromium-web-tests, chromium_org, chromium_org/sdch/open-vcdiff, chromium_org/testing/gtest, chromium_org/third_party/WebKit, chromium_org/third_party/angle, chromium_org/third_party/angle_dx11, chromium_org/third_party/boringssl/src, chromium_org/third_party/brotli/src, chromium_org/third_party/eyesfree/src/android/java/src/com/googlecode/eyesfree/braille, chromium_org/third_party/freetype, chromium_org/third_party/icu, chromium_org/third_party/leveldatabase/src, chromium_org/third_party/libaddressinput/src, chromium_org/third_party/libjingle/source/talk, chromium_org/third_party/libjpeg_turbo, chromium_org/third_party/libphonenumber/src/phonenumbers, chromium_org/third_party/libphonenumber/src/resources, chromium_org/third_party/libsrtp, chromium_org/third_party/libvpx, chromium_org/third_party/libyuv, chromium_org/third_party/mesa/src, chromium_org/third_party/openmax_dl, chromium_org/third_party/openssl, chromium_org/third_party/opus/src, chromium_org/third_party/ots, chromium_org/third_party/sfntly/cpp/src, chromium_org/third_party/skia, chromium_org/third_party/skia/gyp, chromium_org/third_party/skia/include, chromium_org/third_party/skia/src, chromium_org/third_party/smhasher/src, chromium_org/third_party/usrsctp/usrsctplib, chromium_org/third_party/webrtc, chromium_org/third_party/yasm/source/patched-yasm, chromium_org/tools/grit, chromium_org/tools/gyp, chromium_org/v8, cibu-fonts, clang-tools-extra, clang_35a, clearsilver, cmake, cmockery, codesourcery, collada, compiler-rt_35a, compose-hero-benchmarks/pokedex-compose, compose-hero-benchmarks/pokedex-views, compose-hero-benchmarks/poxedex-compose, crashpad, crcalc, cros/system_api, cros_coreboot, cros_depthcharge, cros_hostap, cros_kernel, cros_linux-firmware, cros_vboot_reference, cryptsetup, dbus, dbus-binding-generator, desugar, devlib, dhcpcd, dhcpcd-6.8.2, donuts, dosfstools, doxygen, drm_gralloc, droiddriver, dropbear, drrickorang, dwarves, eclipse-basebuilder, eclipse-windowbuilder, edid-decode, effcee, egl-registry, eglib, elfcopy, embunit, epid-sdk, esd, executorch, extfuse, eyes-free, faad, fat32lib, fbjni, fff, ffmpeg, flashbench, flex, free-image, fwupd, ganymed-ssh2, gcc-demangle, gdata, genext2fs, gentoo/integration, gentoo/overlays/gentoo, gentoo/portage, gfxstream-protocols, ggml-org/llama.cpp, gmock, go-creachadair-shell, go-creachadair-stringset, go-etree, go-subcommands, golang-glog, golang-groupcache, golang-klauspost-compress, golang-pkg-xattr, golang-x-net, golang-x-oauth2, golang-x-sync, golang-x-sys, golang-x-text, golang-x-tools, google-api-go-client, google-api-services-storage, google-cloud-go, google-diff-match-patch, google-fonts/arbutus-slab, google-fonts/arvo, google-fonts/barlow, google-fonts/big-shoulders-text, google-fonts/carrois-gothic-sc, google-fonts/coming-soon, google-fonts/cutive-mono, google-fonts/dancing-script, google-fonts/fraunces, google-fonts/karla, google-fonts/lato, google-fonts/lustria, google-fonts/rubik, google-fonts/source-sans-pro, google-fonts/zilla-slab, google-styleguide, google-tv-pairing-protocol, google-uuid, googleapis-enterprise-certificate-proxy, googleapis-gax-go, googleapis-go-genproto, googleclient, gradle-perf-android-large, gradle-perf-android-medium, gradle-profiler, grpc-grpc-go, grub, gsoap, gtest, gvdb, harfbuzz, hcidump, honggfuzz, horologist, hsqldb, hyphenation, icu4c, id3lib, ink-stroke-modeler, intel-media-driver, intellij-plugins, iosched, ipsec-tools, jack, jdiff, jemalloc, jenkins-hash, jetbrains/JetBrainsRuntime, jetbrains/intellij-kotlin, jetbrains/intellij-rust, jetbrains/jcef, jetbrains/jdk8u, jetbrains/jdk8u_corba, jetbrains/jdk8u_hotspot, jetbrains/jdk8u_jaxp, jetbrains/jdk8u_jaxws, jetbrains/jdk8u_jdk, jetbrains/jdk8u_jfx, jetbrains/jdk8u_langtools, jetbrains/jdk8u_nashorn, jetbrains/kotlin, jetty, jhead, jmdns, jmonkeyengine, jpeg, jsoup-1p-stubs, kkkev/jj-idea, ktlint, kythe, lame, lcc, libabigail, libc-test, libchromeos, libchromeos-rs, libconstrainedcrypto, libcppbor, libcxx_35a, libcxxabi_35a, libcxxrt, libdaemon, libedit, libepoxy, libgdx, libiio, libiota, liblzf, libmicrohttpd, libmojo, libmtp, libnfc-nci, libnfc-nxp, libnl-headers, liboqs, libppp, libseccomp-helper, libselinux, libsepol, libssh2, libunwind, libunwind_llvm, libusb-compat, libusb_aah, libuv, libvncserver, libvorbis, libvterm, libweave, libxcam, libxslt, linux-tools-perf, lisa, littlemock, lld, lldb, lldb-utils, llvm_35a, lmfit, login-items-ae, lohit-fonts, ltrace, lvm2, lzop, markdown, mdnsresponder, messageformat, mmc-utils, mock, modelcontextprotocol/kotlin-sdk, moltenvk, mp4v2, mpg123, mtpd, n2, nanoprintf, nasm, ncurses, netcat, netperf, nfacct, ninja, nos/host/android, nos/test/system-test-harness, nsjail, okhttp4, open-vcdiff, opencensus-go, opencore, opencv, opencv3, openfst, openmp_llvm, openocd, openscreen, openssh, openssl, openvpn, oprofile, optee/apps, oss-fuzz, pandora/avatar, pandora/bt-test-interfaces, patchelf, perf_data_converter, pigz, ping, ping6, pkg-config, ppp, proguard, protobuf-javalite, protobuf2.5, psimd, pthreads, python, python/Pillow, python/appdirs, python/astroid, python/atomicwrites, python/attrs, python/cffi, python/cpython2, python/cryptography, python/dill, python/ecdsa, python/enum, python/funcsigs, python/future, python/futures, python/gapic-google-cloud-pubsub-v1, python/google-auth, python/google-auth-httplib2, python/google-cloud-core, python/google-cloud-pubsub, python/google-gax, python/googleapis, python/grpc-google-iam-v1, python/grpcio, python/liboqs-python, python/matplotlib, python/mock, python/more-itertools, python/numpy, python/olefile, python/packaging, python/parse, python/pluggy, python/ply, python/proto-google-cloud-pubsub-v1, python/protobuf, python/py, python/pybind11, python/pycparser, python/pyhsslms, python/pylint, python/pyopenssl, python/pyparsing, python/pytest, python/requests, python/scipy, python/setuptools, pytorch, qemu, qemu-android, qemu-pc-bios, qt, qt5, quake, r8, rapidjson, redhat-developer/lsp4ij, renderscript-intrinsics-replacement-toolkit, robolectric-shadows, rules_pkg, rust/virtio-drivers-and-devices, safe-iop, sdl2, sdl2_ttf, sepolicy, sfntly, shaderc/glslang, shaderc/shaderc, shaderc/spirv-tools, sil-fonts, skqp, smali, smaratorg, spirv-llvm, srec, srtp, stardoc, stlport, svox, swig, syslinux, syspatch, syzkaller, tesseract, third-party-review, timezonepicker-support, tinyobjloader, tinyxml, tlsdate, toy, tpm2, trappy, tremor, tz, u-boot, ukey2, universal-tween-engine, usrsctp, utf8proc, v8, valgrind, virglrenderer, vm_tools/p9, volk, vtable-dumper, vulkan-tools, weave-common, webkit, webrtc_legacy, webview_support_interfaces, wpa_supplicant, wpa_supplicant_6, wpantund, x264, xdelta3, xerces-cpp, xmlrpcpp, xmlwriter, yaffs2, zlib-madler

```{=latex}
\par\endgroup\medskip
```

**`platform/prebuilts/`: 228.** Older or separate prebuilt files: SDKs, compilers, Gradle and AndroidX dependencies.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

android-emulator-build/archive, android-emulator-build/common, android-emulator-build/curl, android-emulator-build/mesa, android-emulator-build/mesa-deps, android-emulator-build/protobuf, android-emulator-build/qemu-android-deps, android-emulator-build/qt, android-emulator-build/system-images, androidx/android-cli, androidx/chrome-for-testing, androidx/credentials, androidx/exoplayer, androidx/external, androidx/ink, androidx/internal, androidx/javascript-for-kotlin, androidx/konan, androidx/studio, androidx/traceprocessor, androidx/webgpu, androidx/xr, au-generator, bazel/darwin-x86_64, bazel/linux-arm64, bazel/linux-x86_64, bazel/windows-x86_64, boot-artifacts, build-artifacts, build-artifacts2, build-artifacts3, clack, clang/darwin-x86/3.1, clang/darwin-x86/3.2, clang/darwin-x86/arm/3.3, clang/darwin-x86/host/3.3, clang/darwin-x86/host/3.4, clang/darwin-x86/host/3.5, clang/darwin-x86/host/3.6, clang/darwin-x86/mips/3.3, clang/darwin-x86/sdk/3.5, clang/darwin-x86/x86/3.3, clang/host/darwin-universal, clang/host/windows-x86, clang/host/windows-x86_32, clang/linux-x86/3.1, clang/linux-x86/3.2, clang/linux-x86/arm/3.3, clang/linux-x86/host/3.3, clang/linux-x86/host/3.4, clang/linux-x86/host/3.5, clang/linux-x86/host/3.6, clang/linux-x86/mips/3.3, clang/linux-x86/x86/3.3, cmake/darwin-x86, cmake/linux-arm64, cmake/windows-x86, deqp, dokka-devsite-plugin, eclipse, eclipse-build-deps, eclipse-build-deps-sources, fuchsia_sdk, fullsdk-darwin/build-tools, fullsdk-darwin/build-tools/27.0.3, fullsdk-darwin/build-tools/28.0.2, fullsdk-darwin/build-tools/28.0.3, fullsdk-darwin/build-tools/29.0.0, fullsdk-darwin/build-tools/29.0.3, fullsdk-darwin/build-tools/30.0.2, fullsdk-darwin/build-tools/30.0.3, fullsdk-darwin/build-tools/31.0.0, fullsdk-darwin/build-tools/32.0.0, fullsdk-darwin/build-tools/32.1.0, fullsdk-darwin/cmdline-tools, fullsdk-darwin/platform-tools, fullsdk-darwin/tools, fullsdk-linux/build-tools, fullsdk-linux/build-tools/26.0.1, fullsdk-linux/build-tools/27.0.3, fullsdk-linux/build-tools/28.0.2, fullsdk-linux/build-tools/28.0.3, fullsdk-linux/build-tools/29.0.0, fullsdk-linux/build-tools/29.0.3, fullsdk-linux/build-tools/30.0.2, fullsdk-linux/build-tools/30.0.3, fullsdk-linux/build-tools/31.0.0, fullsdk-linux/build-tools/32.0.0, fullsdk-linux/build-tools/32.1.0, fullsdk-linux/cmdline-tools, fullsdk-linux/platform-tools, fullsdk-linux/tools, fullsdk/build-tools/21-darwin, fullsdk/build-tools/21-linux, fullsdk/build-tools/22-darwin, fullsdk/build-tools/22-linux, fullsdk/build-tools/22-windows, fullsdk/platforms, fullsdk/platforms/android-21, fullsdk/platforms/android-26, fullsdk/platforms/android-28, fullsdk/platforms/android-29, fullsdk/platforms/android-30, fullsdk/platforms/android-31, fullsdk/platforms/android-32, fullsdk/platforms/android-33, fullsdk/platforms/android-TPS, fullsdk/platforms/android-system-29, fullsdk/platforms/android-system-T, fullsdk/sources, fullsdk/sources/android-28, fullsdk/sources/android-29, fullsdk/sources/android-30, fullsdk/sources/android-31, fullsdk/sources/android-32, fullsdk/sources/android-33, fullsdk/sources/android-TPS, gas/linux-x86, gcc/darwin-x86/aarch64/aarch64-linux-android-4.8, gcc/darwin-x86/aarch64/aarch64-linux-android-4.9, gcc/darwin-x86/arm/arm-eabi-4.6, gcc/darwin-x86/arm/arm-eabi-4.7, gcc/darwin-x86/arm/arm-eabi-4.8, gcc/darwin-x86/arm/arm-linux-androideabi-4.6, gcc/darwin-x86/arm/arm-linux-androideabi-4.7, gcc/darwin-x86/arm/arm-linux-androideabi-4.8, gcc/darwin-x86/arm/arm-linux-androideabi-4.9, gcc/darwin-x86/host/headers, gcc/darwin-x86/host/i686-apple-darwin-4.2.1, gcc/darwin-x86/mips/mips64el-linux-android-4.8, gcc/darwin-x86/mips/mips64el-linux-android-4.9, gcc/darwin-x86/mips/mipsel-linux-android-4.4.3, gcc/darwin-x86/mips/mipsel-linux-android-4.6, gcc/darwin-x86/mips/mipsel-linux-android-4.7, gcc/darwin-x86/mips/mipsel-linux-android-4.8, gcc/darwin-x86/x86/i686-android-linux-4.4.3, gcc/darwin-x86/x86/i686-android-linux-4.6, gcc/darwin-x86/x86/i686-linux-android-4.6, gcc/darwin-x86/x86/i686-linux-android-4.7, gcc/darwin-x86/x86/x86_64-linux-android-4.7, gcc/darwin-x86/x86/x86_64-linux-android-4.8, gcc/darwin-x86/x86/x86_64-linux-android-4.9, gcc/linux-x86/aarch64/aarch64-linux-android-4.8, gcc/linux-x86/aarch64/aarch64-linux-android-4.9, gcc/linux-x86/arm/arm-eabi-4.6, gcc/linux-x86/arm/arm-eabi-4.7, gcc/linux-x86/arm/arm-eabi-4.8, gcc/linux-x86/arm/arm-linux-androideabi-4.6, gcc/linux-x86/arm/arm-linux-androideabi-4.7, gcc/linux-x86/arm/arm-linux-androideabi-4.8, gcc/linux-x86/arm/arm-linux-androideabi-4.9, gcc/linux-x86/host/i686-linux-glibc2.7-4.4.3, gcc/linux-x86/host/i686-linux-glibc2.7-4.6, gcc/linux-x86/host/x86_64-linux-glibc2.11-4.6, gcc/linux-x86/host/x86_64-linux-glibc2.11-4.8, gcc/linux-x86/host/x86_64-linux-glibc2.15-4.8, gcc/linux-x86/host/x86_64-linux-glibc2.19-4.9, gcc/linux-x86/host/x86_64-linux-glibc2.7-4.6, gcc/linux-x86/mips/mips64el-linux-android-4.8, gcc/linux-x86/mips/mips64el-linux-android-4.9, gcc/linux-x86/mips/mipsel-linux-android-4.4.3, gcc/linux-x86/mips/mipsel-linux-android-4.6, gcc/linux-x86/mips/mipsel-linux-android-4.7, gcc/linux-x86/mips/mipsel-linux-android-4.8, gcc/linux-x86/x86/i686-android-linux-4.4.3, gcc/linux-x86/x86/i686-android-linux-4.6, gcc/linux-x86/x86/i686-linux-android-4.6, gcc/linux-x86/x86/i686-linux-android-4.7, gcc/linux-x86/x86/x86_64-linux-android-4.7, gcc/linux-x86/x86/x86_64-linux-android-4.8, gcc/linux-x86/x86/x86_64-linux-android-4.9, gdb/darwin-x86, gdb/linux-x86, glibc, go/windows-x86, google-breakpad/darwin-x86, google-breakpad/linux-x86, google-breakpad/windows-x86, jdk/jdk11, jdk/jdk17, jdk/jdk9, libedit/darwin-x86, libedit/linux-x86, libglog/darwin-x86, libglog/linux-x86, libglog/windows-x86, libprotobuf/darwin, libprotobuf/darwin-x86, libprotobuf/linux, libprotobuf/linux-x86, libprotobuf/windows, libprotobuf/windows-x86, libs/libedit, lint, maven_repo/android, maven_repo/google-play-service-client-libraries-3p, mingw, module_sdk/NeuralNetworks, module_sdk/ThreadNetwork, ninja/darwin-x86, ninja/linux-arm64, ninja/linux-x86, ninja/windows-x86, profgen, protobuf, python/darwin-x86, python/darwin-x86/2.7.5, python/linux-arm64, python/linux-x86, python/linux-x86/2.7.5, python/windows-x86, renderscript/host/darwin-x86, renderscript/host/linux-x86, renderscript/host/windows-x86, rust-toolchain/linux-musl-arm64, rust-toolchain/windows-x86, simpleperf, studio/jdk, studio/layoutlib, studio/skiaparser, swig/darwin-x86, swig/linux-x86, swig/windows-x86, trusty/sysroot, vndk/v27, vndk/v28, vndk/v29, vndk/v30

```{=latex}
\par\endgroup\medskip
```

**`platform/`: 28.** Manifests, documentation, and other repositories of the first level.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

abi/cpp, apisurface, bbuildbot_config, bootable/bootloader/legacy, bootable/diskinstaller, brillo, compatibility/cdd, dalvik-snapshot, dalvik2, developers/demos, developers/docs, docs/source.android.com, gdk, libcore-snapshot, libcore2, manifest, media/cts, motodev, ndk, prebuilt, smaratorg, superproject, superproject/main, superproject/main-plus-rust, superproject/main-with-phones, vendor/htc/dream-open, vendor/invensense, vendor/sample

```{=latex}
\par\endgroup\medskip
```

**Other names: 21.** Permission groups of the Gerrit server, and small projects outside the main hierarchy.

```{=latex}
\nopagebreak\begingroup\sffamily\scriptsize\raggedright\hyphenpenalty=10000\exhyphenpenalty=10000
```

Kernel-Projects, Platform-Chromium-Projects, Platform-Packages-Modules-Projects, Platform-Projects, Platform-Unrestricted-Projects, Public-Projects, accessories/manifest, assets/android-studio-ux-assets, brillo/manifest, cts_drno_filter, external/rust/crates/aarch64-cpu, external/rust/crates/autocfg, kkernel/prebuilts/common-modules/virtual-device/mainline/arm64, mirror/manifest, mirror/superproject, pdk_review_filter, product/google/common, product/google/example-ledflasher, superprojects/androidx, tee/optee/ta/keymint, third-party-review

```{=latex}
\par\endgroup\medskip
```

