# 04d-flutter: a Flutter application without the Flutter tool

`cross.apk` is a complete Flutter 3.50.4 application, in release mode. `build.sh` does what
`flutter build apk --release` does, one visible step after the other: Dart to kernel
(`frontend_server`), kernel to machine code (`gen_snapshot`), Java and R8, `aapt2`, `zipalign`,
`apksigner`. `fetch.sh` takes only the parts that these steps need from the servers of the project:
90 MB on disk instead of an SDK of more than 1 GB. `zipget.sh` extracts one file of a remote zip
archive with range requests.

    make            fetch the parts (once), compile, sign
    make check      install, look at it from the system, press its button, uninstall
    make measure    compare with the same screen in views and in a WebView (3 minutes)

The application calls Java through a platform channel, and C through `dart:ffi`:

    cross: channel 60.5 us, ffi 15.9 ns

`make measure`, on a virtual device without GPU and on a loaded machine:

    screen     rounds   displayed (ms)    complete (ms)   PSS MB   APK KB
    views           8        504 / 574        504 / 574       25       12
    web             8        491 / 699        563 / 812      144       12
    flutter         8       824 / 1020       824 / 1020       78    15768

Each time is "best / median". These values move by half from one series to the next, and the order of the
first two lines changes with them. Only the last place of Flutter and the sizes are stable. A round
during which another application takes the screen is not counted. Repeat on your own device.

| File | Content |
|:--|:--|
| `lib/main.dart` | the application: widgets, state, channel, ffi |
| `src/` | `MainActivity.java`, the Android end of the channel |
| `baseline/` | the reference screens: `ViewsActivity`, `WebActivity` |
| `fetch.sh`, `SHA256SUMS`, `zipget.sh` | downloads with fixed versions and checksums |
| `build.sh`, `measure.sh`, `test.sh` | build, comparison, test |

Limits: x86-64 only (the virtual device), no image, no font, no plugin. For a real project, use the
Flutter SDK, which also manages the packages, the resources, and the debug mode.
