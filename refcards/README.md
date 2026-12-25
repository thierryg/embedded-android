# Reference cards

One sheet for each tool: A4 landscape, three columns, one page. Print them, or keep them next to the
terminal. They describe Android 17 QPR2 (December 2026). The book explains the same subjects in detail.

| Card | Subject | Chapter of the book |
|---|---|---|
| [adb.pdf](adb.pdf) | adb: talk to a device that runs Android or the recovery | adb and fastboot |
| [fastboot.pdf](fastboot.pdf) | fastboot: write images, from the bootloader or from fastbootd | adb and fastboot |
| [logs.pdf](logs.pdf) | logcat and logs: read, filter, and write the logs of the system | adb and fastboot |
| [shell.pdf](shell.pdf) | device shell: am, pm, cmd, dumpsys, wm, settings, svc, input | adb and fastboot |
| [build.pdf](build.pdf) | Source and build: repo, envsetup, lunch, m, Soong, flags | The source code; The build system |
| [androidbp.pdf](androidbp.pdf) | Android.bp: modules for Soong | The build system |
| [images.pdf](images.pdf) | Images and signing: avbtool, mkbootimg, lpdump, simg2img, apksigner, aapt2, zipalign, deapexer | Boot images; Signing; Updates |
| [init.pdf](init.pdf) | init.rc and properties: scripts of init, services, system properties | init |
| [selinux.pdf](selinux.pdf) | SELinux: read a denial, write a rule, test it | SELinux |
| [binder.pdf](binder.pdf) | Binder and AIDL: service, dumpsys, lshal, aidl, VINTF | Binder and AIDL; HAL |
| [tracing.pdf](tracing.pdf) | Performance and memory: Perfetto, atrace, simpleperf, heap and memory tools | Performance |
| [native.pdf](native.pdf) | Native code and crashes: NDK, lldb, ndk-stack, debuggerd, sanitizers | The native environment; Debugging |
| [sdk.pdf](sdk.pdf) | SDK tools and emulator: sdkmanager, avdmanager, emulator, apkanalyzer, Gradle | SDK, NDK and modules |
| [cuttlefish.pdf](cuttlefish.pdf) | Cuttlefish and GSI: the reference virtual device; a generic system on your device | The virtual device; Running the system |
| [testing.pdf](testing.pdf) | Tests: atest, CTS, VTS, GoogleTest, instrumentation | Tests and compatibility |
| [bootmodes.pdf](bootmodes.pdf) | Boot modes and rescue: ways to start, keys, what to do when a device does not start | The boot sequence; Recovery |

[all-refcards.pdf](all-refcards.pdf) contains all the cards.

## Conventions

- `CAPITALS` or an obvious example such as `opal`: replace it with your value.
- `[x]`: optional.
- (root): the command needs a `userdebug` or `eng` build, and `adb root` or `su root` before it.
- A line that begins with `-` is an option of the command above it, or of the command in the title.

## Build

```
make refcards                                   # in the root of the project: all the cards
python3 scripts/build_refcards.py adb init      # two cards
bash scripts/build_refcards.sh adb init         # the same, in bash
```

`make deps` installs what is necessary: Pandoc, LuaLaTeX, the fonts TeX Gyre Heros and DejaVu Sans
Mono, and `pdfunite` (poppler-utils).

## Change a card, or add one

A card is a Markdown file with a header (`title`, `subtitle`, `version`, `number`, `size` of the text in
points) and only five kinds of content: `##` titles, tables with two columns, code blocks, paragraphs, and
block quotes for warnings. `card.lua` converts them, `card.tex` is the page. The build stops when a card has
more than two pages, a line that is too wide, or an entry without an explanation.

License: Creative Commons BY-SA 4.0.
