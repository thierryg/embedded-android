# Two Complete System Applications: Updater and Application Manager {#ch-system-apps}

A product almost always contains two applications that no store provides: the one that keeps the *system* up to date, and the one that keeps the *applications* in the state that
the manufacturer, the operator, or the owner of a fleet has decided. They are small (600 and 700 lines here), but every line touches something that this book describes: permissions
reserved for the platform, SELinux domains, daemons, jobs, broadcasts at boot, restarts. This chapter builds both of them, completely.

![Opal Updater with an offer, and Opal Apps after the policy was applied](figures/ch31b-screens.png){#fig-sa-screens width=75%}

The sources are in `examples/31b-updater` and `examples/31b-appmanager`. Both applications are written in Java, without any library, compiled with the system API, signed with the test key of the platform, and tested on a virtual device,
restarts included.

## What makes an application a system application {#sec-sa-privileges}

Three independent mechanisms decide what an application may do. The most frequent error is to solve one of them and to forget the other two:

| Mechanism | Obtained by | Gives |
|:-----------------------|:--------------------------------------|:-----------------------------------------|
| Certificate of the platform | `certificate: "platform"` in `Android.bp` | permissions of level `signature` |
| Place in the image | `privileged: true`: `/system/priv-app`, `/product/priv-app`... | permissions of level `privileged`, if an XML file grants them |
| User identifier | `android:sharedUserId="android.uid.system"` | the rights of UID 1000, the domain `system_app` |
| SELinux domain | `seapp_contexts`: from the three previous ones | access to services, files, and properties |

: Where the privileges come from {#tbl-sa-privileges}

::: warning
**The key of the platform is no longer sufficient.** A leaked key used to be enough to install, with `adb` or from a store, an application with every power. Android now adds a list: outside of the image, a platform signature gives a permission `signature` of the platform only if a file in
`etc/permissions` contains it in a block `<signature-permissions package="...">` [@aosp-signature-allowlist]. A `userdebug` build is content with a line in the log, which makes the tests of this chapter possible:

```text
PermissionPolicy: Signature permission android.permission.INSTALL_PACKAGES for package
    org.example.opal.apps (/data/app/...) not in signature permission allowlist
```

The same APK, installed with `adb` on a `user` build, would not receive the permission. An application that belongs to the image is not concerned, even after an update, for the permissions that its original version requested.
:::

The two applications make different choices:

| | Opal Updater | Opal Apps |
|:----------------------|:-------------------------------------|:-------------------------------------|
| Identifier | `android.uid.system` | its own |
| Domain | `system_app` | `platform_app` |
| Why | `update_engine` accepts only `system_server`, `system_app`, and `gmscore_app` | the package manager checks permissions, not domains |
| Privileged permissions | `RECOVERY`, `REBOOT` | `INSTALL_PACKAGES`, `DELETE_PACKAGES`, `SUSPEND_APPS`, `FORCE_STOP_PACKAGES`... |

: The privileges of the two applications {#tbl-sa-two}

`android.uid.system` is a loaded weapon: an error in the updater then exposes everything that the UID 1000 may read and call. In a product, the cleaner solution is a domain of its own, with four lines of policy
([chapter 49](#ch-selinux)): `app_domain(opal_updater)`, `net_domain(opal_updater)`, the rights `find` on `update_engine_service` and `binder_call` in both directions, and one line in `seapp_contexts`.

In the source tree, the declaration of the updater looks like this:

```{.go include="31b-updater/Android.bp"}
```

## The updater {#sec-sa-updater}

### What it does, and what it must not do {#sec-sa-updater-role}

All the difficult work belongs to `update_engine`: reading the payload by ranges, writing the inactive slot, verifying hashes and signatures, changing the active slot ([chapter 53](#ch-updates)). The application keeps five duties:
ask a server if there is something new; decide if this device should take it; pass four values to the daemon; show what happens; restart at a good moment, and judge the result.

![The objects of the updater](figures/ch31b-updater.pdf){#fig-sa-updater width=100%}

The daemon does not need the application. If the process of the updater is killed in the middle of an update, which *will* happen on a device with little memory, the download goes on. This fact has shaped the whole program:

- **The daemon is the source of truth.** The controller does not try to remember the progress. It calls `bind()` when the process starts, and the daemon immediately sends its status, which the controller adopts.
- **No foreground service, no wake lock.** `update_engine` holds what it needs. An updater that keeps a service alive during the download wastes memory, and annoys the user.
- **Two things only are saved**: the offer, and the slot from which we came. They are in the storage encrypted by the device, because the application must run before the first unlock.

### The offer {#sec-sa-release}

A package made by `ota_from_target_files` is a ZIP archive in which `payload.bin` is not compressed. A small tool extracts from it everything that a device needs to know, and the server publishes the result as a static file:

```console
$ ./make-release.py ota.zip https://updates.example.org/opal/ota.zip version=17.4.2 >release.json
$ cat release.json
{
  "device": "vsoc_x86_64_only",
  "version": "17.4.2",
  "build": "17174557",
  "timestamp": 1796846935,
  "securityPatch": "2026-12-05",
  "notes": "",
  "url": "https://updates.example.org/opal/ota.zip",
  "offset": 4975,
  "size": 7506862,
  "headers": [
    "FILE_HASH=ss2mocgS3JAkTxFuRbakRKJjKhkqBNJTJ2dtFnfJQVs=",
    "FILE_SIZE=7506862",
    "METADATA_HASH=csBjV4N+RzqX7ifxieDJhPBhIO7LR05knbJeWsQNtyY=",
    "METADATA_SIZE=3704"
  ]
}
```

`offset` and `size` allow the daemon to read the payload *inside* the package: nothing is stored in `/data`, nothing is unpacked. The device refuses offers that are not for it, or not newer:

```{.java include="31b-updater/src/org/example/opal/updater/Release.java" snippet="reject"}
```

The signature of the payload does not protect against the second case. An old version is correctly signed too, and an attacker who controls the server could offer it, freeze the devices on it, or exploit its old holes. `update_engine` also refuses a payload older than the system
(`PAYLOAD_TIMESTAMP_ERROR`), and the rollback index of Verified Boot is the last barrier.

### The state machine {#sec-sa-states}

![The states of the updater; the yellow ones wait for the user](figures/ch31b-states.pdf){#fig-sa-states width=80%}

The check downloads on another thread, then returns to the main thread to change the state. *All* the fields belong to the main thread, so the class contains no lock:

```{.java include="31b-updater/src/org/example/opal/updater/UpdateController.java" snippet="check"}
```

Start, continue, and pause are three uses of two methods of the daemon. `applyPayload()` with the same payload continues at the last recorded operation; `cancel()` keeps the position:

```{.java include="31b-updater/src/org/example/opal/updater/UpdateController.java" snippet="apply"}
```

`UpdateEngine` also has `suspend()` and `resume()`, which freeze the daemon in memory. They do not survive a restart; the pair used here does.

The daemon answers through two callbacks: the status, then the final result.

```{.java include="31b-updater/src/org/example/opal/updater/UpdateController.java" snippet="callbacks"}
```

The case `IDLE` is the interesting one: it is what the daemon says after a restart of the device, when nobody has told it to go on. If we believed that the installation was in progress, it was interrupted; if we were waiting for a restart, it has taken place, and the verdict can be given.

The first line of `onPayloadApplicationComplete()` deserves a comment, because its absence was a bug that one test in two revealed. After the restart, the daemon merges the snapshots into the partitions ([chapter 53](#ch-updates)). The end of this merge arrives through the *same* callback, with the same `SUCCESS`
(`UpdateAttempterAndroid::TerminateUpdateAndNotify()`). Without the test of our own state, the application announced "installed", then "restart to finish" a few milliseconds later, for ever.

### The sequence {#sec-sa-update-sequence}

```{.seq caption="An update, with the death of the application in the middle" #fig-sa-update-seq}
participants: Server, Updater, update_engine, init, Bootloader
Updater -> Server: GET release.json
Server -> Updater: device, date, offset, size, hashes
Updater -> update_engine: bind(), applyPayload(url, offset, size, headers)
update_engine -> Server: Range: metadata, then operations
update_engine: writes the inactive slot
update_engine -> Updater: onStatusUpdate(DOWNLOADING, 0.42)
Updater: killed (memory), then started again
Updater -> update_engine: bind()
update_engine -> Updater: onStatusUpdate(DOWNLOADING, 0.71)
update_engine: verifies, sets the active slot
update_engine -> Updater: onPayloadApplicationComplete(SUCCESS)
Updater -> init: PowerManager.reboot("ota")
init -> Bootloader: restart
Bootloader: other slot, tries - 1
init -> Updater: LOCKED_BOOT_COMPLETED
Updater: the slot has changed: success
```

### The restart and the verdict {#sec-sa-verdict}

Restarting is the only moment that the user notices. The controller refuses if the battery could die during the first boot, which is longer than the others:

```{.java include="31b-updater/src/org/example/opal/updater/UpdateController.java" snippet="reboot"}
```

"The installation succeeded" and "the update works" are two different statements. If the new system does not start, the bootloader exhausts its tries and returns to the old slot, without any message. The application is the only one that can notice it, by comparing the slots:

```{.java include="31b-updater/src/org/example/opal/updater/UpdateController.java" snippet="finish"}
```

A fleet server needs this verdict more than anything else: a campaign that makes 2% of the devices return to the old slot must stop automatically.

::: {.warning title="directBootAware belongs to the component"}
The first version of the application had `android:directBootAware="true"` on the element `<application>` only, and its receiver was
never called: at `LOCKED_BOOT_COMPLETED` the user is still locked, and Android only looks for *components* that carry the attribute.
On `<application>` it concerns the class `UpdaterApplication`, and the others do not inherit it. Nothing is written in the log, and a broadcast sent by hand
from the shell works, because the user is unlocked by then. The receiver, the job, and the activity therefore repeat it:

```xml
<receiver android:name=".BootReceiver" android:exported="false" android:directBootAware="true">
```

Only a test that restarts the device finds this error.
:::

### The daily check {#sec-sa-job}

```{.java include="31b-updater/src/org/example/opal/updater/CheckJob.java" snippet="schedule"}
```

The period and its window of 6 hours also protect the *server*: a million devices that wake up at midnight are a denial-of-service attack that you have organized yourself.

The [namespace]{.idx key="JobScheduler!namespace"} is not a decoration. The numbers of the jobs belong to a UID, and all the applications that run with `android.uid.system` share the UID 1000. Two of them that choose the number 1 replace each other's job, without an error. `dumpsys` shows the difference:

```text
JOB #1000/1: e3660ad org.example.opal.updater/.CheckJob
JOB opal.updater:1000/1: b8e18be @opal.updater@org.example.opal.updater/.CheckJob
```

### Test {#sec-sa-updater-test}

`CommandReceiver` accepts the same orders as the buttons, from the shell only (it requires the permission `DUMP`), and `am broadcast` prints the state that it returns. The test applies a small package made for the running version, with a server that is limited to 300 KB/s in order to have the time to interrupt it:

```console
$ make check
ok   make-release.py and make-release.sh agree
ok   the updater has the SELinux domain system_app
--- offers that must be refused
ok   for another device
ok   older than the system
ok   damaged on the way
--- a good offer
ok   it is presented
state=INSTALLING percent=94 slot=_a release=17.4.2 message=downloading and writing
state=PAUSED percent=95 slot=_a release=17.4.2 message=stopped at 95%
ok   pause
state=INSTALLING percent=0 slot=_a release=17.4.2 message=starting
state=INSTALLING percent=92 slot=_a release=17.4.2 message=downloading and writing
ok   a new process finds the update again
state=REBOOT_NEEDED percent=0 slot=_a release=17.4.2 message=restart to finish
ok   update_engine has finished
206 bytes 4975-7512100, sent 7507126 in 25.0 s
206 bytes 6791626-7512100, sent 720475 in 2.4 s
ok   after the pause, the first 6 MB are not sent again
ok   the framework knows it
--- restart
slot _a, then _b
ok   the device runs from the other slot
ok   the reason of the restart
state=IDLE percent=0 slot=_b release=none \
    message=version 17.4.2 installed, now running from slot _b
ok   the updater has judged the result at boot
ok   the daily check is planned
I OpalUpdater: REBOOT_NEEDED -> IDLE: version 17.4.2 installed, now running from slot _b
31b-updater: 15 passed, 0 failed
```

The lines that begin with `206 bytes` come from the server, and prove that the pause works: the second download begins 6.8 MB further, and sends the last 720 KB only.
(The first line counts what the server wrote before it noticed that nobody read any more.)
The moment matters. `update_engine` continues after the last *complete operation* ([chapter 54](#ch-ota)), and in this small package the first operation holds 90% of the data.
Our first test paused at 43% and announced a success, but the download had started again from zero: the test only verified that the offset was not 0,
and the payload never begins at 0 in the ZIP file. A package of a real size has hundreds of operations, and loses a second or two.

### Before you ship it {#sec-sa-updater-ship}

| Subject | In the example | In a product |
|:---------------------|:--------------------------------|:----------------------------------------|
| Authenticity of the offer | TLS | TLS, certificate pinning, signed `release.json` |
| Rollout | everybody | percentage, groups, stop on failure |
| Restart | the user decides | maintenance window, Resume on Reboot, forced after N days |
| Incremental packages | one offer | one by source version, with the full package as a fallback |
| Reports | log | version, slot, error codes, sent to the server |
| Space | error message | `UpdateEngine.allocateSpace()` before the download |
| End of the previous merge | the daemon refuses | wait for `cleanupAppliedPayload()` |
| Texts | English | translated, accessible, with the license notices of the new version |

: From the example to the product {#tbl-sa-updater-ship}

## The application manager {#sec-sa-manager}

### One idea: reconcile {#sec-sa-reconcile}

The manager could be a list of commands: install this, remove that. It would fail at the first difficulty, because the device is never in the expected state: the application is already there, in another version; the user has removed it; the network was absent; the
battery died between two commands. The robust design describes the *desired state*, compares it with the *present state*, and executes the difference. The same program is then the installer of the first boot, the repairer, and the updater:

![The objects of the application manager](figures/ch31b-apps.pdf){#fig-sa-apps width=75%}

The policy is a file:

```json
{ "showAtBoot": true,
  "apps": [
    { "package": "org.example.journal", "rule": "required", "version": 1,
      "source": "journal.apk", "sha256": "5e1f...", "autostart": true },
    { "package": "org.example.opal.power", "rule": "forbidden" },
    { "package": "com.android.calendar",   "rule": "disabled"  },
    { "package": "com.android.deskclock",  "rule": "suspended" } ] }
```

| Rule | Effect | Mechanism | The user sees |
|:-------------|:--------------------------|:-----------------------------------|:------------------------|
| `required` | installed, recent, enabled | `PackageInstaller` session | the application |
| `forbidden` | removed with its data; disabled if it belongs to the image | `uninstall()` | nothing |
| `disabled` | cannot run; data kept | disabled state of the package | nothing |
| `suspended` | cannot be opened; data kept | suspended state of the package | a gray icon and an explanation |

: The rules of the policy {#tbl-sa-rules}

The comparison is a function without side effects. It can be tested without a device, printed before it is executed, and executed again at will:

```{.java include="31b-appmanager/src/org/example/opal/apps/Plan.java" snippet="build"}
```

### Starting with Android {#sec-sa-boot}

There are six ways for an application to start with the system, and choosing the wrong one is a classic of the genre:

| Method | Starts | Remarks |
|:------------------------------|:--------------------------------|:---------------------------------------|
| Receiver of `BOOT_COMPLETED` | after the unlock | the normal way; not before the application has been opened once, if it is not in the image |
| Receiver of `LOCKED_BOOT_COMPLETED` | before the unlock | `directBootAware`, DE storage only |
| `android:persistent="true"` | with the framework, restarted if it dies | in the image only; costs memory forever |
| Category `HOME` | first screen | the application *is* the launcher (`examples/31-kiosk`) |
| Bound or started by `system_server` | at a boot phase | modification of the framework |
| Service of `init` | before the framework | native code only |

: How to start with Android {#tbl-sa-start}

The manager uses the first one, for its work and for its screen:

```{.java include="31b-appmanager/src/org/example/opal/apps/BootReceiver.java" snippet="boot"}
```

Since Android 10, an application in the background may not open an activity: `startActivity()` is ignored, with a line in the log. The permission `START_ACTIVITIES_FROM_BACKGROUND`, reserved for the platform, lifts this restriction. The receiver leaves the main thread at once, and gives the real work to an expedited job:

```{.java include="31b-appmanager/src/org/example/opal/apps/ReconcileJob.java" snippet="jobs"}
```

A job is better than a thread started by the receiver: the system keeps the process alive while the job runs, and calls it again later, with a growing delay, if it says that it has failed.

```{.seq caption="From the end of the boot to the state wanted by the policy" #fig-sa-boot-seq}
participants: system_server, BootReceiver, ReconcileJob, Worker thread, PackageInstaller
system_server -> BootReceiver: BOOT_COMPLETED
BootReceiver -> system_server: schedule(expedited job)
BootReceiver -> system_server: startActivity(MainActivity)
system_server -> ReconcileJob: onStartJob()
ReconcileJob -> Worker thread: execute(run)
Worker thread: policy - inventory = plan
Worker thread -> PackageInstaller: session: write, fsync, commit
PackageInstaller -> Worker thread: broadcast: STATUS_SUCCESS
Worker thread -> system_server: disable, suspend
Worker thread -> system_server: startActivity(autostart)
Worker thread -> ReconcileJob: jobFinished(retry = false)
```

### Installing without questions {#sec-sa-install}

A session of `PackageInstaller` is a transaction: it is created, filled, then committed or abandoned. With the permission `INSTALL_PACKAGES`, no dialog appears.

```{.java include="31b-appmanager/src/org/example/opal/apps/Actions.java" snippet="install"}
```

Two verifications are superimposed here. `setAppPackageName()` makes the session fail if the file contains another package; the SHA-256 makes it fail if it is another *version*, or a damaged file. The system adds its own: signature, and same certificate as the version already installed.

The commit is asynchronous, whereas the plan is executed step by step. The method `await()` builds the bridge between the two:

```{.java include="31b-appmanager/src/org/example/opal/apps/Actions.java" snippet="await"}
```

`FLAG_MUTABLE` is necessary (the installer writes the result into the intent), and only acceptable because the intent names the receiving package. The random action prevents the answer of one operation from being taken for that of another one.

::: warning
**Two traps that our first version fell into.**

- *Removing is not the mirror image of installing.* `DELETE_PACKAGES` alone opens a dialog, and the status is `STATUS_PENDING_USER_ACTION`. The system stays silent only for the application that installed the package, for the UID `system`, for a few components such as the verifier, and for a holder of `MANAGE_PROFILE_AND_DEVICE_OWNERS`
  (`DeletePackageHelper.java`). Without this last permission, the manager could remove what it had installed itself, and nothing else.
- *Never wait for a broadcast inside a broadcast.* A process receives its broadcasts one after the other. A receiver that calls `goAsync()`, then waits for the answer of the installer, waits for a message that is behind it in the queue. The command `RECONCILE` therefore only schedules the job.
:::

::: tip
**Install in groups.** `setMultiPackage()` creates a parent session whose children are committed together, all or none; `setStaged()` postpones the activation until the next restart, which APEX packages require; `setEnableRollback(true)` keeps the previous version, and the package watchdog
restores it if the new one crashes repeatedly ([chapter 33](#ch-packages)).
:::

### Reacting to changes {#sec-sa-watch}

```{.java include="31b-appmanager/src/org/example/opal/apps/AppsApplication.java" snippet="watch"}
```

In our trials, a forbidden application was gone half a second after its installation. But this receiver lives as long as the process, which the system may freeze or kill. A forbidden application installed at that moment stays until the next execution of the job. If this window is not acceptable, *prevent* instead of repairing: a device policy controller can forbid installations
(`DISALLOW_INSTALL_APPS`), and a package verifier can refuse them one by one.

### Test {#sec-sa-apps-test}

The test writes the policy above into the private directory of the manager, restarts the device, and does not touch it any more:

```console
$ make check
[INSTALL org.example.journal, UNINSTALL org.example.opal.power,
 DISABLE com.android.calendar, SUSPEND com.android.deskclock]
ok   the plan, before anything happens
--- restart: nobody touches the device
19:08:47.601  2007  2007 I OpalApps: shown at boot
19:08:50.943  2007  2054 I OpalApps: done: INSTALL org.example.journal
19:08:51.571  2007  2054 I OpalApps: done: UNINSTALL org.example.opal.power
19:08:51.573  2007  2054 I OpalApps: done: DISABLE com.android.calendar
19:08:51.593  2007  2054 I OpalApps: done: SUSPEND com.android.deskclock
19:08:51.593  2007  2054 I OpalApps: reconciled: done=4 failed=0
19:08:51.663  2007  2054 I OpalApps: started: org.example.journal
ok   the manager is shown at boot
ok   the required application is installed
ok   and started after the boot
ok   the forbidden one is gone
ok   one is disabled
ok   one is suspended
ok   the plan is now empty
--- somebody installs the forbidden application again
ok   the manager removes it at once
--- a wrong file in the repository
ok   the file is refused, with the reason in the log
ok   and the plan stays
31b-appmanager: 11 passed, 0 failed
```

Four seconds after its first line in the log, the device is in the state wanted by the policy. Most of this time, 3.3 seconds, passes before the end of the installation; the three other actions take less than one second together.

The test restarts with `svc power reboot`. The usual `adb reboot` gives the order to `init` directly, and the framework loses what it had planned to write: the state of the packages is saved up to 10 seconds after a change (`WRITE_SETTINGS_DELAY`). A manager opened for the first time just before would come back in the state "never opened", which receives no `BOOT_COMPLETED`.

### Manager, device owner, or store? {#sec-sa-compare}

| | Privileged application (this one) | Device owner (DPC) | Store client |
|:-------------------------|:-----------------------|:------------------------|:-------------------------|
| Needs | the image or its key | a device just reset, or `adb` | nothing |
| Silent installation | yes | yes | updates of its own installations |
| Remove a system application | disable | hide | no |
| Lock the settings | no | yes: 100 restrictions, kiosk | no |
| Works on a device of another brand | no | yes | yes |
| Typical use | manufacturer, operator | company fleet, point of sale | catalog for the public |

: Three ways to manage applications {#tbl-sa-compare}

The first two are often combined: a privileged application installed by the manufacturer, which becomes the device owner when the device is enrolled. Alternative catalogs are described in [chapter 66](#ch-roms).

## Putting them into the image {#sec-sa-integrate}

```make
# device/example/opal/opal.mk
PRODUCT_PACKAGES += OpalUpdater OpalApps privapp-permissions-opal.xml
PRODUCT_COPY_FILES += \
    device/example/opal/policy.json:$(TARGET_COPY_OUT_PRODUCT)/etc/opal/policy.json
```

A privileged permission that is requested but not listed in `privapp-permissions-opal.xml` prevents the device from starting (`ro.control_privapp_permissions=enforce`): `system_server` stops, with the message "Signature|privileged permissions not in privileged permission allowlist". This is the most frequent
boot loop caused by an application.

::: exercises
1. Kill the process of the updater during the download, and look at `logcat -s update_engine`. Does the daemon notice it?
2. Offer a payload signed with another key. At what moment is it refused, and with which code? How many bytes have been downloaded?
3. Add a field `percentage` to `release.json`, so that only a part of the devices sees the offer. The decision must be stable for one device, and different from one version to the next.
4. Remove `START_ACTIVITIES_FROM_BACKGROUND` from the manifest of the manager. What does the log say after the restart?
5. Write a test of `Plan.build()` that runs on your development machine, without Android. Which property should be true for every policy after the plan has been executed?
6. Add the rule `hidden`, which uses `PackageManager.setApplicationHiddenSettingAsUser()` or a device owner. How does it differ from `disabled`?
7. The policy requires an application that forbids... the manager itself. What happens? Protect the manager from its own policy.
:::
