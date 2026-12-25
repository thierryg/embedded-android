# 07-androidbp: a small project described for Soong

`aosp/vendor/example/opal` is a project as it would be in a tree of AOSP: a daemon, its AIDL interface,
libraries in C++, Rust, and Java, an application, an overlay, configuration files, an APEX, feature
flags, and an old `Android.mk` with its conversion.

| Directory | Module types |
|---|---|
| `native/` | `cc_defaults`, `cc_library`, `cc_binary`, `vintf_fragment`, `cc_test`, `cc_prebuilt_library_shared` |
| `aidl/` | `aidl_interface`, with version 1 frozen in `aidl_api/` |
| `rust/` | `rust_library`, `rust_binary`, `rust_test` |
| `java/` | `java_library`, `java_sdk_library` |
| `app/`, `overlay/` | `android_app`, `override_android_app`, `android_app_import`, `runtime_resource_overlay` |
| `etc/` | `prebuilt_etc`, `sh_binary`, `filegroup`, `genrule`, `python_binary_host` |
| `apex/` | `apex`, `apex_key` |
| `flags/` | `aconfig_declarations`, `cc_aconfig_library`, `select()` |
| `legacy/` | `Android.mk`, and the `Android.bp` made from it |

**These modules were not built in a complete tree.** What was checked:

    check/run.sh --fetch    # once: sources of Soong, Go, bpfmt (300 MB in $AA_WORK)
    check/run.sh            # the analysis: each module and the files that it installs
    check/run.sh androidmk aosp/vendor/example/opal/legacy/Android.mk
    make check

`check/run.sh` compiles the Go code of Soong for Android 17 QPR2 and gives it these files, with empty
modules in place of the rest of the platform (`check/opal_test.go`). Types, properties, visibility,
dependencies, and variants are therefore verified by the build system itself; a mistake gives the same
message as in the tree. The C++ sources are checked with the compiler of the NDK, and the interface with
`aidl`. The keys, the partner APK, and the calibration library are named but not included.

The first run compiles Soong in about 40 seconds, the next ones take 2 seconds. No Android device is
needed. Tested: 15 checks passed.

To use the project in a tree, copy `aosp/vendor/example` into `vendor/`, create the keys, and add the
wanted modules to `PRODUCT_PACKAGES` (see `../08-products`).
