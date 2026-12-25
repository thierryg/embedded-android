// opal_test.go - analyze the modules of ../aosp with the true Soong, without a tree
//
// This file is compiled inside the package of aidl_interface (system/tools/aidl/build) by the
// option -overlay of go, because the test fixtures of this package define what an AIDL interface
// needs. run.sh does it. The analysis is complete: types, properties, visibility, dependencies,
// variants, build actions. The rest of Android is replaced by empty modules.
package aidl

import (
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"testing"

	"android/soong/aconfig/codegen"
	"android/soong/android"
	"android/soong/apex"
	"android/soong/etc"
	"android/soong/python"
	"android/soong/sh"
)

// The modules of the platform that opal uses, reduced to what the analysis asks for.
const platform = `
	package { default_visibility: ["//visibility:public"] }
	java_defaults { name: "aidl-java-module-defaults" }
	cc_defaults { name: "aidl-cpp-module-defaults" }
	rust_defaults { name: "aidl-rust-module-defaults" }
	cc_defaults { name: "platform", vendor_available: true, host_supported: true,
		recovery_available: true }
	cc_library { name: "liblog", defaults: ["platform"], no_libcrt: true, nocrt: true,
		system_shared_libs: [] }
	cc_library { name: "libbase", defaults: ["platform"] }
	cc_library { name: "libutils", defaults: ["platform"] }
	cc_library { name: "libcutils", defaults: ["platform"] }
	cc_library { name: "libbinder", defaults: ["platform"] }
	cc_library { name: "libbinder_ndk", defaults: ["platform"], stubs: { versions: ["29"] } }
	cc_library { name: "libaconfig_storage_read_api_cc", defaults: ["platform"] }
	cc_library_static { name: "aidl-analyzer-main", defaults: ["platform"] }
	ndk_library { name: "libbinder_ndk", symbol_file: "a.map.txt", first_version: "29" }
	rust_defaults { name: "crate", srcs: [""], host_supported: true, vendor_available: true,
		recovery_available: true }
	rust_library { name: "libstd", crate_name: "std", srcs: [""], no_stdlibs: true, sysroot: true,
		vendor_available: true }
	rust_library { name: "libtest", crate_name: "test", srcs: [""], no_stdlibs: true, sysroot: true,
		vendor_available: true }
	rust_prebuilt_library { name: "libstd.linux-x86", crate_name: "std", sysroot: true,
		host_supported: true, rlib: { srcs: ["a.rlib"] }, dylib: { srcs: ["a.so"] } }
	rust_library { name: "libbinder_rs", crate_name: "binder", defaults: ["crate"] }
	rust_library { name: "libstatic_assertions", crate_name: "static_assertions", defaults: ["crate"] }
	rust_library { name: "libzerocopy", crate_name: "zerocopy", defaults: ["crate"] }
	rust_proc_macro { name: "libasync_trait", crate_name: "async_trait", srcs: [""], no_stdlibs: true }
`

// Keys and prebuilts that the modules name, and that the example does not contain.
var binaries = []string{
	"a.rlib", "a.so",
	"vendor/example/opal/apex/org.example.opal.hal.avbpubkey",
	"vendor/example/opal/apex/org.example.opal.hal.pem",
	"vendor/example/opal/app/OpalPartnerApp.apk",
	"vendor/example/opal/app/opal.pk8",
	"vendor/example/opal/app/opal.x509.pem",
	"vendor/example/opal/native/prebuilt/arm64/libopal_calibration.so",
	"vendor/example/opal/native/prebuilt/x86_64/libopal_calibration.so",
}

// readTree returns the files under dir as a mock file system: it needs no other file.
func readTree(t *testing.T, dir string) android.MockFS {
	fs := android.MockFS{}
	err := filepath.Walk(dir, func(path string, info os.FileInfo, err error) error {
		if err != nil || info.IsDir() {
			return err
		}
		data, err := os.ReadFile(path)
		name, _ := filepath.Rel(dir, path)
		if filepath.Base(name) != "Android.mk" {
			fs[name] = data
		}
		return err
	})
	if err != nil {
		t.Fatal(err)
	}
	return fs
}

// TestOpal analyzes the tree and prints, for each module, its type, variants, and outputs.
func TestOpal(t *testing.T) {
	fs := readTree(t, os.Getenv("OPAL_TREE"))
	for _, binary := range binaries {
		fs[binary] = nil
	}
	result := android.GroupFixturePreparers(
		_testAidl(t, "",
			android.FixtureOverrideTextFile("Android.bp", platform),
			android.PrepareForTestWithLicenses,
			android.PrepareForTestWithLicenseDefaultModules,
			android.PrepareForTestWithVisibility,
			android.PrepareForTestVintfFragmentModules,
			etc.PrepareForTestWithPrebuiltEtc,
			sh.PrepareForTestWithShBuildComponents,
			python.PrepareForTestWithPythonBuildComponents,
			python.PrepareForTestWithPythonMocks,
			android.PrepareForTestWithHostTools("py3-launcher-autorun"),
			codegen.PrepareForTestWithAconfigBuildComponents,
			apex.PrepareForTestWithApexBuildComponents,
			fs.AddToFixture()),
	).RunTest(t)

	// One line per module type and installed file
	ctx := result.TestContext
	out := os.Getenv("OPAL_REPORT")
	lines := map[string]bool{}
	ctx.VisitAllModules(func(m android.Module) {
		if !strings.Contains(ctx.ModuleDir(m), "/example/opal") {
			return
		}
		kind := ctx.ModuleType(m)
		if strings.Contains(kind, "__") || strings.Contains(kind, ".go_") {
			kind = "(created by another module)"
		}
		name := fmt.Sprintf("%-27s %-28s", kind, ctx.ModuleName(m))
		lines[name+" -"] = true
		info, _ := android.OtherModuleProvider(ctx.OtherModuleProviderAdaptor(), m,
			android.CommonModuleInfoProvider)
		if info == nil || info.InstallFiles == nil {
			return
		}
		for _, file := range info.InstallFiles.InstallFiles {
			_, path, found := strings.Cut(file.String(), "/target/product/test_device/")
			if found {
				lines[name+" "+path] = true
				delete(lines, name+" -")
			}
		}
	})
	report := []string{}
	for line := range lines {
		report = append(report, line)
	}
	sort.Strings(report)
	if err := os.WriteFile(out, []byte(strings.Join(report, "\n")+"\n"), 0644); err != nil {
		t.Fatal(err)
	}
}
