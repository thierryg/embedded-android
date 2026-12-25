# Power, Alarms, Jobs, and Time {#ch-power}

A phone spends most of its life in a pocket, with its processor stopped. Android must decide, many
times per hour, whether the system may sleep, who may wake it, and what may run then. This chapter
follows this decision from an application to the file `/sys/power/state`, then explains the
services that group the work of the applications (alarms, jobs, Doze, standby buckets), those that
measure energy and temperature, and the one that sets the clock. A product without a battery does
not escape this subject: the same services decide when its background work runs.

## Sleep by default {#sec-power-suspend}

A desktop Linux stays awake until something asks it to sleep. Android has the opposite rule, called
[opportunistic suspend]{.idx key="suspend!opportunistic"}: as soon as the display is off and nobody
holds a [wake lock]{.idx}, the whole system is suspended to RAM. The processes do not see it: they are frozen
in the middle of an instruction and continue later, when an interrupt wakes the processor.

The program that suspends the device is a small native daemon, the [suspend service]{.idx key="suspend!service (SystemSuspend)"}
(`/system/bin/hw/android.system.suspend-service`, sources in `system/hardware/interfaces/suspend`).
It publishes three interfaces; the first one is in the package `android.system.suspend`:

| Service | Interface | Used by |
|:------------------------------------------|:-----------------------------|:---------------------------|
| `ISystemSuspend/default` | `acquireWakeLock()` | HALs, `system_server`, daemons |
| `suspend_control` | callbacks of wake-ups and wake locks | battery statistics, Bluetooth |
| `suspend_control_internal` | `enableAutosuspend()`, statistics | `system_server`, `dumpsys` |

