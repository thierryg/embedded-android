---
title: Android.bp
subtitle: modules for Soong
version: Android 17, December 2026
number: 6
size: 7.9
---

## Language

| Element | Meaning |
|---|---|
| `type { name: "x", srcs: ["a.c"] }` | a module: type, then properties |
| `"text"`, `12`, `true`, `["a", "b"]`, `{ a: 1 }` | string, integer, Boolean, list, map |
| `// text`, `/* text */` | comments |
| `flags = ["-Wall"]` | variable, for this file and the subdirectories |
| `flags + ["-O2"]` | join lists, strings, maps |
| `"src/**/*.java"` | glob; `exclude_srcs` removes |
| `":name"`, `":name{.tag}"` | output of a module, where a path is expected |
| `"//path/to:name"` | module of a directory, of a namespace |
| `defaults: ["x_defaults"]` | lists are joined; the module wins for simple values |

## At the top of a project

```
package {
    default_applicable_licenses: ["opal_license"],
    default_visibility: [":__subpackages__"],
}
license {
    name: "opal_license",
    license_kinds: ["SPDX-license-identifier-Apache-2.0"],
    license_text: ["LICENSE"],
}
```

| Element | Meaning |
|---|---|
| `soong_namespace { imports: [] }` | own names; `PRODUCT_SOONG_NAMESPACES` in the product |
| `visibility: ["//visibility:public"]` | `private`; `"//a/b:__pkg__"`; `":__subpackages__"` |

## Partition

| Property | Meaning |
|---|---|
| (none) | `/system` |
| `system_ext_specific: true` | `/system_ext` |
| `product_specific: true` | `/product` |
| `vendor: true`, `soc_specific: true` | `/vendor` |
| `device_specific: true` | `/odm` |
| `recovery: true`, `ramdisk: true` | recovery; first stage |
| `vendor_available: true` | a variant for each side; also `product_`, `recovery_`, `host_supported` |
| `relative_install_path: "opal"` | subdirectory |
| `installable: false` | only used by other modules |

## C and C++

```
cc_binary {
    name: "opald",
    vendor: true,
    srcs: ["*.cpp"],
    shared_libs: ["libbase", "libbinder_ndk", "liblog",
                  "org.example.opal-V1-ndk"],
    init_rc: ["opald.rc"],
    vintf_fragment_modules: ["opald.xml"],
    cflags: ["-Wall", "-Werror"],
}
```

| Property | Meaning |
|---|---|
| `cc_library`, `_shared`, `_static`, `_headers` | libraries; `cc_binary`, `cc_test`, `cc_fuzz` |
| `shared_libs`, `static_libs` | dependencies; `whole_static_libs`, `runtime_libs` |
| `header_libs`, `export_include_dirs` | headers used; offered to users |
| `generated_headers`, `generated_sources` | from a `cc_genrule` |
| `cflags`, `cppflags`, `ldflags` | options; `cpp_std: "c++23"` |
| `required: ["other"]` | install it too; no link |
| `stubs: { symbol_file: "x.map.txt" }` | stable ABI for other partitions |
| `llndk: { symbol_file: }` | library of the system for the vendor |
| `sdk_version`, `min_sdk_version`, `stl` | NDK code: `"current"`, `"29"`, `"c++_static"` |
| `apex_available: ["com.x"]` | may be packed in this APEX; `"//apex_available:platform"` |
| `sanitize: { address: true }` | also `hwaddress`, `integer_overflow`, `cfi`, `fuzzer` |
| `lto: { thin: true }`, `strip: { none: true }` | link; keep symbols on the device |
| `tidy: true` | clang-tidy |

## Rust

| Type or property | Meaning |
|---|---|
| `rust_binary { srcs: ["main.rs"] }` | also `rust_library`, `rust_test`, `rust_fuzz` |
| `crate_name: "opal"` | the module is called `libopal` |
| `rustlibs`, `proc_macros` | crates; `shared_libs`: C libraries |
| `rust_ffi_shared`, `rust_bindgen` | Rust for C; C headers for Rust |

## Java, Kotlin, applications

