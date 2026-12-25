# Applications Seen from the System {#ch-apps}

A program of Linux has one entry point, `main()`, and owns its process until it ends. An application of
Android has several entry points and owns nothing: the system creates its process, calls the part that it
needs, and may kill everything a minute later. A platform engineer who does not know these rules
takes for bugs what is the normal behavior: a service that stops, an activity created twice, a
broadcast that nobody receives. This chapter describes applications as the framework sees them, with a small
complete application driven from the shell. How to write a good one is the subject of other books.

## Four kinds of components {#sec-apps-components}

A [component]{.idx key="application!component"} is a class that the system knows by name. There are four kinds.

![The components of an application and their callers](figures/ch04-components.pdf){#fig-apps-components width=92%}

| Component | Represents | Called when | Runs in |
|:--------------------|:--------------------|:------------------------------------------|:------------------------|
| [Activity]{.idx} | One screen | The user opens it, or another activity asks | Main thread |
| [Service]{.idx} | Work without a screen | Started, or bound by a client | Main thread; its Binder calls in Binder threads |
| [Broadcast receiver]{.idx} | A reaction | An event is sent: end of the boot, new power source | Main thread, a few seconds at most |
| [Content provider]{.idx} | A table or files | Another process opens its URI | Binder threads |

: The four components {#tbl-apps-components}

The [manifest]{.idx key="AndroidManifest.xml"} declares them. The system reads this file at the installation and never needs to run the application to know what it
contains. The example `04-app` is a package `org.example.journal` with one component of each kind:

```{.xml include="04-app/AndroidManifest.xml"}
```

Three attributes decide the security of a component. `exported` says whether other applications may reach it.
`permission` says what they must hold: here `DUMP`, that the shell and the system have. The `intent-filter`
says which requests it accepts without being named. The application itself is described by its package
name, unique on the device, and by its `targetSdkVersion`, which selects the behavior of the platform: a rule introduced in Android 14 usually applies
only to applications that target the level 34 or more. That is how old applications survive.

Each component writes its callbacks in the provider, which keeps them in a database. We can therefore *watch* the life of the application from the shell:

```console
$ adb install journal.apk
$ adb shell content query --uri content://org.example.journal/events
Row: 0 _id=1, event=Provider.onCreate, process=org.example.journal, pid=2209
Row: 1 _id=2, event=Application.onCreate, process=org.example.journal, pid=2209
```

Nobody started the application. The command `content` asked `system_server` for the provider, `system_server` had a process created by `zygote`,
and the process published its provider before it executed `Application.onCreate()`. An application
therefore exists as soon as somebody needs one of its parts, without any screen.

::: warning
Providers are created before anything else, and the process is not usable until all of them are published. The first version of this example
wrote its first line through its own URI in `Provider.onCreate()`: it asked the system for a provider that was waiting for
itself, and the start blocked. Libraries that initialize themselves with a provider lengthen each start in the same way.
:::

## Intents {#sec-apps-intents}

An [Intent]{.idx} is a message for a component: an action, data with a type, some extras, some flags. It takes one of two forms.

- **Explicit**: it names the component, such as `org.example.journal/.MainActivity`. This is the only
  form allowed to start a service.
- **Implicit**: it describes the wish ("show this web page") and `PackageManagerService` finds the activities whose
  filter matches. If several do, the user chooses, or their default answer is used.

```console
$ adb shell cmd package query-activities --brief \
      -a android.intent.action.VIEW -d https://example.org
1 activities found:
  Activity #0:
    priority=0 preferredOrder=0 match=0x208000 specificIndex=-1 isDefault=true
    org.chromium.webview_shell/.WebViewBrowserActivity
```

The Launcher is an ordinary application that asks which activities have the action `MAIN` and the category
`LAUNCHER`. The home screen itself is the activity that answers to the category `HOME`: replacing it is enough to
turn a tablet into a dedicated machine ([chapter 38](#ch-customizing)).

```{.seq caption="Start of an activity whose application does not run" #fig-apps-start}
participants: Launcher, system_server, Zygote, New process
Launcher -> system_server: startActivity(Intent)
system_server: resolves, checks permissions
system_server -> Launcher: pause
system_server: draws a starting window
system_server -> Zygote: fork, UID 10137, SELinux seinfo
Zygote -> New process: ActivityThread.main()
New process -> system_server: attachApplication()
system_server -> New process: bindApplication, then the activity
New process: Application.onCreate(), Activity.onCreate()
New process -> system_server: first frame drawn
```

`am start -W` measures this path. The *cold* start creates the process, the *warm* one only the activity, the *hot* one nothing.

```console
$ adb shell am start -W -n org.example.journal/.MainActivity --ei count 5
Status: ok
LaunchState: COLD
Activity: org.example.journal/.MainActivity
TotalTime: 696
WaitTime: 701
```

A [PendingIntent]{.idx} is an intent given to another process, for example to the notification service, that will send it later *with the identity
of its creator*. It is a capability, held by `system_server`. If its creator leaves it mutable and incomplete, the
receiver may fill in the rest and act in their name; since the API level 31, the creator must say `FLAG_IMMUTABLE` or
`FLAG_MUTABLE`.

## The life of an activity {#sec-apps-lifecycle}

The user has one screen, and each new activity covers the previous one. The system tells each activity its state, by callbacks, in the main
thread.

![The states of an activity](figures/ch04-lifecycle.pdf){#fig-apps-lifecycle width=62%}

The arrow to the right is the important one: the process of an activity that is not visible can disappear **without any callback**. The system then keeps the
record of the activity and a small [`Bundle`]{.idx key="Bundle, saved state"}, filled by `onSaveInstanceState()`, and creates it again when the user returns:

```{.java include="04-app/src/org/example/journal/MainActivity.java" snippet="state"}
```

The test of the example provokes both cases that programmers forget. First, a change of the [configuration]{.idx key="resources!configuration"} (here the language of
this one application, but also the size of the window, the dark theme, the density) destroys the activity and creates it with other resources:

```console
$ adb shell cmd locale set-app-locales org.example.journal --user 0 --locales fr
...
org.example.journal 2209 Activity.onPause
org.example.journal 2209 Activity.onStop
org.example.journal 2209 Activity.onDestroy for a new configuration
org.example.journal 2209 Activity.onCreate title=Journal de bord restored=5
org.example.journal 2209 Activity.onStart
org.example.journal 2209 Activity.onResume
```

Then the death of the process, that `am kill` simulates for an application in the background:

```console
$ adb shell "input keyevent HOME; sleep 1; am kill org.example.journal; sleep 1;
             am start -W -n org.example.journal/.MainActivity"
...
org.example.journal 2209 Activity.onStop
org.example.journal 2333 Provider.onCreate
org.example.journal 2333 Application.onCreate
org.example.journal 2333 Activity.onCreate title=Journal de bord restored=5
```

The pid has changed, the counter has not. For a kiosk or a machine with one permanent screen, this mechanism explains why "the application lost its
state during the night". Test it with `am kill`, and with the developer option "Don't keep activities".

## Work without a screen {#sec-apps-background}

A service does not mean a thread nor a process: it runs in the main thread of the application, unless it creates threads. In the manifest, `android:process=":worker"` puts
it in a second process, with the same user ID and another heap:

```console
$ adb shell am startservice -n org.example.journal/.SumService --ei n 1000
org.example.journal:worker 2416 Application.onCreate
org.example.journal:worker 2416 Service.onStartCommand sum(1000)=500500
```

`Application.onCreate()` ran again: static variables are not shared between the two processes. This surprises
everybody once.

In 2014, any application could keep a service alive forever. Each version has reduced this freedom, to save the battery. For a product, the
question is not "how do I write a service" but "which form of work will the system accept".

| Need | Solution | Limit |
|:-------------------------------|:-------------------------------|:--------------------------------------------------|
| Work that the user sees: music, navigation | [Foreground service]{.idx} with a notification | A declared type and its permission (level 34); no start from the background (level 31) |
| Work that can wait | `JobScheduler`, WorkManager | Quotas that depend on the use of the application |
| An exact date | `AlarmManager` | A special permission |
| React to an event of the system | Receiver in the manifest | Few implicit broadcasts since the level 26 |
| Offer a function to other processes | Bound service, AIDL | Lives as long as its clients |
| A permanent function of the product | Application with `android:persistent`, or a native service | Reserved for the applications of `/system` |

: Which form for which work [@apps-fgs; @apps-broadcasts] {#tbl-apps-background}

The last line is the privilege of the manufacturer: an application of the system image, signed with the platform key, may be [persistent]{.idx key="application!persistent"}. It starts before the
others and is restarted if it dies. Use it for one application, not for ten: each keeps its memory forever ([chapter 32](#ch-memory)).

[Broadcasts]{.idx key="broadcast"} have two more rules. A package that is *stopped*, because it was never opened or because the user forced its stop,
receives nothing:

```console
$ adb shell "am force-stop org.example.journal; am broadcast -a org.example.journal.POKE -p org.example.journal"
$ adb shell dumpsys package org.example.journal | grep -o "stopped=[a-z]*"
stopped=true
```

This is the usual reason of "my application does not start after the boot": it must have been opened once, or be part of the system image. The second rule is recent: since Android 17 QPR2, a
broadcast that an application sends to itself is delivered inside the process and does not raise its importance [@apps-broadcasts].

## Resources and user interface {#sec-apps-ui}

The code does not contain its texts, sizes, or images. It names [resources]{.idx key="resources"}, that `aapt2` compiles in a table with one
entry for each name and one value for each configuration. The identifier is a 32-bit number: package, type, entry.

```console
$ aapt2 dump resources journal.apk
Package name=org.example.journal id=7f
  type string id=03 entryCount=3
    resource 0x7f030000 string/app_name
      () "Journal"
      (fr) "Journal de bord"
    resource 0x7f030001 string/button
      () "Touch me"
      (fr) "Appuyez ici"
...
```

The *qualifiers* are in the names of the directories: `values-fr`, `layout-land`, `drawable-xxhdpi`, `values-night`, `values-sw600dp` (a
width of at least 600 density-independent pixels). At run time, the best match is chosen for each resource. Two consequences matter for a
platform. The framework itself is a package of resources, `0x01`, in `framework-res.apk`; its file `config.xml` contains hundreds of
parameters of the device. And a product may replace values without touching the package, with a [runtime resource
overlay]{.idx} ([chapter 12](#ch-products)).

On the screen, an activity owns a *window*, and the window contains a tree of [views]{.idx key="View"}: objects that measure themselves, place their children, and draw. There are two ways to
write it.

| | Views | Jetpack Compose |
|:-----------------------------|:-----------------------------------------|:------------------------------------------|
| Form | XML files, objects modified by the code | Kotlin functions that describe the screen from the state |
| Update | The code changes each object | The functions run again when the state changes |
| Where is the library | In the framework: `android.widget` | In the APK: `androidx.compose` |
| Version | That of the device | Chosen by the application |
| In AOSP | Most of SystemUI and Settings, by history | The newer screens of both |
| Reaches the screen by | `ViewRootImpl`, RenderThread | One view that contains everything, then the same path |

: The two toolkits of the user interface {#tbl-apps-ui}

For the system they are identical: one window, one buffer queue, one input channel. [Chapter 8](#ch-kotlin) shows how Compose works, and
[chapter 2](#sec-arch-touch) follows a frame to the panel. Applications made with other tools (Flutter, Qt, Unity) draw in a surface of the same window
([chapter on cross-platform tools](#ch-cross-platform)).

## Identity, files, and permissions {#sec-apps-identity}

The installation gives the package an [application ID]{.idx key="application!user ID"} and a directory. Everything else follows from the Linux user:

```console
$ adb shell su root ls -laZ /data/user/0/org.example.journal
drwx------   5 u0_a137 u0_a137       u:object_r:app_data_file:s0:c137,c256,c512,c768 .
drwxrws--x   2 u0_a137 u0_a137_cache u:object_r:app_data_file:s0:c137,c256,c512,c768 cache
drwxrws--x   2 u0_a137 u0_a137_cache u:object_r:app_data_file:s0:c137,c256,c512,c768 code_cache
drwxrwx--x   2 u0_a137 u0_a137       u:object_r:app_data_file:s0:c137,c256,c512,c768 databases
```

`u0_a137` is the user ID 10137: application 137 of the user 0. A second user of the tablet has the same application with the ID
1010137, and other files. The SELinux categories (`c137,c256`: application, `c512,c768`: user) repeat the same
separation: if one mechanism fails, the other remains ([chapter 49](#ch-selinux)).

| Place | Content | Removed with the application |
|:------------------------------------|:---------------------------------------------------|:-------------------------|
| `/data/app/~~.../PACKAGE-.../` | `base.apk`, native libraries, compiled code | Yes |
| `/data/user/0/PACKAGE` | Private data, readable after the first unlock | Yes |
| `/data/user_de/0/PACKAGE` | Private data, readable before it ("direct boot") | Yes |
| `/storage/emulated/0/Android/data/PACKAGE` | Large files of the application | Yes |
| `/storage/emulated/0/Pictures`, `Music`... | Files of the *user*, reached through MediaStore | No |

: Where an application puts its files {#tbl-apps-files}

A [permission]{.idx key="permission"} is a string that some code checks. The build of this book defines about 1500 of them, and three quarters are reserved for the system. Their
*protection level* tells who receives them:

| Level | Given | Example |
|:-----------------|:--------------------------------------------------------|:-------------------------------|
| normal | At the installation, silently | `INTERNET` |
| dangerous | By the user, at run time; may be revoked, or given once | `CAMERA`, `ACCESS_FINE_LOCATION` |
| signature | To packages signed with the same key as the definer | `DUMP`, most of the platform |
| privileged | Also to applications of `/system/priv-app` that are in a list | `REBOOT` |
| role, appop | Through a role (dialer, SMS), or a switch of the settings | `MANAGE_EXTERNAL_STORAGE` |

: The levels of permissions {#tbl-apps-permissions}

An application sees only a part of the others: since the API level 30, it must declare in `<queries>` the packages it wants to know. [Chapter 33](#ch-packages) covers the
installation and the grants, [chapter 48](#ch-security) the sandbox.

## The package {#sec-apps-package}

An [APK]{.idx} is a ZIP archive with an additional block for its signatures, placed between the entries and the central
directory:

```{.stack caption="The structure of an APK (the package of the example, 16 867 bytes)" #fig-apps-apk}
ZIP entries [blue]: `AndroidManifest.xml`: binary XML | `res/`, `resources.arsc` | `classes.dex` | `lib/ABI/*.so` | `META-INF/`: v1
Signing block [orange]: v2, v3: digests of everything else, certificate, signature *3 | padding
Central directory [green]: names, sizes, offsets of the entries *4
End record [gray]: offset of the central directory *4
```

The example `04-apk` reads these layers without the SDK, in Python or in bash:

```console
$ ./apk.py sign journal.apk
scheme v1 (files META-INF/*.SF): yes
APK signing block: 4096 bytes at offset 12288
0x7109871a    779 bytes  scheme v2
  algorithm    0x0202 ECDSA with SHA-512
  certificate  416 bytes, SHA-256 69fb4ccc670d16ea08ea44ef08d919cf60823a2b51a9e26...
  content      matches 446162f216961ac074a2885d27768d0dd323c2541a3bf7f861438f5932f5b713fa3...
...
```

The digest covers the whole file: if one byte changes, the installation is refused with
`INSTALL_PARSE_FAILED_NO_CERTIFICATES`. Three rules are enough for the rest of this part:

- the *package name* and the *certificate* are the identity. An update must have the same certificate, or one that the old key has approved;
- code (`classes.dex`) and native libraries can be mapped from the APK without extraction, if they are stored without compression
  and aligned, on 16 KB for the libraries;
- the *Android App Bundle* (`.aab`) is a format for stores, never installed: a tool makes several APKs from it, one for each configuration (split APKs).

The format, byte by byte, the resources, the signature schemes from v1 to v4, and the libraries that can be shared are in [the chapter on
the formats](#ch-app-formats); the DEX format is in [chapter 27](#ch-art).

## The commands of the platform engineer {#sec-apps-commands}

Everything of this chapter can be done without touching the screen. Each command is a client of a service, often through `cmd`.

| Command | Service | Usual actions |
|:--------------------------|:--------------------------|:-------------------------------------------------------|
| `am` | activity | `start -W`, `startservice`, `broadcast`, `force-stop`, `kill`, `stack list` |
| `pm`, `cmd package` | package | `list packages -f -U`, `path`, `grant`, `disable-user`, `resolve-activity` |
| `content` | (the provider itself) | `query`, `insert`, `call`, `read` |
| `cmd locale`, `cmd overlay`, `cmd appops` | locale, overlay, appops | Language, overlays, switches for one application |
| `settings` | settings | `get`, `put` in `system`, `secure`, `global` |
| `input`, `wm`, `screencap` | input, window, SurfaceFlinger | Keys and touches, size and density, image |
| `dumpsys package NAME` | package | Paths, signatures, permissions, state for each user |
| `dumpsys activity processes NAME` | activity | Importance, services, reasons to live |

: Driving applications from the shell {#tbl-apps-commands}

::: {.history title="From the 2014 course"}
The course installed Eclipse with the ADT plug-in, created an emulator image, and debugged with DDMS. Eclipse ADT was ended
in 2015 and DDMS was removed from the SDK. Android Studio with Gradle is the tool of application developers; the applications of the
platform are built by Soong, with an `Android.bp`; and the examples of this book need neither of them: `aapt2`, `javac` or `kotlinc`, `d8`,
and `apksigner` in a makefile (`examples/app.mk`). The four components and the intents, on the contrary, have not changed.
:::

::: exercises
1. Install the example `04-app`. Start its activity with `--ei count 7`, press HOME, use `am kill`, start it again *without* the extra. Which value is
   displayed? Do the same with `am force-stop`. Explain the difference.
2. Query the provider from an application of yours, without the permission `DUMP`. Which exception arrives, and which process throws it?
3. With `cmd package query-activities`, list the applications that can be a home screen (`-a android.intent.action.MAIN -c android.intent.category.HOME`).
4. Add to `PokeReceiver` the action `android.intent.action.BOOT_COMPLETED`. Which permission is needed? On a second device, verify that it is
   received after a reboot, then that it is not after `am force-stop`.
5. Use `apk.py zip` on `/system/framework/framework-res.apk` and on an APK of `/system/app`. Which entries are not compressed? Why?
6. Change one byte of `resources.arsc` in a copy of the APK, and install it. Then find in `/data/app` the file `base.apk` of an installed application, and describe what
   protects it on the device.
7. A machine must record a sensor 24 hours a day, even when its screen shows another application. Compare three solutions from [the table](#tbl-apps-background),
   and choose.
:::