: The three faces of the suspend service {#tbl-power-suspend}

The first one is a stable AIDL interface, because vendor code uses it: it is in the compatibility
matrix like a HAL, although the program is in the system partition. Its heart is one thread, in
`SystemSuspend::initAutosuspendLocked()`, which repeats four steps:

```{.seq caption="One turn of the autosuspend loop" #fig-power-loop}
participants: Clients, Suspend service, Kernel, Wake-up source
Suspend service -> Kernel: read /sys/power/wakeup_count
Kernel --> Suspend service: 17097 (blocks while an event is in progress)
Clients -> Suspend service: IWakeLock.release()
Suspend service: waits until the counter of wake locks is 0
Suspend service -> Kernel: write 17097 to wakeup_count
Kernel: refuses if another event has arrived
Suspend service -> Kernel: write "mem" to /sys/power/state
Kernel: freezes the tasks, suspends the devices
Wake-up source -> Kernel: interrupt
Kernel --> Suspend service: write() returns
Suspend service -> Clients: notifyWakeup(success, reasons)
```

The first and the third step close a race. Without them, a key pressed after the check of the wake locks but
before the write to `state` would be handled only at the next wake-up. The kernel counts the wake-up
events; to write back the number that one has read means "sleep, unless something has happened
since". When the attempt fails, or when a device refuses to sleep, the daemon waits 100 ms before
the next one, then twice as long each time, up to one minute, so that a driver that keeps the
system awake does not also keep a processor busy.

On the virtual device, `/sys/power/state` accepts `freeze standby mem disk`, and there is no file
`autosleep`: the kernel can do this loop itself (`CONFIG_PM_AUTOSLEEP`), but Android does not use it
any more.

::: {.history title="From the 2014 course"}
The slides presented wake locks as an addition of Android to the kernel, with `wake_lock()` in the
drivers and `/sys/power/wake_lock` for the programs; the Java service wrote to this file. Drivers
now use the wake-up sources of the standard kernel (`pm_stay_awake()`), and programs call the
suspend service. The file still exists, for old vendor code and to show a lock during the
debugging.
:::

### Two kinds of lock {#sec-power-locks}

A lock of the kernel and a lock of the suspend service do not end in the same way. This is our
client of the service:

```{.cpp include="28-power/wakelock.cpp" snippet="service"}
```

The returned `IWakeLock` is a Binder object. If the program dies, the driver destroys the last
reference, the destructor runs in the daemon, and the lock is released. The name written in
`/sys/power/wake_lock` stays until a program writes it in `wake_unlock`: a crash at the wrong time
empties the battery. The test of the example kills the first client and shows the difference
(`examples/28-power`):

```console
# dumpsys suspend_control_internal --wakelocks     (columns removed)
 | NAME                          | PID   | TYPE   | STATUS   | ACTIVE COUNT | TOTAL TIME |
 | opal_dead                     | 19379 | Native | Inactive |            1 |     1004ms |
 | PowerManagerService.WakeLocks |   885 | Native | Inactive |          164 |   104841ms |
 | PowerManager.SuspendLockout   |   885 | Native | Active   |            1 |  1831737ms |
 | [timerfd]                     |   --- | Kernel | Inactive |           98 |       92ms |
```

This table is the first thing to read when a device does not sleep. The lines "Kernel" are the
wake-up sources of `/sys/class/wakeup`; the lines "Native" are the clients of the service.
`dumpsys suspend_control_internal --wakeups` gives the reasons of the wake-ups, and
`--suspend_stats` the failures of the kernel, with the last driver that refused.

## PowerManagerService {#sec-power-pms}

Applications do not see the suspend service. They ask
`PowerManager.newWakeLock(PARTIAL_WAKE_LOCK, "tag")`, with the permission `WAKE_LOCK`; the lock is
recorded by [`PowerManagerService`]{.idx} in `system_server`, which holds *one* native lock,
`PowerManagerService.WakeLocks`, for all of them. The table above can therefore not name the
guilty application: `dumpsys power` and `dumpsys batterystats` can.

| Level | Processor | Display | State |
|:----------------------------------|:------|:---------------|:-------------------------------------|
| `PARTIAL_WAKE_LOCK` | on | may be off | the normal one for work without a user |
| `SCREEN_DIM_WAKE_LOCK`, `SCREEN_BRIGHT_WAKE_LOCK`, `FULL_WAKE_LOCK` | on | on | obsolete: use `FLAG_KEEP_SCREEN_ON` of the window |
| `PROXIMITY_SCREEN_OFF_WAKE_LOCK` | on | off near the ear | calls |
| `DOZE_WAKE_LOCK`, `DRAW_WAKE_LOCK` | may stop | low power | ambient display; reserved for the system |

: Levels of the wake locks of `PowerManager` {#tbl-power-levels}

The service itself is a large function of its state. Everything that can matter (a lock, a key, the
charger, a setting) sets a bit in `mDirty` and calls `updatePowerStateLocked()`, which computes the
whole state again, always in the same order:

![What `PowerManagerService` combines, and what it commands](figures/ch28-pms.pdf){#fig-power-pms width=92%}

1. What is powered, and the options "stay on while charging".
2. The [wakefulness]{.idx} of each *power group* (a set of displays that sleep together): `AWAKE`,
   `DREAMING` (screen saver), `DOZING` (ambient display, low power), or `ASLEEP`. This step is a loop, since a
   change of wakefulness changes the meaning of the locks.
3. The request to `DisplayPowerController`: brightness, dimming 7 s before the end, power of the panel.
4. Dreams, then the broadcasts such as `ACTION_SCREEN_OFF`, sent by the `Notifier` from another thread.
5. Last, the [suspend blockers]{.idx key="suspend!blocker"}: if no lock and no display need the
   processor, the native locks are released, and the device can sleep.

A device goes to sleep because of the *absence* of user activity: `InputDispatcher` reports each
key and touch, `updateUserActivitySummaryLocked()` compares the last one with the screen timeout,
and posts a message for the next step (bright, dim, off). `cmd power sleep` and `cmd power wakeup`
do it immediately.

Autosuspend is enabled when the display is off: `nativeSetAutoSuspend(true)` calls
`enableAutosuspend()` once, and gives a Binder token so that the daemon stops if `system_server`
dies. While the display is on, `system_server` holds one more lock,
`PowerManager.SuspendLockout`.

::: tip
A product that never sleeps (a gateway, a kiosk) should not hold a wake lock for ever in an
application. Set `config_useAutoSuspend` to `false` in an [overlay](#ch-customizing): the
service then never enables autosuspend. The virtual device does it with a vendor program,
`suspend_blocker`, visible in the table of locks.
:::

### Locks that are ignored {#sec-power-ignored}

The application holds the lock, but the system can stop respecting it.
`setWakeLockDisabledStateLocked()` disables a partial wake lock when:

- the process that holds it is cached or frozen (`no_cached_wake_locks`);
- the device is in Doze, and the application is neither in the exemption lists nor in a foreground
  service;
- *Low Power Standby* is active, a mode for devices on mains power, such as televisions, that must
  stay reachable but quiet;
- the display group was put to sleep by `cmd power sleep --disable-wakelocks`.

The call `acquire()` never fails: a program that relies on a lock in the background must be tested
in these states.

### The Power HAL {#sec-power-hal}

`android.hardware.power.IPower` is badly named: it does not manage the power supply. The framework uses it to give
*hints* to the platform, which translates them to frequencies, scheduler groups, or bus votes. A `Mode` stays
until it is removed (`INTERACTIVE`, `LOW_POWER`, `LAUNCH`, `EXPENSIVE_RENDERING`, `GAME`,
`DEVICE_IDLE`, 19 values); a `Boost` lasts some milliseconds (`INTERACTION`,
`DISPLAY_UPDATE_IMMINENT`, `CAMERA_LAUNCH`). An application can also open a *hint session* with
[`PerformanceHintManager`]{.idx} (the [ADPF]{.idx} interfaces of the documentation [@android-adpf]): it names the threads that
produce its frames, the time they should take, then reports the time that they took. The HAL
raises or lowers the frequency before the frame is late, which the scheduler alone
cannot know. HWUI does it for every application:

```console
$ adb shell su root dumpsys performance_hint
Hint Session Support: true
Active Sessions:
Uid 10089:
  Session:
    PID: 2782
    TIDs: [2827]
    TargetDurationNanos: 1000000000
```

A board without a Power HAL works: every hint is lost, and only the governor of the kernel decides.
The cost shows in missed frames, not in an error.

## Alarms {#sec-power-alarms}

An alarm is a wake-up for a date, kept by [`AlarmManagerService`]{.idx}. Since it can interrupt
the sleep of the device, this service refuses to be precise for everyone. Its code is in
the APEX of the scheduling services, with Doze and the jobs (`frameworks/base/apex/jobscheduler`,
class `com.android.server.alarm.AlarmManagerService`).

At the bottom there are six `timerfd` descriptors and one thread. Two clocks matter:
`CLOCK_BOOTTIME_ALARM` and `CLOCK_REALTIME_ALARM`, whose timers program the real-time clock of the
board and wake the processor; the same clocks without `_ALARM` wait until the device is awake for
another reason. The thread `AlarmThread` waits in `epoll_wait()`, collects the alarms that are
due, takes a wake lock, and sends the `PendingIntent` of each. A last descriptor, armed with
`TFD_TIMER_CANCEL_ON_SET`, tells that somebody has changed the date.

```{.seq caption="An alarm wakes the device" #fig-power-alarm}
participants: Application, AlarmManagerService, Kernel (timerfd), Broadcast queue
Application -> AlarmManagerService: set(ELAPSED_REALTIME_WAKEUP, time, intent)
AlarmManagerService: policies, window, order
AlarmManagerService -> Kernel (timerfd): timerfd_settime() for the earliest one
== the device sleeps; the clock chip raises an interrupt ==
Kernel (timerfd) --> AlarmManagerService: epoll_wait() returns
AlarmManagerService: wake lock *alarm*
AlarmManagerService -> Broadcast queue: PendingIntent.send()
Broadcast queue -> Application: onReceive() (the process starts if needed)
Broadcast queue --> AlarmManagerService: finished: releases the lock
```

### Four policies for one date {#sec-power-policies}

Each alarm has four dates, and is delivered at the latest of them: the date *requested*, the one
that its *standby bucket* allows, the one that *Doze* allows, and the one that the *battery saver*
allows. `dumpsys alarm` prints them:

```console
ELAPSED_WAKEUP #1: Alarm{fd8bd05 type 2 origWhen 2166706 ... org.example.opal.power}
  type=ELAPSED_WAKEUP origWhen=+42s517ms window=+33s749ms repeatInterval=0 count=0 flags=0x0
  policyWhenElapsed: requester=+42s517ms app_standby=-2s482ms device_idle=--
      battery_saver=-2s482ms
  whenElapsed=+42s517ms maxWhenElapsed=+1m16s266ms
```

The [window]{.idx key="alarm!window"} makes the grouping possible: an inexact alarm may arrive at any time between
`whenElapsed` and `maxWhenElapsed`, here three quarters of the delay, so the service can wait for a
neighbor and wake the device once for both. Our example asks for the same time in three ways:

```{.java include="28-power/src/org/example/opal/power/Commands.java" snippet="alarms"}
```

Then its test puts the device in Doze, and reads the plan of the service again:

| Method | Awake | In Doze | Conditions |
|:-----------------------------------------|:-------------|:------------|:-------------------------------|
| `set()` | 9 min 56 s | **59 min 59 s** | none |
| `setAndAllowWhileIdle()` | 9 min 56 s | 9 min 55 s | 7 per hour in Doze |
| `setExactAndAllowWhileIdle()` | 9 min 56 s | 9 min 55 s | exact; needs a permission; 72 per hour |

: The same alarm in ten minutes, before and after the entry in Doze {#tbl-power-alarms}

The first one moved to the next maintenance window. The permission `SCHEDULE_EXACT_ALARM` is not
granted by the installation to an application that targets a recent level: the user gives it in the Settings, or a test with
`appops set PACKAGE SCHEDULE_EXACT_ALARM allow`. An alarm clock or a calendar declares
`USE_EXACT_ALARM` instead, which is granted, and which an application store may refuse to others
[@android-alarms]. Code in `system_server` has another way: a *listener* alarm calls a method
directly, without a broadcast.

::: note
An alarm does not survive a reboot. An application registers its alarms again when it receives
`BOOT_COMPLETED`. A job can be persistent.
:::

## Jobs {#sec-power-jobs}

An alarm answers "wake me at this date"; most background work needs something else: "run this once
when there is a network and a charger". With [`JobScheduler`]{.idx} the application describes
constraints, and the system chooses the time:

```{.java include="28-power/src/org/example/opal/power/ReportJob.java" snippet="job"}
```

![The path of a job through `JobSchedulerService`](figures/ch28-jobs.pdf){#fig-power-jobs width=90%}

A job is a `JobStatus` with two sets of bits: the constraints that it requires, and those that are
satisfied. Each [controller]{.idx key="JobScheduler!controller"} watches one part of the system and
updates its bits; when all the required bits are set, the job is ready. `dumpsys jobscheduler`
prints both sets, which answers the usual question, "why does my job not run?":

```console
$ adb shell dumpsys jobscheduler org.example.opal.power
  JOB #u0a130/28: b7c0f50 org.example.opal.power/.ReportJob
      Requires: charging=true batteryNotLow=false deviceIdle=true
    Required constraints: CHARGING IDLE FLEXIBILITY [0x200005]
    Satisfied constraints: CHARGING BATTERY_NOT_LOW FLEXIBILITY DEVICE_NOT_DOZING
        BACKGROUND_NOT_RESTRICTED WITHIN_QUOTA [0x3600003]
    Unsatisfied constraints: IDLE [0x4]
    Standby bucket: EXEMPTED
    Ready: false (job=false user=true !restricted=true !pending=true !active=true ...)
```

Some constraints come from the application (`CHARGING`, `IDLE`, `CONNECTIVITY`, `TIMING_DELAY`),
others are implicit: `DEVICE_NOT_DOZING`, `BACKGROUND_NOT_RESTRICTED`, and `WITHIN_QUOTA`.
`FLEXIBILITY` is a preference of the system: a job without a charger or Wi-Fi constraint is
nevertheless kept for a while in the hope of better conditions, then accepted as its deadline approaches.
`IDLE` does not mean Doze: it says that the user has not touched the device for a long time, or
that it is on its dock.

When the job is ready, `JobConcurrencyManager` decides whether it runs now: 8 to 40 jobs can
run together, according to the memory of the device and to the state of the display, and an
application cannot take all the places. `JobServiceContext` binds to the service (chapter
[31](#ch-am)), holds a wake lock *in the name of the application*, and stops it after a delay: 10
minutes are guaranteed to a regular job, 3 minutes to an expedited one, and 6 hours to a transfer
that the user started. `onStopJob()` receives the reason.

Two commands save much time during the development: `cmd jobscheduler run -s PACKAGE ID` runs the job
if its constraints are satisfied, `run -f` ignores the constraints.

| Need | Tool | Survives |
|:---------------------------------------------|:------------------------------|:----------------|
| Work soon, visible to the user | foreground service | the application in background |
| Work that can wait for a network, a charger | job (or WorkManager, a library above it) | reboot, if persisted |
| A short urgent task that cannot fail | expedited job | Doze, in a quota |
| A fixed date | alarm | Doze, with some methods |
| Something at each boot, in a product | service of `system_server` or `init` | everything |

: Which tool for background work {#tbl-power-tools}

## Doze and standby buckets {#sec-power-doze}

Alarms and jobs restrict each application. [Doze]{.idx} restricts all of them, when the device is
left alone. `DeviceIdleController` has two independent state machines. *Light* Doze begins four minutes after the display
goes off, on battery: it cuts the network and defers jobs, with maintenance windows after 5
minutes, then less and less often, up to 30. *Deep* Doze needs a device that does not move:

![The states of deep Doze](figures/ch28-doze.pdf){#fig-power-doze width=88%}

In the state `IDLE`, applications have no network, their wake locks and `set()` alarms are ignored,
jobs and synchronizations do not run, and Wi-Fi scans stop. After one hour a maintenance window opens
and everything that waited runs together; the next intervals last two, four, then six hours.

```{.plot caption="Doze groups the wake-ups: time asleep before each maintenance window" #fig-power-windows x="0 6 1 Maintenance window" y="0 7 1 Hours of sleep before it"}
bar deep Doze: 1,1 2,2 3,4 4,6 5,6
```

The delays before the first `IDLE` are short in Android 17: 15 seconds inactive, 15 seconds in `IDLE_PENDING`,
then a measurement with the accelerometer. `LOCATING` used to ask for a position before the
silence; the flag `remove_idle_location` of this version crosses this state without a stop. All these
delays are resources (`device_idle_inactive_to_ms`...) that an overlay can change, or settings of
`device_config`.

What continues in Doze: foreground services, exempted applications, alarms "while idle" in their
quota, and messages of high priority from a push service, which put the application on a
*temporary* list for some seconds. That explains a surprising choice of AOSP:

```console
$ adb shell su root dumpsys deviceidle enabled
0
```

**Doze and app standby are disabled in AOSP.** The comment of the resource
`config_enableAutoPowerModes`, in `frameworks/base/core/res/res/values/config.xml`, gives the reason: they need a
messaging service in the cloud that can wake the applications, and the open source system has none. A
product with Google Mobile Services enables them. A product without must decide: enable them, and verify that each
application copes, or leave them disabled, and control its own applications. To observe them, one can enable
Doze until the next boot, and force it:

```console
# dumpsys deviceidle enable && dumpsys deviceidle force-idle
Deep idle mode enabled
Light idle mode enable
Now forced in to deep idle mode
# dumpsys deviceidle unforce && dumpsys deviceidle disable
```

The exemption list comes from the files `/system/etc/sysconfig/*.xml`
(`<allow-in-power-save package="..."/>`), and from the user, in the Settings. `dumpsys deviceidle` prints it.

### Standby buckets {#sec-power-buckets}

[Standby buckets]{.idx key="standby bucket"} rank the applications by use. `AppStandbyController`
puts each application in one, with the statistics of use, and lowers it with time. Jobs and alarms
have quotas in each bucket:

| Bucket | Enters after | Jobs | Expedited, per day | Alarms per hour |
|:---------------|:-------------------------------|:-----------------|:--------|:------|
| `ACTIVE` 10 | in use | 20 min per hour | 30 min | 720 |
| `WORKING_SET` 20 | 12 h | 10 min per 4 h | 15 min | 10 |
| `FREQUENT` 30 | 24 h, with 1 h of display on | 10 min per 12 h | 10 min | 2 |
| `RARE` 40 | 48 h, with 2 h of display on | 10 min per 24 h | 10 min | 1 |
| `RESTRICTED` 45 | 8 days, with 6 h, or misbehavior | 10 min per 24 h, one session | 5 min | 1 per day |

: The buckets and their quotas on this device {#tbl-power-buckets}

The quotas are values of `dumpsys jobscheduler` (`qc_allowed_time_per_period_...`) and `dumpsys alarm`
(`standby_quota_...`); a phone in service can receive others with `device_config`. They apply on battery
only: a device that charges runs its jobs without a quota. A sixth value, `EXEMPTED` (5), has the largest
quotas: the system gives it to exempted applications and, when the mode is disabled as in AOSP, to everybody. `am get-standby-bucket PACKAGE` and
`am set-standby-bucket PACKAGE rare` read and change it.

The [battery saver]{.idx} is a third mechanism, for a low battery or on request (`cmd power set-mode
1`): it lowers the brightness, stops animations, puts all the applications in standby, and enables
*quick* Doze, which does not wait for the device to be still.

## Measuring energy {#sec-power-battery}

`BatteryService` listens to the health HAL (`android.hardware.health.IHealth`), and publishes the
level, the voltage, and the temperature in the broadcast `ACTION_BATTERY_CHANGED`. It also stops
the device when the battery is empty or too hot. Tests do not need a real battery:
`dumpsys battery unplug`, `set level 5`, then `reset`.

`BatteryStatsService` records what consumes: for each user ID, time of processor per frequency, wake locks,
network, sensors. It has two ways to obtain an energy. The first multiplies the durations by the
currents of the file `power_profile.xml`, measured by the manufacturer for each component. The
second reads real counters with the *power stats HAL* (`android.hardware.power.stats.IPowerStats`):

- a *power entity* has states, and the time in each one: how long did the radio really sleep?
- an *energy meter* gives the energy of a power rail;
- an *energy consumer* gives the energy of a subsystem, possibly for each application.

```console
$ adb shell su root dumpsys powerstats
PowerStatsService dumpsys: available PowerEntities
  PowerEntityId: 0, PowerEntityName: CPU
    StateId: 0, StateName: Idle
    StateId: 1, StateName: Active
PowerStatsService dumpsys: available Channels
  ChannelId: 0, ChannelName: Rail1, ChannelSubsystem: Display
```

`dumpsys batterystats --reset`, a scenario without a cable, then `dumpsys batterystats` is the usual procedure;
its "Estimated power use" section is only as good as the power profile. The default `power_profile.xml`
of AOSP contains invented values: a product must supply its own, in an overlay
[@aosp-power-values].

## Temperature {#sec-power-thermal}

Two loops cool a device. The fast one is in the kernel or in the vendor's thermal daemon: it lowers
frequencies in milliseconds. The slow one is `ThermalManagerService`, which receives the
temperatures and their severity from the thermal HAL (`android.hardware.thermal.IThermal`) and
tells the software [@aosp-thermal].

| Status | Meaning | Reaction of the framework |
|:------------------|:-----------------------------|:-----------------------------------------|
| 0 `NONE` | normal | none |
| 1 `LIGHT` | no effect for the user | jobs of low priority wait |
| 2 `MODERATE` | small effect | only urgent jobs, already started or started by the user |
| 3 `SEVERE` | visible effect | no job, except for the application in front |
| 4 `CRITICAL`, 5 `EMERGENCY` | functions stop | applications decide: camera, radio, brightness |
| 6 `SHUTDOWN` | | immediate stop: processor, GPU, NPU, skin, battery |

: Thermal status and its effect on the jobs {#tbl-power-thermal}

An application listens with `PowerManager.addThermalStatusListener()`, or asks
`getThermalHeadroom(10)` how close to the limit it will be in ten seconds, to reduce its quality
before the system does. The value 1.0 is the threshold `SEVERE`. The status can be simulated, and
the effect is immediate:

```console
# cmd thermalservice override-status 3
# dumpsys jobscheduler | grep -A1 "Restricted due to"
    Restricted due to: thermal.
    Ready: false (job=false user=true !restricted=false !pending=true ...)
# cmd thermalservice reset
```

## The date {#sec-power-time}

The kernel has several clocks, and an Android program must choose between `System.currentTimeMillis()` and the two
of `SystemClock`:

| Java | Kernel | Suspend, set date | For |
|:----------------------------|:----------------|:----------------|:-----------------------------|
| `currentTimeMillis()` | `CLOCK_REALTIME` | runs, jumps | dates shown or stored |
| `elapsedRealtime()` | `CLOCK_BOOTTIME` | runs, no effect | intervals between events |
| `uptimeMillis()` | `CLOCK_MONOTONIC` | stops, no effect | animations, input, `Handler` |

: The clocks of an Android program {#tbl-power-clocks}

At boot, the kernel reads the real-time clock of the board. If there is none or if it is empty,
the date would be 1970, before the validity of every certificate: `SystemClockTime.initializeIfRequired()`,
called by `AlarmManagerService` when it starts, then advances the clock to the date of the build. [`TimeDetectorService`]{.idx} does the rest: it receives
*suggestions* from five origins (telephony, manual, network, GNSS, external), and applies the
first valid one in the order of the resource `config_autoTimeSourcesPriority`, `network` then `telephony`. The
network origin is an SNTP client, in `NetworkTimeUpdateService`, which asks the server of
`config_ntpServers` (`ntp://time.android.com`) every 18 hours, and every minute after a failure.

```console
$ adb shell su root dumpsys time_detector
    0@PT17.076S: NetworkTimeSuggestion{mUnixEpochTime=UnixEpochTime{
        mElapsedRealtimeMillis=17076, mUnixEpochTimeMillis=1798129075072}, ...
  Gnss suggestion history:
    {Empty}
```

A suggestion is a pair: a date, and the value of `elapsedRealtime()` when it was true. It
does not age while it waits. `TimeZoneDetectorService` follows the same model for the time zone,
from the telephone network or from the position.

A product on a closed network changes three things in an overlay: `config_ntpServers`, the priorities,
and `config_enableGnssTimeUpdateService` if it has a satellite receiver but no network. The rules of the time zones
are in a module, `com.android.tzdata`, updated without a new system.

::: exercises
1. Put the virtual device to sleep with `input keyevent SLEEP`, wait one minute, then read `dumpsys
   suspend_control_internal --wakelocks`. Which lock still prevents the suspension, and what is it for?
2. Run `examples/28-power`. Then keep a lock with `wakelock kernel test 60` and kill the program. Prove
   that the lock is still held, and release it by hand.
3. Schedule the job of the example, then make its constraints true one after the other with `dumpsys
   battery` and `cmd jobscheduler`. Which controller changes which bit?
4. Set the thermal status to 1, 2, then 3, and list the jobs that are restricted in each case. Which ones escape,
   and why?
5. An application of your product must send a measurement every 15 minutes, day and night, with an error of
   less than one minute. The device has a battery. List the obstacles in this chapter, and propose two solutions: one for
   an application that you own, one for a system service.
6. Why does the suspend service read `wakeup_count` *before* it waits for the counter of wake locks, and not
   after? Describe the event that would be lost.
7. Your board has no real-time clock and no network at boot. What date does Android have after `BOOT_COMPLETED`,
   and what fails? How would you correct it in the product?
:::
