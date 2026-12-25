// greeting_test.go - analyze Android.bp with the real Soong, without a tree of Android
//
// check-aosp.sh adds this file to the package "java" of Soong with the option -overlay of go: the
// test fixtures of this package replace the rest of Android by empty modules. The report has the
// modules that Soong created, the installed files, and the class loader context of the application.
package java

import (
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"testing"

	"android/soong/android"
	"android/soong/cc"
	"android/soong/etc"
)

// TestGreeting prints one line per module: type, name, installed files.
func TestGreeting(t *testing.T) {
	fs := android.MockFS{"bin/greeting-1.jar": nil, "bin/greeting-ui-1.aar": nil}
	filepath.Walk(os.Getenv("GREETING"), func(path string, info os.FileInfo, err error) error {
		skip := strings.Contains(path, "/bin/") || strings.Contains(path, "/aosp/")
		if err == nil && !info.IsDir() && !skip {
			name, _ := filepath.Rel(os.Getenv("GREETING"), path)
			fs[name], _ = os.ReadFile(path)
		}
		return err
	})
	bp, _ := os.ReadFile(os.Getenv("GREETING") + "/aosp/Android.bp")
	result := android.GroupFixturePreparers(
		prepareForJavaTest,
		cc.PrepareForTestWithCcDefaultModules,
		PrepareForTestWithJavaSdkLibraryFiles,
		FixtureWithLastReleaseApis("org.example.greeting"),
		etc.PrepareForTestWithPrebuiltEtc,
		fs.AddToFixture(),
	).RunTestWithBp(t, string(bp)+`
		java_library { name: "androidx.window.extensions", srcs: ["a.java"], installable: true,
			sdk_version: "current" }`)
	ctx := result.TestContext
	lines := map[string]bool{}
	ctx.VisitAllModules(func(m android.Module) {
		name := ctx.ModuleName(m)
		ours := strings.Contains(strings.ToLower(name), "greeting") || strings.Contains(name, "example")
		if !ours || strings.HasPrefix(name, "sdk_") {
			return
		}
		kind := ctx.ModuleType(m)
		if i := strings.LastIndex(kind, "."); i >= 0 {
			kind = kind[i+1:]
		}
		kind, _, _ = strings.Cut(kind, "__")
		switch strings.TrimSuffix(kind, "Factory") {
		case "filegroup", "genrule", "autogen_runtime_resource_overlay": // from the fixtures
			return
		}
		line := fmt.Sprintf("%-24s %-50s", kind, name)
		info, _ := android.OtherModuleProvider(ctx.OtherModuleProviderAdaptor(), m,
			android.CommonModuleInfoProvider)
		if info != nil && info.InstallFiles != nil {
			for _, file := range info.InstallFiles.InstallFiles {
				_, path, found := strings.Cut(file.String(), "/target/product/test_device/")
				if found && !strings.Contains(path, "dex") {
					line += " " + path
				}
			}
		}
		lines[strings.TrimRight(line, " ")] = true
	})
	report := []string{}
	for line := range lines {
		report = append(report, line)
	}
	client := result.ModuleForTests(t, "GreetingClient", "android_common").Module().(*AndroidApp)
	for sdk, contexts := range client.dexpreopter.classLoaderContexts {
		for _, c := range contexts {
			line := fmt.Sprintf("GreetingClient, SDK %-8v %-32s optional=%-5v %s", sdk, c.Name, c.Optional, c.Device)
			report = append(report, line)
		}
	}
	sort.Strings(report)
	xml := result.ModuleForTests(t, "org.example.greeting.xml", "android_common").Output("org.example.greeting.xml")
	_, text, _ := strings.Cut(android.ContentFromFileRuleForTests(t, ctx, xml), "-->\n")
	report = append(report, text)
	os.WriteFile(os.Getenv("REPORT"), []byte(strings.Join(report, "\n")+"\n"), 0o644)
}
