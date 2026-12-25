# From the Zygote to the Home Screen {#ch-bootcomplete}

At `zygote-start`, `init` starts one more process, and the nature of the boot changes: until then, small C, C++, and Rust programs;
from then on, Java, in one enormous process that contains most of Android. This chapter follows the second half of the boot, from the first
instruction of the Zygote to `BOOT_COMPLETED`: who waits for whom, what appears on the screen, when applications may run, and what
happens if this part fails. The Zygote and `system_server` themselves are studied in [chapter 29](#ch-zygote) and [chapter 30](#ch-system-server).

## The path to the home screen {#sec-ub-path}

```{.seq caption="The second half of the boot (dates of a normal boot, in seconds)" #fig-ub-seq}
participants: init, Zygote, system_server, SurfaceFlinger, Applications
init -> Zygote: app_process64 (3.20)
init -> SurfaceFlinger: class core (3.68)
SurfaceFlinger -> init: ctl.start=bootanim (5.56)
Zygote: starts ART (3.85), preloads (5.94)
Zygote -> system_server: fork (6.7)
system_server: bootstrap, core, other services
system_server: phases 480 to 550 (8.58)
system_server -> Zygote: fork SystemUI, home...
Zygote -> Applications: processes (9.10)
Applications -> SurfaceFlinger: first windows
system_server -> SurfaceFlinger: bootFinished() (11.85)
system_server -> init: sys.boot_completed=1 (11.95)
system_server -> Applications: BOOT_COMPLETED (12.51)
```

[The figure](#fig-ub-seq) contains two parallel stories: the framework, which gets ready, and the screen, which must show something in the meantime. They meet at the end, when the boot animation gives
way to the first window.

## The screen before the framework {#sec-ub-screen}

The user sees four successive images, drawn by four programs:

| Image | Drawn by | Until |
|:------------------------------|:--------------------------|:-----------------------------------|
| logo of the manufacturer | bootloader | the display driver of the kernel starts |
| logo again, or black | kernel or display HAL | SurfaceFlinger is ready |
| boot animation | `bootanimation`, through SurfaceFlinger | `service.bootanim.exit=1` |
| keyguard or home screen | SystemUI, launcher | |

: What the user sees {#tbl-ub-screen}

SurfaceFlinger starts early, in the class `core`, without any part of the framework: it only needs the composer HAL and the GPU. When its first
frame is possible, it asks `init` to start the service `bootanim`, which is declared `disabled` and `oneshot`:

```text
init: Control message: Processed ctl.start for 'bootanim' from pid: 700 (.../surfaceflinger)
```

`bootanimation` is a small OpenGL program. Its archive, `bootanimation.zip`, may be in an APEX (`/apex/com.android.bootanimation/etc`), or in the directory `media` of `/product`, `/oem`, or `/system`. Without it, the program draws
an "ANDROID" logo with a moving reflection. The archive holds PNG images, uncompressed, in numbered directories, and a text file:

```text
1080 600 60              # width, height, frames per second
c 1 0 part0              # c: play this part to the end; 1 time; pause of 0 frames
c 0 0 part1              # 0 times: repeat until the end of the boot
```

The type `p` can be interrupted at any moment, `c` ("complete") cannot: a long part of type `c` *delays the home screen*. Exercise 4 measures it. In a product, the animation is installed with
`PRODUCT_COPY_FILES`, and `debug.sf.nobootanimation=1` removes it while you measure.

## The Zygote prepares itself {#sec-ub-zygote}

`app_process64` creates the Java virtual machine and calls `ZygoteInit.main()`, which does four things:

1. **Preload** (0.7 s here): load and initialize about 18,700 classes listed in `/system/etc/preloaded-classes`, the resources of the theme, some libraries, ICU data. Each page that is read here is shared
   by all future processes;
2. **Garbage collection**, so that the memory that will be shared contains no dead object;
3. **`forkSystemServer()`**: the first child, with the user `system`, its capabilities, and its class path;
4. **The loop**: wait for requests to fork applications on the socket created by `init`.

Between `boot_progress_start` (3.85 s) and `preload_start` (5.94 s), our measurement shows two seconds during which the Zygote seems to do nothing. The boot chart gives the explanation:
at this moment, all the HALs and daemons of the classes `hal`, `core`, and `main` start together, the processors are never idle, and up to 69% of their time is spent waiting for the disk. The Zygote competes with everybody for its own files. This is
the kind of information that a timeline alone cannot give ([section](#sec-bt-chart)).

If the Zygote dies, all the applications and `system_server` die with it, because they are its children: `init` restarts it, and the user sees the boot animation again without a complete restart. Engineers call this a *runtime restart*.
`sys.system_server.start_count` counts them; if it is greater than 1, look for a crash.

## system_server builds the framework {#sec-ub-server}

`SystemServer.run()` prepares its process (31 Binder threads, a foreground priority, a main looper, the native library `libandroid_servers`), then starts about 200 services, in four groups:

| Method | Content | Rule |
|:--------------------------|:--------------------------------------------|:----------------------------------|
| `startBootstrapServices` | installer, activities, power, display, packages, users, overlays | tangled dependencies, order is critical |
| `startCoreServices` | battery, usage statistics, WebView, Binder statistics | needed by the others |
| `startOtherServices` | all the others: windows, input, network, audio, notifications... | |
| `startApexServices` | services that come from the modules | written outside the platform |

: The four groups of services {#tbl-ub-groups}

They start *one after the other*, in the main thread. A service that opens a slow file in its constructor delays all those that follow. Two mechanisms limit this: `SystemServerInitThreadPool` executes
independent work in other threads (reading the configuration, loading the fonts), and a service may declare that it handles a phase outside the main thread.

### The boot phases {#sec-ub-phases}

A service cannot call another one that does not exist yet. Instead of a global order, impossible to maintain for 200 services, `SystemServiceManager` announces *phases*: each service receives `onBootPhase(N)` and knows
what it may use from then on.

| Phase | Name | What becomes possible |
|---:|:------------------------------------------|:-----------------------------------------------|
| 100 | `WAIT_FOR_DEFAULT_DISPLAY` | the size and density of the screen are known |
| 200 | `WAIT_FOR_SENSOR_SERVICE` | the sensors can be used |
| 480 | `LOCK_SETTINGS_READY` | the state of the screen lock can be read |
| 500 | `SYSTEM_SERVICES_READY` | call the main services: packages, power |
| 520 | `DEVICE_SPECIFIC_SERVICES_READY` | the services added by the manufacturer exist |
| 550 | `ACTIVITY_MANAGER_READY` | send broadcasts |
| 600 | `THIRD_PARTY_APPS_CAN_START` | start and bind to applications |
| 1000 | `BOOT_COMPLETED` | the user can interact with the device |

: The boot phases of `SystemService` {#tbl-ub-phases}

Android 17 runs many of these callbacks in parallel. In the log, `InitThreadPoolExec:OnBootPhase_500_com.android.server...` designates a callback executed by the pool; the main thread waits for the end of the phase before it announces the next one.
A callback that was correct only because it ran after another one now contains a race.

### Measuring the services {#sec-ub-timing}

`system_server` logs the start and the end of each step, with the tag `SystemServerTiming`. Sorting the durations is misleading, because the steps are nested: `StartServices` is always first. The example `14-server-timing` subtracts from each step the time of those it contains:

```{.python include="14-server-timing/server_timing.py" snippet="steps"}
```

```console
$ ./server_timing.py boot.txt 12
 own ms  total ms    end s    step
   2990?     2990    9.874  M StartServices
   2150?     2150    9.865  M startOtherServices
    454?      454   12.448  A SystemUserUnlock
    376?      376    8.382  A InitThreadPoolExec:FontManagerService_create
    174       174    9.283  A WebViewFactoryPreparation
    164       164   12.161  A prepareUserData-0
    134       134    9.728  M startHomeOnAllDisplays
    123       126    8.722  M OnBootPhase_500
    109       109    9.104  M OnBootPhase_550
```

`M` is the main thread, whose time counts entirely; `A` is another one, whose time only counts if somebody waits for it. The question marks show the limit of the method: these steps began before the oldest line still in the log. The size of the
log cannot be prepared before the restart: `logcat -G` only lasts until then, and Android 17 reads `persist.logd.size` on debuggable automotive and
desktop devices only [@logd-size]. Enlarge it during the boot, as soon as `adbd` answers:

```sh
adb reboot; adb wait-for-disconnect; adb wait-for-device; adb logcat -G 16M
```

On the virtual device the new size arrives 9 s after the start of the kernel. When the home screen is there, the buffer `system` still begins
at 4.9 s, with the first message of `vold`; with the default size, in another start, it only began at 27.8 s.

## Ready: the activity manager opens the door {#sec-ub-ready}

After `startOtherServices()`, everything exists but no application runs. The method `systemReady()` of the activity manager turns the page:

1. phase 550, then the preparation of the network, and of the WebView in another thread;
2. phase 600: applications may start;
3. `startSystemUi()`: the status bar, the navigation, and the keyguard are an application, SystemUI, bound by a service;
4. persistent applications: phone, NFC, secure element, Bluetooth, network stack;
5. `startHomeOnAllDisplays()`: the activity that answers to `CATEGORY_HOME`.

The fifth step hides a surprise. The launcher is not the first home activity:

```console
$ adb logcat -d -b events | grep am_proc_start
 9.097 am_proc_start: [0,1146,10089,com.android.systemui,bound-service,...]
 9.436 am_proc_start: [0,1195,1073,com.android.networkstack.process,bound-service,...]
 9.522 am_proc_start: [0,1207,1002,com.android.bluetooth,bound-service,...]
 9.888 am_proc_start: [0,1274,1001,com.android.phone,added application,...]
 9.908 am_proc_start: [0,1287,1000,com.android.settings,top-activity,{...FallbackHome}]
10.674 am_proc_start: [0,1509,10084,com.android.launcher3,bound-service,...]
```

The launcher keeps its data (the icons, the widgets) in storage protected by the credential of the user, still locked. The package manager therefore only shows it, for now, the activities that declare `android:directBootAware="true"`, and
the only home activity in this case is `FallbackHome`, an empty screen of the settings application. It waits for the unlock, checks that a real home has appeared ("User unlocked and real home found; let's go!"), and disappears.

## The end of the animation {#sec-ub-enable-screen}

Who decides that the boot is over? The window manager, because the only thing that matters to the user is that a useful window is *drawn*:

```{.seq caption="The end of the boot, from the first window to sys.boot_completed" #fig-ub-end}
participants: Application, WindowManager, bootanimation, SurfaceFlinger, ActivityManager
ActivityManager -> WindowManager: enableScreenAfterBoot() (10.29)
WindowManager: waits: windows drawn, 30 s at most
Application -> WindowManager: keyguard and wallpaper drawn
WindowManager -> bootanimation: service.bootanim.exit=1
bootanimation: finishes its part, exits
WindowManager: checks every 50 ms that it has exited
WindowManager -> SurfaceFlinger: bootFinished()
WindowManager -> ActivityManager: bootAnimationComplete() (11.85)
ActivityManager: finishBooting(): phase 1000
ActivityManager: sys.boot_completed=1 (11.95)
```

If nothing is drawn after 30 seconds, the window manager removes the animation anyway: a black screen that lasts, just after the animation, means that SystemUI or the home application is not working.

`finishBooting()` announces the good news to four audiences:

- to the *update system*: `StorageManager.commitChanges()` confirms the checkpoint of `/data`. Until this point, a failed update could be undone completely, including what the new system had written; a failure here restarts the device;
- to the *services*: phase 1000;
- to *native programs*: `sys.boot_completed=1` and `dev.bootcomplete=1`, which trigger the last actions of the `.rc` files (`bootstat`, end of the boot chart, tuning of `lmkd`...);
- to the *users*: `UserController.finishUserBoot()`.

`update_verifier` and `update_engine` mark the slot as successful in the same period ([chapter 53](#ch-updates)).

## Unlocking the user {#sec-ub-unlock}

Since Android 7, a device starts entirely without the PIN: this mode is [Direct Boot]{.idx}. Each application has two storage areas, encrypted with two different keys:

| | Device encrypted (DE) | Credential encrypted (CE) |
|:-------------|:--------------------------------------|:-------------------------------------|
| Directory | `/data/user_de/0` | `/data/user/0`, `/data/media` |
| Key | protected by the hardware and Verified Boot | also by the PIN, pattern, or password |
| Available | as soon as `/data` is mounted | after the first unlock |
| Contains | alarms, SIM lock, Bluetooth pairings | everything by default |

: The two storage areas of an application {#tbl-ub-de-ce}

![The states of a user, and the broadcasts sent at each step](figures/ch14-users.pdf){#fig-ub-users width=100%}

Without a screen lock, the transition is automatic, and lasts half a second. An alarm clock listens to `LOCKED_BOOT_COMPLETED` and stores its alarms in the DE area; otherwise, after a restart at night (an automatic update, for example), it would not ring:

```xml
<receiver android:name=".BootReceiver" android:exported="false" android:directBootAware="true">
    <intent-filter>
        <action android:name="android.intent.action.LOCKED_BOOT_COMPLETED"/>
        <action android:name="android.intent.action.BOOT_COMPLETED"/>
    </intent-filter>
</receiver>
```

If the fingerprint of the build has changed, `PRE_BOOT_COMPLETED` is first sent to the system applications, one after the other, so that they convert their databases before anybody uses them. This explains a part of the longer
boot after an update.

::: warning
`BOOT_COMPLETED` arrives late, in no particular order, and dozens of applications receive it at the same moment: the processors are saturated for several seconds after the "end" of the boot. Do not use it as a signal for something that the user is waiting for, and do not start a foreground service
from it unless its type allows it: since Android 15, several types are refused (`dataSync`, `camera`, `mediaPlayback`, `phoneCall`, `mediaProjection`, `microphone`).
:::

## When the framework does not start {#sec-ub-failures}

`system_server` monitors itself, and Android monitors `system_server`. Five safety nets are superimposed:

| Net | Detects | Action |
|:-----------------------|:-----------------------------------------|:-------------------------------------------|
| `Watchdog` | main threads or locks blocked for 60 s | stack traces, then kills `system_server` |
| `init` | exits of the Zygote before the end of the boot | restarts it; if `critical`, the device |
| Package watchdog | 5 boots or runtime restarts in 10 minutes | asks its observers for a remedy |
| Rescue party | (one of the observers) | restart, then factory reset through the recovery |
| Bootloader | boot not marked successful | returns to the old slot |

: The safety nets of the end of the boot {#tbl-ub-nets}

The package watchdog asks each observer what the impact of its remedy would be, and chooses the lightest: undoing the installation of a module comes before a factory reset. The rescue party is disabled on `userdebug` builds connected by USB, but not on all devices: to investigate a boot loop, stop it with
`persist.sys.disable_rescue=true` before it erases the evidence.

[Safe mode]{.idx} is a net in the hands of the user. If a volume-down key is held during the boot, or if `persist.sys.safemode=1`, `system_server` starts with the applications of the system only: an application installed by the user, a widget or a wallpaper that prevents the home screen from working, is then out of the way.

To find where a boot is blocked, look at the last milestone that was reached:

| Last milestone | Suspects | Command |
|:----------------------------|:---------------------------------|:------------------------------------------|
| no `boot_progress_start` | `odsign`, a HAL, `wait_for_prop` | `getprop | grep init.svc`, `dmesg` |
| `preload_start` | ART, `/apex`, disk | `logcat -s zygote64 AndroidRuntime` |
| `system_run` | a service, a HAL without answer | `logcat -s SystemServer Watchdog` |
| `pms_*` | a corrupted package, slow disk | `logcat -s PackageManager` |
| `ams_ready` | SystemUI, home, first window | `logcat -b crash`, `dumpsys window` |
| `enable_screen` | boot animation that does not end | `getprop init.svc.bootanim` |

: Where is the boot blocked? {#tbl-ub-blocked}

The most frequent case during a port is the third one: a service calls `waitForDeclaredService()` for a HAL that the VINTF manifest promises and that does not start. The log then repeats `Waited one second for android.hardware.x.IX/default`. The manifest, the `.rc` file, or the SELinux domain of this HAL is wrong ([chapter 26](#ch-hal)).

::: {.history title="From the 2014 course"}
The course described the same skeleton: Zygote, `SystemServer`, `ActivityManager`, home. It was right, and it still is. What has been added is all that surrounds it: phases, encryption by user, `FallbackHome`, checkpoints, rescue levels, and the modules updated separately.
:::

::: exercises
1. Compare the events `boot_progress_*` of three boots. Which interval varies the most? Repeat with airplane mode on.
2. Run `14-server-timing` on your device, and find the service of your own product, or the longest one, in the first 20 lines. Is it in the main thread?
3. Set a PIN, restart, and do not type it. Which of the properties and broadcasts of [the table](#tbl-boot-meanings) are already there? Which processes run? What does `ls /data/data` show as root?
4. Make a boot animation with one part of type `c` that lasts for 5 seconds, install it on a virtual device after `adb remount`, and measure `wm_boot_animation_done`. Repeat with `p`.
5. Execute `adb shell stop` then `adb shell start`. Which milestones are repeated? What did not restart? Read `sys.system_server.start_count`.
6. Write the smallest receiver that logs the dates of `LOCKED_BOOT_COMPLETED` and `BOOT_COMPLETED`, and compare them with `sys.boot_completed`.
7. A service of the manufacturer needs to know whether the user is in a call. In which boot phase may it ask the telephony service, and what must it do if the answer comes later?
:::