```
android_app {
    name: "OpalPanel",
    srcs: ["src/**/*.kt"],
    resource_dirs: ["res"],
    static_libs: ["androidx.core_core-ktx"],
    sdk_version: "system_current",
    certificate: "platform",
    privileged: true,
    system_ext_specific: true,
    privapp_allowlist: ":privapp-permissions-opal",
}
```

| Property | Meaning |
|---|---|
| `java_library`, `android_library` | `.jar`; with resources |
| `java_sdk_library` | library declared to applications, with its stubs |
| `java_binary { wrapper: "x.sh" }` | command started by `app_process` |
| `android_app_import { apk: "x.apk" }` | existing APK; `presigned: true` |
| `java_import { jars: [] }`, `android_library_import` | existing `.jar`, `.aar` |
| `static_libs`, `libs` | copied in; expected on the device |
| `sdk_version: "current"` | public API; `system_current`, `module_current`, `core_platform` |
| `platform_apis: true` | hidden API; instead of `sdk_version` |
| `aidl: { local_include_dirs: [] }` | `.aidl` files in `srcs` |
| `optimize: { proguard_flags_files: [] }` | R8 |
| `dex_preopt: { enabled: false }` | no compilation in the image |
| `overrides: ["Launcher3"]` | do not install these |
| `runtime_resource_overlay` | RRO: `resource_dirs`, `certificate` |

## Files and packages

| Type | Meaning |
|---|---|
| `prebuilt_etc { src: "x.conf" }` | `/etc`; also `prebuilt_firmware`, `_font`, `_usr_share` |
| `sh_binary { src: "x.sh" }` | script; also `sh_test` |
| `cc_prebuilt_library_shared` | with `arch: { arm64: { srcs: ["x.so"] } }`; also `cc_prebuilt_binary` |
| `prebuilt_kernel_modules` | `.ko` files |
| `phony { required: [] }` | a name for a group |
| `filegroup { srcs: [] }` | files offered to other directories |
| `aidl_interface` | `stability: "vintf"`, `backend: { ndk, java, rust, cpp }`, `versions_with_info` |
| `apex`, `apex_key`, `android_app_certificate` | `binaries`, `native_shared_libs`, `prebuilts`, `key` |
| `aconfig_declarations` | flags; `cc_`, `java_`, `rust_aconfig_library` |

```
genrule {
    name: "opal-table",
    tools: ["opalgen"],
    srcs: ["table.json"],
    out: ["table.h"],
    cmd: "$(location opalgen) $(in) > $(out)",
}
```

## Depending on the target

| Element | Meaning |
|---|---|
| `arch: { arm64: {}, x86_64: {} }` | also `multilib: { lib64: {} }` |
| `target: { android: {}, host: {}, vendor: {} }` | by system, by image |
| `product_variables: { debuggable: {} }` | older form, still used |
| `compile_multilib: "64"` | `32`, `both`, `first` |

```
srcs: ["core.cpp"] + select(
    soong_config_variable("opal", "bus"), {
        "spi": ["spi.cpp"],
        "i2c": ["i2c.cpp"],
        default: ["none.cpp"],
    }),
```

| Element | Meaning |
|---|---|
| `$(call soong_config_set,opal,bus,spi)` | in the makefile of the product |
| `select(release_flag("RELEASE_X"), {})` | also `arch()`, `os()`, `product_variable()` |

## Tools

| Command | Meaning |
|---|---|
| `bpfmt -w .` | standard layout; `-d` shows the differences, `-s` sorts lists |
| `bpmodify -w -m X -property shared_libs -a Y F.bp` | add to a list |
| `androidmk Android.mk > Android.bp` | convert, then `bpfix`, then correct by hand |
| `m nothing` | analyze without building |
| `m soong_docs` | reference of your tree |

## Messages

| Message | Meaning |
|---|---|
| `depends on undefined module` | wrong name, missing project, or namespace |
| `missing variant` | add `vendor_available`, `host_supported`... to the dependency |
| `not visible to this module` | change `visibility` of the dependency |
| `requires ... that doesn't list the APEX` | add `apex_available` |
| `unrecognized property` | other type, or removed: `m soong_docs` |
