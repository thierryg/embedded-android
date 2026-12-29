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

### An activity that returns a result {#sec-apps-result}

An intent also carries an answer. The caller asks for something (a photo, a contact, a file) without knowing who will do the work, and the other activity
sends back a code and a second intent:

```{.seq caption="A result between two applications" #fig-apps-result}
participants: Caller, system_server, Camera application
Caller -> system_server: startActivityForResult(IMAGE_CAPTURE, code)
system_server: implicit intent: finds the activity
system_server -> Camera application: onCreate(intent), extras
Camera application: takes the picture
Camera application -> system_server: setResult(RESULT_OK, data), finish()
system_server -> Caller: onActivityResult(code, RESULT_OK, data)
Caller -> system_server: explicit intent to its own second activity
```

The caller may have been destroyed while the other application was in front: a camera needs memory. Jetpack therefore separates the two halves.
`registerForActivityResult()` declares the callback each time the activity is created, and `launch()` sends the request. The callback then exists again when the
result arrives in a new process. The system below is the same.

[Extras]{.idx key="Intent!extras"} are a `Bundle`, copied in a Binder transaction, whose buffer is limited to 1 MB for the whole process ([chapter 24](#ch-binder)). Send the URI of an image, never the image, and give the right
to read it with `FLAG_GRANT_READ_URI_PERMISSION`.

### An example that uses everything: an authenticator {#sec-apps-authenticator}

The [account manager]{.idx key="AccountManager"} shows how a system service, a bound service, and an activity work together. An application that manages accounts declares a service with the action
`android.accounts.AccountAuthenticator` and an XML file that names its type of account. When an account must be added:

1. `AccountManagerService` binds to this service, whose `onBind()` returns `getIBinder()` of a subclass of `AbstractAccountAuthenticator`;
2. it calls `addAccount()` through this Binder;
3. the authenticator cannot display anything from a service, so it returns a `Bundle` whose key `KEY_INTENT` contains an intent for its login activity;
4. the activity asks the user, then gives the final result to the `AccountAuthenticatorResponse` that it received in its extras.

Remember the pattern: a service that needs the user returns an *intent*, and the caller, which is visible, starts it. Several interfaces of the platform use it.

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

### The callbacks, and when the process may die {#sec-apps-callbacks}

The callbacks form three nested intervals. Reserve and release each thing in the two methods of the same line:

| Interval | From | To | What to reserve there |
|:-------------------|:---------------|:---------------|:--------------------------------------------------|
| Entire life | `onCreate()` | `onDestroy()` | The views, the connection to the data |
| Visible | `onStart()` | `onStop()` | Animations, position, updates of the display |
| In front | `onResume()` | `onPause()` | The camera, exclusive resources, the fast sensors |

: The three intervals of an activity {#tbl-apps-intervals}

The second question is when the system may kill the process without another line of code being executed. The documentation of the class `Activity` answers for each method:

| Method | Called when | Killable after it | Next |
|:----------------|:--------------------------------------------|:----------|:------------------------|
| `onCreate()` | The activity is created, with the saved state if there is one | No | `onStart()` |
| `onRestart()` | It was stopped, and will be visible again | No | `onStart()` |
| `onStart()` | It becomes visible | No | `onResume()` or `onStop()` |
| `onResume()` | It is in front and receives the input | No | `onPause()` |
| `onPause()` | It loses the focus, but may still be visible | No | `onResume()` or `onStop()` |
| `onStop()` | It is no longer visible | **Yes** | `onRestart()` or `onDestroy()` |
| `onDestroy()` | It ends, or the system destroys this instance | **Yes** | nothing |

: The callbacks of an activity (`Activity.java`, Android 17) {#tbl-apps-callbacks}

Three consequences are often missed:

- `onPause()` must be short: the next activity is not resumed before it returns. A paused activity can still be visible, for example behind a transparent one, and must continue to draw.
- `onSaveInstanceState()` is not in the table because it is not always called: an activity that the user closes has no state to save. For applications that target the API level 28 or more, it
  comes after `onStop()`. Write the documents of the user in a file or a database in `onStop()` at the latest; the `Bundle` is only for the state of the screen.
- `onDestroy()` may never come. In it, `isFinishing()` separates an activity that ends from one that will be created again.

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

### Started, bound, or both {#sec-apps-service-life}

A service has two reasons to exist, and lives as long as one of them remains.

![The two lives of a service](figures/ch04-service.pdf){#fig-apps-service width=78%}

- *Started*: `startService()` calls `onStartCommand()` each time, but the calls do not add up. One `stopService()`, or one `stopSelf()`, ends the service whatever the number of starts. `stopSelf(id)` ends it only if
  `id` is the last request received: use this form when requests can overlap.
- *Bound*: `bindService()` calls `onBind()` once, and gives the same `IBinder` to all clients. `onStartCommand()` is not called. When the last client leaves, `onUnbind()` is called. If it returns `true`, the next client
  causes `onRebind()`.
- *Both*: a music player is started to continue without a screen, and bound by the activity that displays its buttons. `onDestroy()` comes only when it is stopped *and* no client is bound with `BIND_AUTO_CREATE`.

The value returned by `onStartCommand()` says what to do if the process dies: `START_NOT_STICKY` forgets the service, `START_STICKY` creates it again with a null intent, `START_REDELIVER_INTENT` creates it again with
the last intent. [Chapter 31](#sec-am-services) gives the delays and the types of foreground services.

### Two rules for broadcasts {#sec-apps-broadcast-rules}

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

### Screens: density, dp, and size classes {#sec-apps-screens}

An application does not know the size of the screens on which it will run. It counts in [density-independent pixels]{.idx key="dp (density-independent pixel)"} (dp): one dp is one pixel at 160 dots per inch, and
`pixels = dp x density / 160`. The *density* of a device is a number that the manufacturer chooses (`ro.sf.lcd_density`), near the physical one. The program `04-screen` applies the rules of the
platform to the values that `wm size` and `wm density` print:

```console
$ ./screen.py 1080x2400 420
scale      1 dp = 2.625 pixels
size       411 x 914 dp, smallest width 411 dp
drawables  xxhdpi (480 dpi)
class      compact width, expanded height
old name   normal
$ ./screen.py 1280x800 160
scale      1 dp = 1.000 pixels
size       1280 x 800 dp, smallest width 800 dp
drawables  mdpi (160 dpi)
class      large width, medium height
old name   xlarge
```

The phone has more pixels than the 10-inch panel, and only a third of its width: for the layout, only the dp count.

**The images.** A drawable exists in several densities, and the system scales what it finds. The rule of Android 17 is short (`ResTable_config::isBetterThan()`): take the smallest density that is equal to or greater than the one of the screen,
otherwise the largest that exists. Reducing an image is always preferred to enlarging it.

```{.python include="04-screen/screen.py" snippet="bucket"}
```

| Qualifier | Density | Pixels for 1 dp | An icon of 48 dp |
|:--------------|-----------:|---------------:|:-------------------------|
| `ldpi` | 120 | 0.75 | 36 |
| `mdpi` | 160 | 1 | 48 |
| `tvdpi` | 213 | 1.33 | 64 |
| `hdpi` | 240 | 1.5 | 72 |
| `xhdpi` | 320 | 2 | 96 |
| `xxhdpi` | 480 | 3 | 144 |
| `xxxhdpi` | 640 | 4 | 192 |
| `anydpi` | any | | A vector image: preferred to all others |
| `nodpi` | any | | Never scaled |

: The densities of the resources (`DisplayMetrics.java`) {#tbl-apps-densities}

`DisplayMetrics` also contains 17 intermediate values, from 140 to 600, that devices use and for which no application prepares images.

**The layout.** Three generations of rules exist, and you will meet all of them:

| Rule | Since | Values |
|:------------------------|:------------|:--------------------------------------------------------------|
| `small`, `normal`, `large`, `xlarge` | 1.6 | Long side under 470 dp; the others; at least 640 x 480 dp; at least 960 x 720 dp |
| `swNdp`, `wNdp`, `hNdp` | 3.2 | Smallest width, present width and height; usual limits: `sw600dp` (7 inches), `sw720dp` (10 inches) |
| [Window size classes]{.idx key="window size class"} | Jetpack | Width: compact, medium (600 dp), expanded (840), large (1200), extra-large (1600). Height: compact, medium (480), expanded (900) |

: Describing a size to an application [@apps-size-classes] {#tbl-apps-sizes}

The last one describes the *window*, not the screen, because an application no longer owns the screen: split screen, desktop windows, foldable devices, external displays ([chapter 34](#ch-windows)).

On a product with a fixed panel, choose the density first: it decides at once the size of the texts, whether SystemUI takes its form for tablets, and the number of columns of the launcher. Try values with `wm density N` before you write the property, and prefer
a standard density, so that no image is scaled.

### What the devices in use can do {#sec-apps-dashboards}

The course showed the distribution of the versions, of the screens, and of OpenGL ES in December 2013. Google still publishes a part of these figures for the devices that use its store. The page consulted for this book, in December 2026, gives data that end on
November 24, 2025 [@apps-dashboards]:

| Graphics interface | Handheld devices | All devices | In December 2013 |
|:-------------------------|-----------------:|-----------------:|:-----------------|
| OpenGL ES 3.2 | 98.24 % | 94.64 % | |
| OpenGL ES 3.1 | 0.39 % | 2.62 % | |
| OpenGL ES 3.0 | 0.86 % | 0.80 % | 3.6 % |
| OpenGL ES 2.0 | 0.49 % | 1.91 % | 96.3 % |
| Vulkan 1.3 or more | 26.68 % | 26.81 % | did not exist |
| Vulkan 1.1 | 62.09 % | 60.52 % | |
| Vulkan 1.0.3 | 3.86 % | 3.82 % | |
| No Vulkan | 7.37 % | 8.85 % | |

: The highest version that each device supports {#tbl-apps-dashboards}

The distribution of the versions of Android and of the screens is now in the Play Console, for each application (*Reach and devices*). An application declares the minimum that it needs in `<uses-feature android:glEsVersion>`, or with the feature
`android.hardware.vulkan.version`, and the store does not offer it to other devices. [Chapter 40](#ch-graphics) describes what is behind these versions.

### Views and Compose {#sec-apps-toolkits}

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

### The elements of the manifest {#sec-apps-manifest-elements}

The parser of the platform (`ParsingPackageUtils.java`) decides which elements exist; it ignores the others with a line in the log. Those that you will meet:

| Element | Parent | What it says |
|:--------------------------|:--------------|:-----------------------------------------------------------------|
| `<manifest>` | | Package name, version code, shared user ID (only in old system applications) |
| `<uses-sdk>` | `manifest` | Minimum and target API levels; the build normally writes it |
| `<uses-permission>` | `manifest` | Requests a permission; `maxSdkVersion` limits the request to old versions |
| `<permission>`, `<permission-group>`, `<permission-tree>` | `manifest` | Defines a permission, with its protection level |
| `<uses-feature>` | `manifest` | Hardware or software needed: a filter for the stores; the installation does not check it |
| `<uses-configuration>`, `<supports-screens>`, `<compatible-screens>` | `manifest` | Old filters on keyboards and screens |
| `<queries>` | `manifest` | The other packages that this one wants to see (level 30) |
| `<instrumentation>` | `manifest` | A test program that runs in the process of a package |
| `<overlay>` | `manifest` | This package replaces resources of another ([chapter 12](#ch-products)) |
| `<protected-broadcast>` | `manifest` | Only the system may send this action; system packages only |
| `<application>` | `manifest` | Class, theme, process, backup, debugging, heap; default values of the components |
| `<activity>`, `<service>`, `<receiver>`, `<provider>` | `application` | The four components |
| `<activity-alias>` | `application` | Another name, icon, or filter for an activity: keeps a shortcut when a class is renamed |
| `<intent-filter>` | component | The implicit intents accepted: `<action>`, `<category>`, `<data>` |
| `<meta-data>`, `<property>` | component | A value for another program that reads the manifest; also in `<application>` |
| `<grant-uri-permission>`, `<path-permission>` | `provider` | Access to a part of the data |
| `<uses-library>`, `<uses-native-library>` | `application` | A library of the device, in Java or native ([chapter 5](#ch-app-formats)) |
| `<profileable>` | `application` | Allows `simpleperf` and Perfetto on a release build |

: The useful elements of `AndroidManifest.xml` {#tbl-apps-manifest}

In an application that targets the API level 31 or more, a component with an `<intent-filter>` must also have the attribute `android:exported`. Without it, the installation fails.

### The same path on an iPhone {#sec-apps-ios}

The course compared the two development chains. The difference that remains is the moment when machine code is made:

| | Android | iOS |
|:------------------------|:----------------------------------------------|:----------------------------------------------|
| Languages of the system API | Kotlin, Java; C and C++ with the NDK | Swift, Objective-C, C, and C++ |
| Product of the compiler | DEX bytecode for all processors, native libraries for each ABI | Machine code (Mach-O, arm64), by LLVM |
| Machine code of the application | Made on the device by ART: at the installation, when idle, or during the execution ([chapter 27](#ch-art)) | Made by the developer |
| Package | APK, a ZIP archive | IPA, a ZIP archive |
| Certificate | Made by the developer; the store may hold the key | Issued by Apple, with a provisioning profile |
| Start of a process | `fork()` of the Zygote, with the classes already loaded | A new process with shared system libraries |

: Two ways from the source to the processor {#tbl-apps-ios}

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

Two details of the slides are out of date. They announced an `UnknownHostException` for an application without the permission `INTERNET`: the exception is now a `SecurityException` that names the missing permission. And the debug certificate of the
tools expired after 365 days, which stopped many projects on their first birthday: it is now valid for 30 years.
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
8. Your product has a panel of 1024 x 600 pixels, with a diagonal of 7 inches. With `04-screen/screen.py`, compare the densities 160 and 213. Which size class does the application receive in each case, and which images are used?
:::
