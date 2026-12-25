# Activities, Processes, and the Activity Manager {#ch-am}

An Android application has no `main()` that it controls. The system decides when its process
starts, which of its components run, how much processor time it receives, and when it dies.
This chapter answers three questions: what happens between a tap on an icon and the first
image, how does the system decide which process is important, and what does it do when a process
does not answer. The code is in `frameworks/base/services/core/java/com/android/server/`, in
the packages `am` (processes, services, broadcasts, providers) and `wm` (activities, tasks,
windows). Chapter 25 continues with the memory, chapter 27 with the windows.

## Two services for four components {#sec-am-overview}

An application is a set of components, declared in its manifest: activities, services, broadcast
receivers and content providers ([chapter 4](#ch-apps)). Two system services manage them:

- `ActivityManagerService`, *AMS*[]{.idx key="ActivityManagerService"}, service `activity`:
  processes, services, broadcasts, providers, errors.
- `ActivityTaskManagerService`, *ATMS*[]{.idx key="ActivityTaskManagerService"}, service
  `activity_task`: activities and tasks. It was split from the first one in Android 10, and it
  shares the lock of the window manager, because an activity is also a container of windows.

| Class | Package | Work |
|----------------------|----|---------------------------------------------------|
| `ActiveServices` | am | started, bound and foreground services |
| `BroadcastQueueImpl` | am | queues of broadcasts, one for each process |
| `ContentProviderHelper` | am | publication and lookup of providers |
| `ProcessList` | am | start of processes, list in order of use, table of adjustments |
| `ProcessRecord` | am | everything known about one process |
| `psc.OomAdjusterImpl` | am | importance of each process |
| `CachedAppOptimizer`, `Freezer` | am | compaction and freezer |
| `AppErrors`, `AnrHelper` | am | crashes and applications that do not respond |
| `ActivityStarter` | wm | from an `Intent` to a task and an `ActivityRecord` |
| `ActivityTaskSupervisor` | wm | starts the process or the activity, timeouts of the launch |
| `RootWindowContainer` | wm | root of the tree of displays, tasks and windows |
| `TransitionController` | wm | animations between two states, run by the shell |

: Main classes behind the activity manager {#tbl-am-classes}

In both directions the calls are asynchronous where it matters. The application calls
`IActivityManager` and `IActivityTaskManager`. The server answers through `IApplicationThread`,
an interface that each process gives when it attaches: `bindApplication()`,
`scheduleTransaction()`, `scheduleReceiver()`... All its methods are `oneway`, so that a blocked
application cannot block the server.

### Tasks and containers {#sec-am-tasks}

A *task*[]{.idx key="Task (activities)"} is a stack of activities that the user sees as one
entry in the overview of recent applications. Tasks are in a tree with the displays and the
windows. This is a part of `dumpsys activity containers`, after we removed the attributes:

```
ROOT
  Display 0 name="Built-in Screen"
    Leaf:36:36                               rounded corners
    WindowedMagnification:0:31
      OneHanded:0:23
        Leaf:17:19                           NotificationShade
        Leaf:15:15                           StatusBar
        AppZoomOut:2:14
          ImePlaceholder:13:14               InputMethod
          DefaultTaskDisplayArea
            Task=150
              ActivityRecord org.example.baseline/.ViewsActivity
            Task=1 type=HOME
              Task=8
                ActivityRecord com.android.launcher3/...QuickstepLauncher
            Task=5(SplitRoot)
              Task=7(side)   Task=6(main)
        Leaf:1:1                             wallpaper
```

The nodes with a name and two numbers are *display areas*[]{.idx key="Display area"}: groups of
layers to which one feature applies, for example the one-handed mode that moves everything from
layer 0 to 23. Tasks live in a `TaskDisplayArea`. A task can contain tasks: this is how the
split screen is made. On a product with a fixed screen, a policy can add its own areas
(`DisplayAreaPolicy`); [chapter 34](#ch-windows) describes the tree.

The attributes `launchMode` and `taskAffinity` of the manifest, and the flags of the `Intent`
(`FLAG_ACTIVITY_NEW_TASK`, `FLAG_ACTIVITY_CLEAR_TOP`...), decide in
`ActivityStarter.startActivityInner()` if an activity goes on top of the task of the caller, in
a new task, or if an existing instance receives `onNewIntent()`.

## From the tap to the first image {#sec-am-launch}

[Figure](#fig-am-launch) shows a *cold start*[]{.idx key="Cold start"}: the process does not exist.

```{.seq caption="Cold start of an activity" #fig-am-launch}
participants: Launcher, system_server, zygote, New process, SurfaceFlinger
Launcher -> system_server: startActivity(Intent)
system_server: resolve, check, choose the task
system_server --> Launcher: schedule onPause()
system_server -> zygote: start process
zygote -> New process: fork, specialize
system_server -> SurfaceFlinger: starting window
New process -> system_server: attachApplication()
system_server --> New process: bindApplication()
New process: providers, Application.onCreate()
system_server --> New process: scheduleTransaction(launch, resume)
New process: onCreate(), onStart(), onResume()
New process -> system_server: addWindow, relayoutWindow
New process -> SurfaceFlinger: first buffer
New process -> system_server: finishDrawing
system_server: the transition can end
```

The steps, with the functions:

1. The caller goes through `Instrumentation.execStartActivity()`, and Binder, to
   `ActivityTaskManagerService.startActivity()`.
2. `ActivityStarter.execute()` resolves the `Intent` with the package manager, then
   `executeRequest()` checks permissions, and if the caller may start an activity at all when it
   is in the background (class `BackgroundActivityStartController`). The log gives the reason:
   `BAL_ALLOW_ROOT_UID`, `BAL_ALLOW_VISIBLE_WINDOW`, or a block.
3. `startActivityInner()` finds or creates the task, and a *transition* begins. The previous
   activity is paused. The server waits 500 ms at most for the end of `onPause()`
   (`PAUSE_TIMEOUT` in `ActivityRecord`), then it continues without it.
4. `ActivityTaskSupervisor.startSpecificActivity()` looks for the process. If there is one, it
   goes to step 7. If not, AMS sends a request to zygote on another thread
   ([chapter 29](#ch-zygote)). The event `am_proc_start` comes when the zygote has answered
   with the pid.
5. Meanwhile, the system UI shows a *starting window*[]{.idx key="Starting window"} (splash
   screen), made with the icon and the colors of the theme.
6. The new process runs `ActivityThread.main()` and calls `attachApplication()`
   (`am_proc_bound`). The server answers with `bindApplication()`. The process loads its code,
   creates the content providers of the application, then the `Application` object. **Providers
   start before `Application.onCreate()`**: many libraries use a provider for this reason, and
   each of them makes the start longer.
7. `realStartActivityLocked()` sends a `ClientTransaction`[]{.idx key="ClientTransaction"}: a
   list of items, `LaunchActivityItem` and the final state, `ResumeActivityItem`. In the process,
   `TransactionExecutor` calls `onCreate()`, `onStart()`, `onResume()`.
8. The first `ViewRootImpl` measures and draws the views, and gives a buffer to SurfaceFlinger
   ([chapter 40](#ch-graphics)). The server writes the line `Displayed`.

### A real launch, with its times {#sec-am-times}

We start our small application of `examples/24-process-states` with `am start -W`. This is the
log of one start, with the interesting lines only:

```
17:39:13.239  885 I ActivityTaskManager: START u0 {... cmp=org.example.states/.Life$Screen}
              with LAUNCH_MULTIPLE from uid 0 ... (BAL_ALLOW_ROOT_UID) result code=0
17:39:13.284  627 D Zygote  : Forked child process 23229
17:39:13.296  885 D WindowManager: setClientSurface Surface(name=VRI-Splash Screen ...
17:39:13.346  885 I am_proc_bound: [0,23229,org.example.states]
17:39:13.368 23229 I States  : Provider.onCreate at 15 ms
17:39:13.369 23229 I States  : Application.onCreate at 16 ms
17:39:13.370  885 I wm_restart_activity: [0,186331200,138,org.example.states/.Life$Screen]
17:39:13.393 23229 I States  : Activity.onCreate at 40 ms
17:39:13.496 23229 I States  : Activity.onResume at 143 ms
17:39:14.127  885 I ActivityTaskManager: Displayed org.example.states/.Life$Screen
              for user 0: +914ms
```

Since Android 15, the system keeps the times of the last starts, and the application can read
them with `ActivityManager.getHistoricalProcessStartReasons()`. `dumpsys activity start-info
PACKAGE`[]{.idx key="ApplicationStartInfo"} prints them with a number for each step:

```
startupState=2 reason=START ACTIVITY startType=COLD launchMode=0 wasForceStopped=true
timestamps: 0=4895065219605 1=4895111927776 2=4895226814668 3=4895205321200
            4=4895979237992 6=4895424357805 7=4895986174504
```

The numbers are the constants `START_TIMESTAMP_*` of `ApplicationStartInfo`: 0 launch, 1 fork,
2 `Application.onCreate()`, 3 `bindApplication()`, 4 first frame, 5 fully drawn (only if the
application calls `reportFullyDrawn()`), 6 first frame of the thread that renders, 7 end of the
composition. The unit is the nanosecond. [Figure](#fig-am-times) combines both sources.

```{.gantt caption="The same start, in milliseconds after the request" end="1000" step="100" #fig-am-times}
system_server, decision: 0-47
fork and specialization: 47-133
starting window visible: 83-914
bindApplication, code: 133-155
provider, Application: 155-180
onCreate to onResume: 180-283
first frame prepared: 283-359
first frame drawn: 359-914
```

More than half of the time is after the first frame is prepared. On this virtual device, the
drawing is done by SwiftShader, a renderer that runs on the processor (`dumpsys SurfaceFlinger |
grep GLES`), and the host is shared. Seven starts in a row gave between 914 ms and 3401 ms, with
a median of 1494 ms. So the numbers of this section show the order of the steps; they do not say
how fast Android 17 is. [Chapter 63](#ch-performance) explains how to measure a start correctly.

`am start -W` also prints `LaunchState`. When the process is still there, but the activity must
be created again, the start is *warm*. When the activity is still in memory, it is *hot*. On the
same device, with the same application: `COLD` 1494 ms, `WARM` 336 ms, `HOT` 82 ms (the last two
are single runs). The first job of the memory management is thus to keep processes that will be
used again.

::: {.history title="From the 2014 course"}
In Android 4.4, the package `am` did everything: `startActivity()` in the launcher,
a Binder call to `ActivityManagerService`, a socket to zygote, `attachApplication()`, then
`scheduleLaunchActivity()`. The order of the steps did not change. The activities moved to the
package `wm`, a call for each life cycle step was replaced by the `ClientTransaction` (Android 9),
the windows of an activity are part of the same tree, and the animations moved to the system UI
process (*shell transitions*). The end of the old walkthrough is still true: `makeVisible()`
calls `WindowManager.addView()`, which creates a `ViewRootImpl`, whose `performTraversals()`
calls `relayoutWindow()` to receive a surface.
:::

## The importance of a process {#sec-am-importance}

The system never asks an application if it can be killed. It computes, for each process, a number
that says how much the user would notice. `OomAdjusterImpl.computeOomAdjLSP()` looks at the
components in the process, and produces four values:

- `oom_score_adj`[]{.idx key="oom\_score\_adj"}, from -1000 to 1001. The kernel and `lmkd` use it
  to choose a victim: the highest first.
- The *process state*[]{.idx key="Process state"} (`procState`), a number from 0 (persistent) to
  19 (cached, empty). The other services use it: jobs, alarms, network rules, location.
- The scheduling group: which processors the process can use (cpuset), and with what priority.
- The *capabilities*: letters such as `L` (location), `C` (camera), `M` (microphone), `N`
  (network), that say what the process may use in this state.

| Value | Constant (`psc/Constants.java`) | A process with... |
|---:|--------------------------|-----------------------------------------------|
| -1000 | `NATIVE_ADJ` | native daemons, not managed by AMS |
| -900 | `SYSTEM_ADJ` | `system_server` |
| -800 | `PERSISTENT_PROC_ADJ` | `android:persistent` applications |
| -700 | `PERSISTENT_SERVICE_ADJ` | a service bound by the system with a strong flag |
| 0 | `FOREGROUND_APP_ADJ` | the activity on top, a receiver or a service callback in progress |
| 50 | `PERCEPTIBLE_RECENT_FOREGROUND_APP_ADJ` | a foreground service, on top less than 15 s ago |
| 100 | `VISIBLE_APP_ADJ` | an activity visible but not on top |
| 200 | `PERCEPTIBLE_APP_ADJ` | a foreground service, for example music |
| 225, 250 | `PERCEPTIBLE_MEDIUM_APP_ADJ`, `_LOW_` | short services, urgent jobs |
| 300 | `BACKUP_APP_ADJ` | a backup in progress |
| 400 | `HEAVY_WEIGHT_APP_ADJ` | a "heavy" application |
| 500 | `SERVICE_ADJ` | a started service, for 30 minutes |
| 600 | `HOME_APP_ADJ` | the launcher |
| 700 | `PREVIOUS_APP_ADJ` | the application used just before, for 60 s |
| 800 | `SERVICE_B_ADJ` | old started services |
| 900-999 | `CACHED_APP_MIN_ADJ`, `_MAX_` | nothing to do: kept only to start faster |

: Importance levels in Android 17 {#tbl-am-adj}

`dumpsys activity lru` prints one line for each process, in the order of the last use:

```
#49: fg     TOP  LCMNFUATI 3062:com.android.launcher3/u0a84 act:activities|recents
#47: cch    CAC  --------- 7799:org.example.states/u0a220 act:activities|recents
#45: cch +5 CEM  --------- 3514:com.android.keychain/1000
# 5: pers   PER  LCMNFUATI 2934:com.android.phone/1001
# 0: sys    PER  LCMNFUATI 885:system/1000
```

The columns are the level with its offset, the process state (`TOP`; `CAC` is cached with an
activity, `CEM` cached and empty), the capabilities, the process, its UID.

### Importance goes through bindings {#sec-am-bindings}

A service that works for a visible application must not be killed. So the importance of a client
goes to the servers it uses ([figure](#fig-am-adj)). The rule for a plain binding: the service
receives the value of its client, but not better than 100. A provider in use can reach 0. The
flags of `bindService()` change this rule. `BIND_WAIVE_PRIORITY` says "do not count me".
`BIND_NOT_PERCEPTIBLE` limits the service to 250. `BIND_ABOVE_CLIENT` and `BIND_IMPORTANT` give
the value of the client itself.

![How the importance goes from clients to servers](figures/ch24-adj.pdf){#fig-am-adj width=88%}

The graph can have cycles, and a change of one process can change many others.
`OomAdjusterImpl` keeps the processes in lists sorted by state and by value, and visits only
those that a change can reach. The package `psc` (*process state controller*) is new in this
form: its `README.md` calls it work in progress, and a second implementation,
`ProcStateController`, is compared with the first when tracing is enabled.

::: warning
Do not look for "my application is killed" bugs in the memory first. Look at the state: a
process with no visible activity, no foreground service and no client is *cached*. It may be
frozen after 10 seconds and killed at any moment, and this is correct.
:::

### An experiment {#sec-am-experiment}

`examples/24-process-states` contains an application with one component of each kind, and a
script that reads three files in a loop: `oom_score_adj` and `cpuset` in `/proc`, and
`cgroup.freeze` in the cgroup of the process. A second script plays a scenario. This is the
output of the test, with our remarks:

```
17:36:39.650  -- start the activity
17:36:39.883     0  /top-app           0      on the screen
17:36:42.601  -- button HOME
17:36:42.817   200  /foreground        0      the activity is pausing
17:36:43.372   700  /background        0      "previous" application
17:36:49.673  -- start a service
17:36:49.748     0  /background        0      onStartCommand() runs
17:36:49.865   700  /background        0      the started service adds nothing
17:36:51.775  -- make it a foreground service
17:36:52.014    51  /foreground        0      recently on top, short service
17:36:54.933  -- stop the service
17:36:55.120   700  /background        0
17:36:57.102  -- open another application, then wait
17:37:05.723   900  /background        0      cached
17:37:15.652   900  /background        1      frozen, 10 s later
17:37:16.058  -- send a broadcast
17:37:16.157   900  /background        0      thawed for the receiver
```

Three facts are worth a second look.

- The started service does not raise the process to 500, although it is in the
  [table](#tbl-am-adj). The code explains it: a process that has already shown an activity is
  expected to be large, so it goes to the cached list at once (`cch-started-ui-services`).
- Between two readings (50 ms), a state can be missed. In some runs the value 0 during the
  callback does not appear.
- During `onReceive()` the value should be 0. In this run the script did not see it, in another
  one it did. The callback lasts less than a reading.

`am` can also show the state of an application from the outside: `am get-uid-state UID`, `am
watch-uids`, and `dumpsys activity processes PACKAGE`, with the reason in the field `adjType`.

### Persistent processes {#sec-am-persistent}

An application of the system image can declare `android:persistent="true"`[]{.idx key="Persistent
application"}. AMS starts it in `startPersistentApps()`, before the end of the boot, gives it
the value -800, and starts it again when it dies (`cleanUpApplicationRecordLocked()`). On our
device there are five: the system UI, the telephone, NFC, the secure element and the network
stack. The attribute is ignored for an application that is not in the
system image (`ScanPackageUtils`). Applications that work before the
first unlock add `android:directBootAware="true"`; the persistent applications that do not have
it start after the unlock.

Use it with care: the memory of a persistent process is never given back. If the application is
only needed when something happens, a service bound by the system (as for keyboards and
notification listeners) or a job is a better choice.

::: {.history title="From the 2014 course"}
The slide on persistent applications is still correct. The next one, on `coreApp="true"`,
changed: the attribute still exists and still marks packages in the package manager, but the
"only core applications" start of `SystemServer`, used to ask for the password of a device with
full disk encryption, has gone with this kind of encryption. Direct boot replaced it
([chapter 48](#ch-security)).
:::

## Services, broadcasts and providers {#sec-am-components}

### Services {#sec-am-services}

A service is *started* (`startService()`), *bound* (`bindService()`), or both. AMS keeps a
`ServiceRecord` for each, visible with `dumpsys activity services`. Two rules limit the work in
the background:

- An application in the background cannot start a plain service. It can receive a *job*, or start
  a foreground service if one of the exemptions applies [@android-fgs-restrictions].
- A *foreground service*[]{.idx key="Foreground service"} shows a notification and must declare
  a type. After `startForegroundService()`, the service has 30 seconds to call
  `startForeground()`. If it does not, the system declares an error and the application crashes.

| Type | Limit | Example |
|------------------------|------------|-----------------------------------------|
| `mediaPlayback` | none | music |
| `phoneCall`, `microphone`, `camera` | none | call, recorder |
| `location` | none | navigation |
| `connectedDevice` | none | watch, OBD adapter, USB |
| `mediaProjection` | none | recording of the screen |
| `health`, `remoteMessaging` | none | sport, messages of another device |
| `dataSync`, `mediaProcessing` | 6 hours | copy, conversion of a video |
| `shortService` | 3 minutes | end of an action, no permission needed |
| `fileManagement` | none | file manager |
| `systemExempted` | none | reserved to the system and some roles |
| `specialUse` | none | anything else, with a justification for the store |

: Types of foreground services (`ServiceInfo.FOREGROUND_SERVICE_TYPE_*`) {#tbl-am-fgs}

After the limit, the service receives `onTimeout()` and must stop [@android-fgs-timeout]. On an
embedded product with its own application, the usual need, "my code always runs", has three
answers: a persistent application, a native daemon ([chapter 23](#ch-daemons)), or a service
bound by one of your own system components.

When a process with a started service dies, `START_STICKY` asks AMS to create the service again:
after 1 second, then the delay is multiplied by 4 each time it dies too soon.

### Broadcasts {#sec-am-broadcasts}

A broadcast is an `Intent` delivered to receivers, either declared in a manifest or registered by
running code (`registerReceiver()`). Since Android 14, the queue is organized by receiving
process, no longer by broadcast[]{.idx key="Broadcast!queue"}. The class is
`BroadcastQueueImpl`, and `BroadcastQueue.md` in the source directory describes it.

Each process has a `BroadcastProcessQueue` with its own list and a time, `runnableAt`. At most
four processes (`bcast_max_running_process_queues`) receive broadcasts at the same time on our
device, and only one of them can be a cold start. The function `updateRunnableAt()` chooses the
time:

| Situation of the receiving process | Delay |
|---------------------------------------------------|----------------------|
| broadcast with `FLAG_RECEIVER_FOREGROUND` or from a user action | -120 s (urgent) |
| process in the foreground, or persistent | -120 s |
| ordered broadcast, alarm, receiver in the manifest | 0 |
| normal case | +500 ms |
| process cached | +120 s, or no limit |
| more than 256 broadcasts wait | 0 |

: Delay before the delivery of a broadcast {#tbl-am-bcast}

A negative delay moves the queue in front of the others. "No limit" is for broadcasts that can
wait: a cached process receives them when it becomes active, and a newer one replaces the older
one if the sender asked for it (`BroadcastOptions`). These rules exist for the battery: a change
of the network state no longer wakes all applications.

`dumpsys activity broadcasts` prints the queues, with the reason:

```
a796721 3675:android.process.acore/u0a21 not runnable because INFINITE_DEFER
```

Most implicit broadcasts do not reach the receivers declared in manifests since Android 8; the
exceptions, such as `BOOT_COMPLETED`, are documented [@apps-broadcasts]. From the shell, `am
broadcast -n PACKAGE/.RECEIVER` is explicit, so it always works.

### Content providers {#sec-am-providers}

A client that opens a provider asks AMS for it. If the process of the provider does not run, AMS
starts it, and the client waits. The provider has 10 seconds, multiplied as explained below, to
publish itself. Then the client talks to it directly by Binder. The connection links the two
processes: **if the provider dies, the clients that hold a stable reference are killed too**, with
the reason `DEPENDENCY DIED`. This is a frequent explanation for the death of a healthy
application. The command `content` of the shell calls providers:

```sh
content query --uri content://settings/global --where "name='airplane_mode_on'"
content call --uri content://org.example.states --method hello
```

## When an application does not respond {#sec-am-anr}

*ANR*[]{.idx key="ANR"} means "application not responding". Each request to an application has a
timer in the server; if the answer does not come, the application is reported.

| Kind (`TimeoutRecord`) | Limit | Condition |
|----------------------------|--------------|----------------------------------------|
| input, window unresponsive | 5 s | an event not finished by the window |
| input, no focused window | 5 s | an event, and no window to receive it |
| broadcast | 10 s or 60 s | foreground or background broadcast |
| service callback | 20 s or 200 s | caller in the foreground or not |
| `startForeground()` | 30 s + 10 s | not called in time |
| short service | 3 min + 10 s | not stopped after `onTimeout()` |
| `bindApplication()` | 15 s | start of the process not finished |
| provider | 10 s | not published (the process is killed) |
| job | 8 s | `onStartJob()` or `onStopJob()` |

: Timers of the activity manager {#tbl-am-anr}

Most of these values are multiplied by the property `ro.hw_timeout_multiplier`[]{.idx
key="Property!ro.hw\_timeout\_multiplier"}, for slow or virtual devices. On ours it is 3, so the
limit for the input is 15 seconds. We blocked the main thread for 40 seconds and touched the
screen:

```sh
am start -n 'org.example.states/.Life$Screen' --ei block 40000
input tap 300 600
```

```
17:33:31.230  885 W InputDispatcher: Window a15359e org.example.states/...Life$Screen
              is unresponsive: ... Waited 15000ms for FocusEvent(hasFocus=true, ...)
17:33:31.247  885 I am_anr  : [0,10484,org.example.states,816430660,...
17:33:33.272  885 E ActivityManager: ANR in org.example.states (org.example.states/.Life...)
17:33:33.272  885 E ActivityManager: PID: 10484
17:33:33.272  885 E ActivityManager: Load: 4.5 / 4.55 / 3.19
17:33:33.274  885 D ActivityManager: Completed ANR of org.example.states in 2038ms
```

Note the event: not our touch, but the change of the focus, sent before. The dispatcher
(native code, [chapter 34](#ch-windows)) waits for an answer to each event it sends.

Between the two groups of lines, `AnrHelper` collected the evidence. It sends the signal 3 to the
processes of interest: the application, `system_server`, the persistent processes, the last used
ones and some native processes. Each one writes the stacks of its threads. All goes to one file,
`/data/anr/anr_DATE`[]{.idx key="File!/data/anr"}, which begins with the subject. The first
question is always: what does the thread `main` do?

```
"main" prio=5 tid=1 Sleeping
  | sysTid=10484 nice=-10 cgrp=top-app sched=0/0 handle=0x7bb9c003e038
  | state=S schedstat=( 92855226 89483332 140 ) utm=2 stm=6 core=1 HZ=100
  at java.lang.Thread.sleep(Native method)
  - sleeping on <0x0d3a9ae0> (a java.lang.Object)
  ...
  at android.os.SystemClock.sleep(SystemClock.java:141)
```

Then the user sees a dialog if the application is visible; if not, the process is killed without
a word. Typical causes: disk or network access in the main thread, a lock held by another thread
(the trace says which one: `- waiting to lock <...> held by thread N`), a synchronous Binder call
to a blocked process, or simply a device with no free processor time. Look at the line `Load` and
at the processor use after it before you accuse the application.

### Crashes, and why a process ended {#sec-am-exit}

An uncaught exception goes to `ActivityManager.handleApplicationCrash()`, a native crash to
`debuggerd` ([chapter 61](#ch-debugging)), which informs AMS. If an application crashes twice in
less than two minutes (`min_crash_interval`), AMS marks it as *bad* and does not start its
services again until the user opens it.

AMS keeps the last ends of the processes of each package, with the reason, the importance at this
time and the memory. An application reads its own records with
`getHistoricalProcessExitReasons()`[]{.idx key="ApplicationExitInfo"}. `examples/24-exit-info`
makes a summary for the whole device:

```
$ adb shell dumpsys activity exit-info | ./exitinfo.py
  43  USER REQUESTED (FORCE STOP): com.android.calendar com.android.dialer ...
   2  APP CRASH(EXCEPTION): org.example.cross
   2  APP CRASH(NATIVE): com.android.settings
   2  EXIT_SELF: WebViewLoader-x86_64 com.android.bluetooth
   2  OTHER KILLS BY SYSTEM (ISOLATED NOT NEEDED): org.example.baseline
   2  STATE CHANGE: android.ext.services com.android.devicelockcontroller
   1  EXCESSIVE RESOURCE USAGE (EXCESSIVE CPU USAGE): org.example.cross
  54  ends
```

This is the first command to run on a device that comes back from a customer.

## Cached processes and the freezer {#sec-am-freezer}

A cached process is only an optimization: its memory is a cache for the next start. It must cost
nothing else. When a process stays cached for 10 seconds (`freeze_debounce_timeout`), the
*freezer*[]{.idx key="Freezer"} writes 1 in `cgroup.freeze` of its cgroup, and the kernel stops
giving it processor time [@android-freezer]. Threads, timers, everything stops. The events
`am_freeze`, `am_unfreeze` and `am_compact` tell the story of our application:

```
17:32:28.979 I am_freeze: [7799,org.example.states]
17:32:29.304 I am_compact: [7799,org.example.states,ANON,166828,115360,50576,0,...
17:32:35.109 I am_unfreeze: [7799,org.example.states,3]
17:32:45.117 I am_freeze: [7799,org.example.states]
```

Just after the freeze, AMS asks the kernel to compact the memory of the process: here the anonymous
pages went to the compressed swap. [Chapter 32](#ch-memory) explains this step.

A frozen process cannot answer a Binder call. The driver knows it: an asynchronous call waits in a
buffer, and a synchronous call fails. AMS then **kills the frozen process** (reason `FREEZER`),
because a caller got an error instead of an answer. For a system service the rule is: never keep a
synchronous callback to applications; use `oneway` interfaces, or a `RemoteCallbackList` with a
policy for frozen processes ([chapter 24](#ch-binder)).

The state is easy to observe and to change:

```sh
dumpsys activity | grep "Apps frozen:"
am freeze org.example.states          # and am unfreeze, am isfrozen
dumpsys activity settings | grep freeze
```

## The am command {#sec-am-cookbook}

`am`[]{.idx key="Command!am"} is a script that calls `cmd activity`; the code is in
`ActivityManagerShellCommand`. The most useful forms:

| Command | Effect |
|--------------------------------------|----------------------------------------|
| `am start -W -n PKG/.Activity` | start, wait, print the times |
| `am start -a ACTION -d URL` | start by action and data |
| `am start -S ...`, `-D`, `--display N` | stop first; wait for the debugger; other display |
| `am start --ei n 3 --es s text --ez b true` | extras: integer, string, boolean |
| `am start-foreground-service -n PKG/.Service` | start a service |
| `am broadcast -a ACTION -p PKG` | send a broadcast to one package |
| `am force-stop PKG` | kill everything, cancel alarms and jobs |
| `am kill PKG` | kill only if the processes are cached |
| `am crash PKG` | throw an exception in the application |
| `am hang` | block the system server, to test the watchdog |
| `am instrument -w PKG/RUNNER` | run the tests ([chapter 64](#ch-testing)) |
| `am dumpheap PKG FILE` | write a heap dump |
| `am profile start PKG FILE` | record a profile |
| `am send-trim-memory PKG LEVEL` | call `onTrimMemory()` |
| `am set-standby-bucket PKG rare` | limit jobs and alarms ([chapter 35](#ch-power)) |
| `am switch-user N`, `am get-current-user` | users |
| `am wait-for-broadcast-idle` | wait until the queues are empty, for scripts |
| `am memory-limiter status` | limits of memory ([chapter 32](#ch-memory)) |

: Cookbook of the command `am` {#tbl-am-cookbook}

::: warning
A package that was never started, or that was stopped with `force-stop`, is in the *stopped
state*: it receives no broadcast, not even `BOOT_COMPLETED`, until something starts one of its
components. The first surprise comes after `adb install` and a reboot. The second one is for the
builder of a product: applications of the system image that have a launcher icon are also stopped at the first boot
(`config_stopSystemPackagesByDefault`, true by default). To exempt yours, add
`<initial-package-state package="org.example.opal" stopped="false"/>` to a file of `/etc/sysconfig`.
:::

::: exercises
1. Run `examples/24-process-states/scenario.sh`. Which importance would the process have, after the
   button HOME, if the application had a widget on the home screen? Check with `dumpsys activity
   lru` for a real widget.
2. Write a scenario where the started service gives 500. Which method of the class `Life` must
   not run before?
3. Block the receiver of the example for 100 seconds with `am broadcast --ei block 100000 -n
   ...`. After how long does the ANR come, and why is it not 60 seconds? Which reason does
   `dumpsys activity exit-info` give?
4. Add a second provider with a `Thread.sleep(1000)` in `onCreate()`. By how much do the values of
   `am start -W` change? What does this say about libraries that initialize themselves?
5. Use `am freeze` on an application, then call its provider with `content call`. What happens to
   the process, and why?
6. A device returns with "the application closes by itself". List the commands you run, in order,
   and what each one would exclude.
7. Your application must react in less than 100 ms to a message of a vehicle bus, even when it is
   not visible. Compare a persistent application, a foreground service of type `connectedDevice`,
   and a native daemon.
:::
