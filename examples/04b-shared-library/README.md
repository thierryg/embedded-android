# 04b-shared-library: one Java library, shared in every way

A library of one class (`library/`), with a second part that has a resource and native code (`ui/`), and
applications that use it. The source of the applications is the same; only the way to find the library changes. Each
one answers to `adb shell content call` and says from which file and which class loader its classes come.

| Application | Way | File that contains the class |
|---|---|---|
| `app-jar` | the JAR is copied into the DEX | the application |
| `app-aar` | the AAR is merged: resources, native code, R8 rules | the application |
| `app-uses`, `app-optional`, `app-fallback` | `<uses-library>` | `/system/framework/org.example.greeting.jar` |
| `app-static` | `<uses-static-library>` | another package, `greeting-library-N.apk` |
| `app-service` | AIDL | another process, `greeting-service-N.apk` |
| `app-dynamic` | `DexClassLoader` | a file written by the application |

    make                # build.sh: every format with the tool that Gradle or Soong would call
    make check-first    # what an ordinary device allows: 26 tests, one minute
    make check          # the same, then the library in /system, on a second virtual device
    ./publish.sh        # writes a Maven repository, bin/repository: POM, module metadata, checksums
    ./check-gradle.sh   # lets Gradle resolve it (downloads 140 MB)
    ./check-aosp.sh     # analyzes aosp/Android.bp with the real Soong, compiled from its sources

`check-aosp.sh` needs what `../07-androidbp/check/run.sh --fetch` downloads. It prints the modules that
`java_sdk_library` creates, the files installed, the XML declaration, and the class loader context of the
client. The rest of Android is replaced by empty modules: nothing is compiled.
