# 10c-sdk: an SDK with your own API

The build system turns the API of the platform into `android.jar` with metalava. This example runs
the same tool, outside of the tree, on a library of our own and on two hidden classes.

| File | Role |
|:-----|:-----|
| `fetch-metalava.sh`, `metalava.lock` | fetch metalava from Maven, 109 MB, with fixed SHA-256 |
| `src/lib/` | the library `org.example.opal`, with one `@hide` method |
| `api/current.txt`, `api/released-2.txt` | its interface now, and in the last release |
| `api/hidden.txt` | signatures of hidden classes of the platform, written by hand |
| `mksdk.sh` | API check, stubs, `opal-stubs.jar`, extended `android-opal.jar` |
| `mkaddon.sh` | an add-on of the SDK with its repository index, which `sdkmanager` installs |
| `src/client/` | a program that compiles only against the extended SDK |
| `sdkindex.py`, `sdkindex.sh` | list the repository of the Android SDK: version, license, size, URL |
| `public.sh` | ask the public servers: projects, tags, one file, CI builds, Maven, GKI kernels |
| `aosp/` | the same library as a `java_sdk_library` (not compiled here) |

    make && make check
    ./sdkindex.sh --urls 'platforms;android-37'
    ./sdkindex.sh --channel 3 '^(emulator|platform-tools|ndk;3)'
    ./public.sh maven androidx.core:core

Expected result: `19 passed` (16 without a network). The installation of the add-on is tested only if the command-line tools
of the SDK are in `$AA_WORK/tools/cmdline-tools`; the example does not download them, because they
are under the license of the SDK.

`sdkindex` reads the public index and downloads nothing else. Read and accept the license yourself
before you fetch a package from the addresses that it prints.
