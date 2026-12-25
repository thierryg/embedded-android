# The System Server {#ch-system-server}

One process contains most of what we call Android: the management of activities, windows, packages, power, networks,
notifications, users. It is `system_server`, a Java program with 236 Binder services and between 240 and 300 threads on our device. This chapter explains how
it starts, how a service is written and finds the others, how its threads share the work, how to ask it for its state, and what happens when it
blocks or dies. Chapters [31](#ch-am) to [35](#ch-power) study its main services one by one, and [chapter 37](#ch-new-service) adds a new one.

## A process with many tenants {#sec-ss-process}

Why one process? The services of the framework call each other all the time. Starting an activity involves the services of
activities, windows, packages, permissions, power and input; between processes, each call would cost a Binder transaction. In
the same process it is a call of a method. The price is known: one service that blocks or crashes takes all the others with it.

The [system_server]{.idx key="system_server"} is the first child of the [zygote](#ch-zygote). It has the user `system` (1000), some thirty groups, a few capabilities
instead of root, and its own SELinux domain. It is an ordinary user of the kernel: it cannot read the data of applications directly, nor compile code. It asks native daemons that have
these rights, `installd`, `artd`, `vold`, `netd` ([chapter 23](#ch-daemons)).

Its code comes from many files. The environment shows them:

```console
# tr '\0' '\n' < /proc/$(pidof system_server)/environ | grep SYSTEMSERVER
SYSTEMSERVERCLASSPATH=/system/framework/com.android.location.provider.jar:
  /system/framework/services.jar:/apex/com.android.appsearch/javalib/service-appsearch.jar:...
STANDALONE_SYSTEMSERVER_JARS=/apex/com.android.bt/javalib/service-bluetooth.jar:
  /apex/com.android.tethering/javalib/service-connectivity.jar:...
```

`services.jar` is the part of the platform: 26 MB, compiled from `frameworks/base/services/`. The JARs of the modules are updated through Mainline
([chapter 53](#ch-updates)). Sixteen are in the main class path,
[SYSTEMSERVERCLASSPATH]{.idx key="SYSTEMSERVERCLASSPATH"}. Ten others, the *standalone* JARs, have a class loader each, created before the services start
(`SystemServerClassLoaderFactory`): Wi-Fi, Bluetooth and connectivity cannot see the private classes of each other. `libandroid_servers.so` holds the native code, from
`frameworks/base/services/core/jni/`.

::: {.history title="From the 2014 course"}
The course counted about 100 files and 85,000 lines in the services, all in one JAR and mostly in one package. It described the
same idea and the same names: `ActivityManagerService`, `WindowManagerService`, `PackageManagerService`. Since then, the services got a common base class and phases, and the code grew to one file of
3900 lines only to start them. A part of the services left the platform for the modules.
:::

## Start: four groups and eight phases {#sec-ss-start}

The code is in `frameworks/base/services/java/com/android/server/SystemServer.java`. `main()` calls `run()`. It is a long file, 3900 lines, but its plan is simple:

1. **Prepare the process.** Set the priority, 31 Binder threads at most, warnings for Binder calls that block; create the main looper; load
   `libandroid_servers.so`; create the *system context*, which gives access to the resources of `framework-res.apk`.
2. **`startBootstrapServices()`**: the services that depend on each other in circles, in a hand-made order: Watchdog, installer,
   powerstats, activity manager, power, lights, display, package manager, users, overlays, sensors.
3. **`startCoreServices()`**: a few without complicated dependencies, for example battery, usage statistics, WebView updates.
4. **`startOtherServices()`**: all the others, more than a hundred. At its end, `ActivityManagerService.systemReady()` starts the
   persistent applications and the home screen.
5. **`startApexServices()`**: the services that a module declares in its manifest.
6. `Looper.loop()`: the main thread now processes messages, for ever.

A service that starts early cannot use one that starts later. Instead of a graph of dependencies, Android has
[boot phases]{.idx key="system_server!boot phases"}: the manager announces a number to all the services already started, and the number is
a promise on what they can use.

| Phase | Name in `SystemService` | What is now allowed |
|---|---|---|
| 100 | `WAIT_FOR_DEFAULT_DISPLAY` | the size of the display is known |
| 200 | `WAIT_FOR_SENSOR_SERVICE` | the sensors |
| 480 | `LOCK_SETTINGS_READY` | the state of the screen lock |
| 500 | `SYSTEM_SERVICES_READY` | calls to the core services, such as power and packages |
| 520 | `DEVICE_SPECIFIC_SERVICES_READY` | the services added by the manufacturer |
| 550 | `ACTIVITY_MANAGER_READY` | broadcasts |
| 600 | `THIRD_PARTY_APPS_CAN_START` | starting applications and binding to them |
| 1000 | `BOOT_COMPLETED` | the home screen is displayed |

: Boot phases of system_server {#tbl-ss-phases}

In recent versions a phase does not call the services one after the other. `startBootPhase()` gives the calls to a pool of threads,
[SystemServerInitThreadPool]{.idx key="SystemServerInitThreadPool"}, and waits for all of them. A service that needs the old order declares it with
`setBootPhaseSerial()`: it is then called first, on the main thread. The same pool runs other long
operations during the start, such as the reading of the fonts. It is destroyed at phase 1000.

::: warning
If you maintain a service written for an older version, check its `onBootPhase()`. It can now run on another thread, at the same time as
that of the other services. The property `ro.system_settings.service.disable_parallelize_onbootphase` goes back to the serial
order: use it to find out whether this is the cause of a problem.
:::

The [figure](#fig-ss-boot) shows a real start. This virtual device has 3 processors and shares its host with other work, so only the
proportions are interesting.

```{.gantt caption="Boot of the second reference device, in seconds since the start of the kernel" end="22" step="2" #fig-ss-boot}
zygote: 9.1-10.3
package scan: 10.4-14.5
other services: 14.5-17.8
phases 480-600: 17.8-18.4
SystemUI, home: 18.4-21.7
phase 1000: 21.7-21.8
```

Four seconds go to the [package manager](#ch-packages), which reads every APK again at the first boot; the next boots use a cache. The example `14-server-timing`
([chapter 20](#ch-bootcomplete)) sorts the steps by their own time, from the lines that `TimingsTraceAndSlog` writes in the log.

## Anatomy of a service {#sec-ss-service}

![A system service has a life cycle (blue), an interface for other processes (green) and one for its neighbors (violet).](figures/ch23-classes.pdf){#fig-ss-classes width=86%}

A service extends [SystemService]{.idx key="SystemService (class)"}. The [SystemServiceManager]{.idx key="SystemServiceManager"} creates it by
reflection with one argument, the context, calls `onStart()`, then `onBootPhase()` at each phase. The class also receives the life of the users: `onUserStarting()`,
`onUserUnlocking()` when the storage of the user is decrypted, `onUserStopped()`. The object that receives Binder calls is usually another class, an inner one that
extends the `Stub` generated by AIDL. Older services such as `ActivityManagerService` are themselves the `Stub`, and have a small inner class `Lifecycle` that extends
`SystemService`.

`onStart()` does as little as possible and publishes the service twice:

- `publishBinderService("power", binder)` gives it to `servicemanager`: every process can call it, so every method must check the permission of the
  caller ([chapter 24](#ch-binder));
- `publishLocalService(PowerManagerInternal.class, object)` puts a Java object in [LocalServices]{.idx key="LocalServices"}, a map from a class
  to an object. Only the code of the process can reach it. Such an interface checks nothing and can receive objects that Binder could not carry.

The methods of a manager class in an application, such as `PowerManager`, hide the first path. `SystemServiceRegistry` (`frameworks/base/core/java/android/app/`)
associates the name given to `getSystemService()` with a function that finds the Binder object and wraps it.

Our device has 192 objects of the first kind:

```console
# dumpsys system_server_dumper --list
SystemServer
SystemServiceManager
com.android.server.Watchdog
SystemServerInitThreadPool
# dumpsys system_server_dumper --name SystemServiceManager
Current phase: 1000
Current user not set!
1 target users: 0(full)
192 started services:
  com.android.server.security.FileIntegrityService
  com.android.server.pm.Installer
  ...
```

The manager reports a slow service: a call that lasts more than 50 ms writes a warning in the log, and we saw that all the durations are logged at the boot.

## Threads, locks and priorities {#sec-ss-threads}

### Who runs the code {#sec-ss-who}

A method of a service runs on one of three kinds of threads:

- a [Binder thread]{.idx key="Binder!threads of system_server"}, when another process calls it. The pool grows to 31 threads. A call that waits blocks one of them, and if all are blocked
  the whole system waits;
- a *handler thread*, when the work is posted in a message queue. Several are shared by all the services
  ([table](#tbl-ss-threads)), and the largest services have their own, such as `ActivityManager`, `PackageManager`, `OomAdjuster`;
- the main thread, for the boot phases and most broadcast receivers.

| Thread | Class | Nice | For |
|---|---|---|---|
| `system_server` (main) | | -2 | phases, receivers |
| `android.fg` | `FgThread` | 0 | short work that others wait for |
| `android.ui` | `UiThread` | -2 | dialogs and views of the system |
| `android.display` | `DisplayThread` | -3 | display and window operations |
| `android.anim`, `android.anim.lf` | `AnimationThread`, `SurfaceAnimationThread` | -4 | one step per frame |
| `android.io` | `IoThread` | 0 | input and output that must not wait too long |
| `android.bg` | `BackgroundThread` | 10 | everything that is not urgent |

: Shared threads of system_server. The priority was read on the device {#tbl-ss-threads}

`FgThread`, `UiThread` and the others declare whether input and output are allowed: a policy of `StrictMode` writes a warning if a thread that should not wait
reads a file. The main looper warns when a message takes more than 100 ms or waits for more than 200 ms.

### Locks {#sec-ss-locks}

Most of the state of a service is protected by one large lock. The [locks]{.idx key="system_server!locks"} of the activity manager (`mService`), of
the processes (`mProcLock`), and of the windows (`mGlobalLock`) are taken thousands of times per second by unrelated threads. Three mechanisms limit the damage:

- **Order.** Two threads that take two locks in opposite orders block each other for ever. `LockGuard.java` defines a fixed order: device policy, activities, processes,
  windows, media projection, display, storage, packages. A thread that holds a lock can only take one that comes later in the list. The check itself is too
  slow for production; the comments of the code and the names, such as the suffix `Locked` for a method that needs the lock, do the work.
- **[Priority boost]{.idx key="priority boost (system_server)"}.** A background thread that holds the lock of the windows would delay the thread that draws an animation.
  `ThreadPriorityBooster` raises the priority of a thread when it enters the critical section, and restores it when it leaves. The build inserts these calls
  automatically: the tool `lockedregioncodeinjection` rewrites the blocks `synchronized (mGlobalLock)` in the `.class` files, before D8
  (`services/core/Android.bp`).
- **Fewer calls while locked.** `system_server` must not wait for an application. Binder warns when it makes a call that is not `oneway`
  (`Binder.setWarnOnBlocking(true)` in `run()`), and the calls to applications are `oneway`.

A contention is visible in the event log. The next line of our boot says that the main thread waited 135 ms for a lock, and names the line of the source that waited and that
of the owner:

```text
dvm_lock_sample: [system_server,1,main,135,ActivityManagerService.java,15525,int ...bindS...
```

ART writes [dvm_lock_sample]{.idx key="dvm_lock_sample (event)"} for the waits longer than `dalvik.vm.lockprof.threshold` milliseconds, and for a proportion of the shorter ones.

## Asking for the state: dumpsys {#sec-ss-dumpsys}

Every Binder object has a method `dump(fd, args)`. [dumpsys]{.idx key="dumpsys"} looks for a service in `servicemanager`, calls this method, and copies the result. The text is written by the
service itself, into a pipe whose end it received in the transaction. The example `23-minidumpsys` does this in one page of C++:

```{.cpp include="23-minidumpsys/minidumpsys.cpp" snippet="dump"}
```

The second thread is needed because the service may be blocked, and it is precisely in this case that one runs `dumpsys`. The default limit is 10 seconds
per service.

A method `dump()` needs the locks of its service. To inspect a system that hangs, some services accept the option `-a` to print more, and most of them print
their options with `-h`:

```console
# dumpsys activity -h
# dumpsys -t 30 package org.example.app
# dumpsys --thread activity
Threads in use: 28/28
# dumpsys --pid SurfaceFlinger
714
```

The option `--thread` is useful for a system that is slow. It says how many Binder threads of the process work, compared with the number started.

The access is protected by `android.permission.DUMP`, that `shell` has. `dumpsys` without a name calls the 368 services one by one; a
[bug report]{.idx key="bugreport"} contains the result. Since dumps are used by tools and tests, some services also have a binary form, protocol buffers, with the option `--proto`.

## When system_server blocks {#sec-ss-watchdog}

A deadlock between two services does not stop the process. The screen would stay frozen for ever, without a crash. The
[Watchdog]{.idx key="Watchdog (system_server)"} (`services/core/java/com/android/server/Watchdog.java`) turns this into a restart.

It is a thread that checks others. At each round, it posts a message in the queues of the main thread, of the shared threads of the [table](#tbl-ss-threads) except the
background one, and of the threads that a service registered with `addThread()`, for example those of the activity and package managers. One more thread, `watchdog.monitor`, calls the
method `monitor()` of each large service, which only takes and releases the main lock. The one of `ActivityManagerService`:

```java
/** In this method we try to acquire our lock to make sure that we have not deadlocked */
public void monitor() {
    synchronized (mGlobalLock) { }
}
```

If a message is not processed, one of the threads is blocked. The delay is 60 seconds, multiplied by `ro.hw_timeout_multiplier`: 3 on the virtual device, so 180
seconds. The global setting
`system_server_watchdog_timeout_ms` replaces the 60 seconds, at once and without a restart; `dumpsys system_server_dumper --name com.android.server.Watchdog` prints the value in force.

```{.seq caption="A round of the Watchdog that ends badly" #fig-ss-watchdog}
participants: watchdog, blocked thread, init
watchdog -> blocked thread: message, or monitor()
watchdog: waits, a quarter of the delay at a time
== after 1/4 of the delay ==
watchdog: pre-watchdog: stacks in /data/anr and in the dropbox
== after the whole delay ==
watchdog: stacks again, event watchdog, kernel stacks with sysrq
watchdog: kills its own process
init -> init: the zygote died too: starts it again
```

We blocked the second device with `am hang --allow-restart`, which takes the lock of the activity manager. The first report came 55 seconds later:

```text
17:09:25.431  I Watchdog: WAITED_UNTIL_PRE_WATCHDOG
17:09:32.483  I DropBoxManagerService: add tag=system_server_pre_watchdog ... flags=0x6
```

We repeated the test later and waited until the end, 187 seconds after the lock was taken:

```text
18:11:32  /data/anr/anr_2026-12-24-18-11-32-497                pre-watchdog, after 45 s
18:11:39  dropbox: system_server_pre_watchdog
18:13:54.792  watchdog: Blocked in monitor com.android.server.am.ActivityManagerService on
              monitor thread (watchdog.monitor) for 187s
18:13:55  /data/anr/anr_2026-12-24-18-13-55-015
18:14:02  dropbox: system_server_watchdog
18:14:02.664  init: Service 'zygote' (pid 613) received SIGKILL
18:14:03.041  init: starting service 'zygote'...
18:14:04.349  boot_progress_system_run: 628280
18:14:07.418  boot_progress_enable_screen: 631350
```

Between the decision and the kill, seven seconds pass: the Watchdog writes the stacks first. For the user, the screen was frozen for more than three minutes, then
Android came back in five seconds. With the default multiplier, 1, the same defect freezes the screen for one minute.
The property `sys.system_server.start_count` is now 2.

The file in `/data/anr` contains the stacks of several hundred threads. The name in the message is the *victim*, a thread that waits. The useful one is at the end of the chain, and it is tedious to
look for it by hand: the stack of each blocked thread says `waiting to lock <0x0c5...> held by thread 12`, and so on. The example `23-lock-chain` follows these links:

```{.python include="23-lock-chain/lockchain.py" snippet="chain"}
```

```console
$ ./lockchain.py trace
"main" waits for org.example.locks.Locks$Activities, held by
  "binder" waits for org.example.locks.Locks$Packages, held by
    "slow" Sleeping at java.lang.Thread.sleep(Native method)
"left" waits for org.example.locks.Locks$Right, held by
  "right" waits for org.example.locks.Locks$Left, held by
    "left" again: DEADLOCK
```

In a real case, the last line often shows a Binder call to another process, `BinderProxy.transactNative`. The culprit is then on the other side, and the same trace file contains it: the
Watchdog also asks for the stacks of the HALs and of the native daemons that can block the framework (`NATIVE_STACKS_OF_INTEREST`).

## When system_server dies {#sec-ss-crash}

An exception that nobody catches ends `system_server`, as it would end an application. The handler `RuntimeInit.LoggingHandler` writes
`*** FATAL EXCEPTION IN SYSTEM PROCESS` with the stack, in the log and in the dropbox with the tag `system_server_crash`; a crash of its native code leaves a
tombstone ([chapter 61](#ch-debugging)). What follows is a chain reaction, prepared in two files:

1. The zygote is the parent, so it receives `SIGCHLD`. If the dead child is `system_server`, it kills itself: `Exit zygote because system server (pid 893) has terminated`
   (`core/jni/com_android_internal_os_Zygote.cpp`).
2. `init` sees the end of the service `zygote` and kills its process group, that is, every application. It executes the lines `onrestart`: `audioserver`, `cameraserver`, `media`,
   `netd` restart as well.
3. `init` starts the zygote again; the system goes through all the steps of this chapter.

On the second device, `kill -9` of the process gave this:

```text
17:10:41.678  init: Service 'zygote' (pid 635) received SIGKILL
17:10:41.924  init: starting service 'zygote'...
17:10:43.083  system_server_start: [2,268013,268013]
17:10:44.012  boot_progress_pms_ready: 268943
17:10:45.510  SystemServerTiming: StartServices took to complete: 2383ms
17:10:47.807  init: processing action (sys.boot_completed=1)
```

Six seconds, whereas the same services needed 8 seconds only to start at the first boot: the files are in the page cache and the packages did not change. The user sees the boot animation and
loses the state of the applications. The kernel, the HALs and the native daemons that are not in the list have not stopped, which is why this is also called a
[runtime restart]{.idx key="runtime restart"}, or a soft reboot.

::: tip
`sys.system_server.start_count` counts the starts since the boot. If it is greater than 1, look for the previous end in `dumpsys dropbox`, with the tags `system_server_crash`,
`system_server_watchdog` or `SYSTEM_TOMBSTONE`.
:::

A crash at each start would loop for ever. Three protections exist, from the softest to the hardest:

| Mechanism | Trigger | Action |
|----------------------|------------------------------|------------------------------|
| [Rescue Party]{.idx key="Rescue Party"} (module CrashRecovery) | 5 starts of `system_server` in 10 minutes | resets the configuration flags, restarts, resets the settings, at last asks for a factory reset |
| `critical` of the zygote service | several exits in the window of the property `zygote.critical_window.minute`; off by default | restarts in the bootloader, or `zygote-fatal` |
| fatal Watchdog | `framework_watchdog.fatal_count` timeouts in `fatal_window.second`, no USB cable, not on `user` builds | kernel panic, to obtain a complete dump |

: Protections against a loop of crashes {#tbl-ss-loops}

::: exercises
1. Run `dumpsys --thread` for ten services. Which processes answer, and why do all the services of `system_server` give the same numbers?
2. Find in `SystemServer.java` five services that a watch does not start, and one that only a watch starts. How would you remove a service from your product
   without changing this file?
3. Send `SIGQUIT` to `system_server` as root, and give the new file of `/data/anr` to `lockchain.py`. How many threads are blocked in a healthy system? Repeat while an application
   is being installed.
4. Read the start of `BatteryService`. What does it publish, on which phases does it act, and which thread runs its calls to the health HAL?
5. Write the line of `minidumpsys` that shows that the limit of time works. Hint: a process stopped with `SIGSTOP` does not answer.
6. A service of a manufacturer calls a HAL with a synchronous Binder call while it holds its lock, and `ActivityManager` calls this service. The HAL takes 70 seconds to answer. Describe what the user sees, what is in the dropbox, and two
   ways to correct the design.
7. Why does the zygote kill itself instead of forking a new `system_server`?
:::
