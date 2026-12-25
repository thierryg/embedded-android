# The Package Manager {#ch-packages}

The package manager knows which applications exist, who signed them, which user of Linux they are, and
which of their components answers to an `Intent`. It decides if a new version may replace an old one.
This chapter follows an application from the file to its first start, then describes the state that stays
on the disk, the identity of the applications, the rules of updates, and the commands that help when an
installation fails. The formats of the files (APK, signatures, splits, bundles) are in the
[chapter on formats](#ch-app-formats); permissions as a security mechanism are in
[chapter 48](#ch-security).

## What the service does at each boot {#sec-pkg-boot}

`PackageManagerService`[]{.idx key="PackageManagerService"} (*PMS*, service `package`) starts early, in
`startBootstrapServices()`: almost every other service asks it something. It has no database. At each boot
it reads its state files, then it scans the directories of applications and compares:

1. the partitions of the image, in the order of `PackagePartitions`: `/system`, `/vendor`, `/odm`, `/oem`,
   `/product`, `/system_ext`, with their directories `app`, `priv-app` and `overlay`, and `/system/framework`;
2. the applications delivered by the active modules, in `/apex/NAME/app` and `priv-app`;
3. `/data/app`, the installed applications.

Several threads read the manifests in parallel (`ParallelPackageParser`). The result of each reading is
stored in `/data/system/package_cache`[]{.idx key="File!/data/system/package\_cache"}, so the next boot does
not parse the binary XML again. The events give the effect, for 153 packages:

```
                                        first boot     after a restart of the framework
boot_progress_pms_start                    10425 ms       268492 ms
boot_progress_pms_system_scan_start        12653 ms       268560 ms
boot_progress_pms_data_scan_start          14386 ms       268877 ms
boot_progress_pms_scan_end                 14390 ms       268880 ms
boot_progress_pms_ready                    14467 ms       268943 ms
```

The scan of the system takes 1.7 s without the cache, and 0.3 s with it (the second time, the files are
also in the page cache of the kernel, so not all of the gain comes from the parser).
The directory of the cache has a checksum of the fingerprints of the partitions as its name: after an update, it is made
again, so the first boot after an update is slower ([chapter 21](#ch-boottime)).

| Class (package `pm`) | Work |
|-----------------------------|--------------------------------------------------------------|
| `PackageManagerService` | entry point, locks, permissions of the callers |
| `ComputerEngine` | all the *questions*, on a snapshot of the state, without a lock |
| `InitAppsHelper`, `ScanPackageUtils` | the scan at boot |
| `PackageInstallerService`, `PackageInstallerSession` | sessions: receive and check the files |
| `InstallPackageHelper` | the installation itself |
| `Settings`, `PackageSetting` | the state and its files |
| `Installer` | client of the daemon `installd` |
| `SharedLibrariesImpl` | `<uses-library>` and static libraries |
| `AppsFilterImpl` | which application may see which other one |
| `UserManagerService` | users and profiles |

: Main classes of the package manager {#tbl-pkg-classes}

The class `Computer`[]{.idx key="Computer (package manager)"} deserves a word. All services ask questions about
applications and permissions, all the time. Since Android 12 they do not wait for the lock of the
installations: they read an immutable snapshot, and a change makes a new snapshot.

## An installation, step by step {#sec-pkg-install}

### Sessions {#sec-pkg-sessions}

Every installation is a *session*[]{.idx key="Installation session"} of `PackageInstaller`: `adb install`, a
store, or your updater. An installer creates it, writes one or more files, and commits. Nothing changes on
the device before the commit, and the commit is all or nothing.

```{.sh include="26-splits/session.sh"}
```

`examples/26-splits` uses this script to install an application in two parts, a base and its French
resources, and to add the German ones later. Then it tries three installations that the system must refuse:

```
Failure [INSTALL_FAILED_INVALID_APK: Full install must include a base package]
Failure [INSTALL_FAILED_VERSION_DOWNGRADE: Downgrade detected: Update version code 1 is older
         than current 2]
Failure [INSTALL_FAILED_UPDATE_INCOMPATIBLE: Existing package org.example.splits signatures do
         not match newer version; ignoring!]
```

### From the commit to the first start {#sec-pkg-commit}

```{.seq caption="Installation of an application" #fig-pkg-install}
participants: Installer, PackageManager, installd, artd, ActivityManager
Installer -> PackageManager: createSession(), write, commit()
PackageManager: check the session: names, versions, signatures
PackageManager: verifiers, user action if needed
PackageManager: prepare: parse, choose the ABI, rename
PackageManager: scan and reconcile
PackageManager -> installd: create /data/user/0/NAME
PackageManager -> artd: dexopt, reason "install"
PackageManager -> ActivityManager: stop the old version
PackageManager: commit: new state in memory and on disk
PackageManager --> Installer: status
PackageManager --> ActivityManager: PACKAGE_ADDED, PACKAGE_REPLACED
```

1. **Seal and validate.** `commit()` closes the session. `validateApkInstallLocked()` parses the manifest
   of each file, and checks that all have the same package name, the same version and the same signature.
   For an update, the certificate must be the one of the installed version, or one of its successors
   (rotation of keys).
2. **Verify.** If the device has a verifier, it receives a broadcast and answers yes or no. If the installer
   has no right to install silently, the user sees a dialog now.
3. **Prepare** (`preparePackage()`). The file moves from the temporary directory
   `/data/app/vmdlSESSION.tmp` to its final place, with a random name. The native libraries are placed
   for the ABI of the device, or stay in the APK.
4. **Scan and reconcile.** The same code as at boot makes a `PackageSetting`; the application receives its
   UID, or keeps it. `ReconcilePackageUtils` compares with everything that is installed: shared UIDs,
   libraries, downgrade.
5. **Dexopt.** The ART Service asks `artd` to run `dex2oat` ([chapter 27](#ch-art)). For an installation from
   the shell the filter is `verify` if there is no profile. In our log, 72 ms.
6. **Commit** (`commitPackagesLocked()`). The processes of the old version are stopped, the maps in memory
   change under the lock, `packages.xml` is written.
7. **After.** Broadcasts inform the launcher, the settings, the backup. The old code directory is not deleted
   immediately: the log says "Delaying the deletion [...] by 86400000ms or till the next reboot", because a
   process may still use it.

Five installations in a row of our small application took between 235 and 526 ms, the time of `pm install`
included. The log of one of them, shortened:

```
17:58:39.920 I dex2oat64: /apex/com.android.art/bin/dex2oat64 --output-vdex-fd=8 ...
17:58:39.990 I dex2oat64: dex2oat took 71.522ms (38.097ms cpu) (threads: 4) ...
17:58:39.996 I ArtService: Dexopt result: [packageName = org.example.states] ...
17:58:39.998 I PackageManager: Waiting for app process to die: org.example.states (...
17:58:40.002 I PackageManager: Update package org.example.states code path from ... to ...
17:58:40.031 I PackageManager: installation completed for package:org.example.states. Final code
        path: /data/app/~~uKqpdlucAS92AWCH_nwgtg==/org.example.states-ltlsC-fEpIPmsuh81nZI8A==
```

Note the order: the new version is compiled *before* the old one is stopped, so the user loses it for a few
tens of milliseconds only.

The application is now installed, but in the *stopped* state (`stopped=true notLaunched=true` in `dumpsys
package`): it receives no broadcast before the first start by the user ([chapter 31](#sec-am-cookbook)).

### The files {#sec-pkg-files}

```
/data/app/~~uKqpdlucAS92AWCH_nwgtg==/org.example.states-ltlsC-fEpIPmsuh81nZI8A==/
    base.apk                           system    system    apk_data_file
    split_config.de.apk                system    system    apk_data_file       (if any)
    lib/arm64/                         system    system    apk_data_file       (if extracted)
    oat/x86_64/base.odex, base.vdex    system    all_a296  dalvikcache_data_file
/data/user/0/org.example.states/       u0_a296   u0_a296   app_data_file       after the unlock
/data/user_de/0/org.example.states/    u0_a296   u0_a296   app_data_file       before the unlock
```

The two random parts of the path (Android 11 and later) prevent an application from testing if another one is
installed by looking for its directory. So never write such a path in a script: ask for it with `pm path`.

PMS runs as the user `system`. It has no right to create the directory of another user, or to give it an SELinux
label. `installd`[]{.idx key="installd"}, a daemon that runs as `root` with nine capabilities, does this small list of dangerous
operations: create, delete, measure and move the data directories, and prepare the profiles. This separation is
in the 2014 course, and it is still good design.

### When it fails {#sec-pkg-errors}

| Error `INSTALL_FAILED_...` | Usual cause |
|-----------------------------|---------------------------------------------------------------|
| `UPDATE_INCOMPATIBLE` | other signature: a debug build over a store build, or a system application signed with another platform key |
| `VERSION_DOWNGRADE` | smaller `versionCode`; `pm install -d` accepts it only for debuggable applications or builds |
| `NO_MATCHING_ABIS` | native libraries for another processor |
| `MISSING_SPLIT` | the APK is one part of a set |
| `MISSING_SHARED_LIBRARY` | `<uses-library>` that the device does not have |
| `TEST_ONLY` | built by Android Studio with the button "Run"; add `-t` |
| `OLDER_SDK` | `minSdkVersion` higher than the device |
| `DEPRECATED_SDK_VERSION` | `targetSdkVersion` too old |
| `INSUFFICIENT_STORAGE` | less free space than needed, plus a margin |
| `DUPLICATE_PERMISSION` | another application, with another key, already defines this permission |
| `SHARED_USER_INCOMPATIBLE` | the group of the shared UID has another signature |

: Frequent errors of installation {#tbl-pkg-errors}

The complete message is in the log with the tags `PackageManager` and `PackageInstallerSession`; the answer of
`adb install` is only its beginning.

## The state on the disk {#sec-pkg-state}

![From the images to the state files](figures/ch26-state.pdf){#fig-pkg-state width=88%}

| File | Content |
|--------------------------------------------|------------------------------------------|
| `/data/system/packages.xml` | one entry for each package: UID, code path, flags, certificates, key sets |
| `/data/system/packages.xml.reservecopy` | its copy, used when the first is damaged |
| `/data/system/users/0/package-restrictions.xml` | for each user: disabled, stopped, hidden, suspended |
| `/data/system/packages.list` | one text line for each package: name, UID, data directory, SELinux information, groups |
| `/data/misc/apexdata/com.android.permission/access.abx` | permissions given at the installation |
| `/data/misc_de/0/apexdata/com.android.permission/access.abx` | permissions given by the user, app ops |
| `/data/misc_de/0/apexdata/com.android.permission/roles.xml` | default telephone, SMS, home application... |

: State files of the packages {#tbl-pkg-state}

Two changes surprise people who know older versions. The permissions are not in `packages.xml` any more: a
separate service, written in Kotlin (`frameworks/base/services/permission`), keeps them[]{.idx
key="File!access.abx"}. And most files are not text.

### Binary XML {#sec-pkg-abx}

Since Android 12 the system writes its state in *ABX*[]{.idx key="ABX (binary XML)"}, "Android binary XML". It
is another format than the binary XML of an APK, and simpler: a sequence of tokens. It does not save space
first of all: it saves the time to transform numbers into text, and back.

```
00000000: 4142 5800 1032 ffff 0008 7061 636b 6167  ABX..2....packag
00000010: 6573 32ff ff00 0776 6572 7369 6f6e 6fff  es2....versiono.
00000020: ff00 0a73 646b 5665 7273 696f 6e00 0000  ...sdkVersion...
00000030: 256f ffff 000e ...                       %o....
```

- `41 42 58 00`: the magic, "ABX" and the version 0.
- `10`: event 0, start of the document, type 1, no value.
- `32`: event 2, start of an element; type 3, an interned string. The number `ffff` means "new string", then come
  its length, `0008`, and `packages`. The next time, this string is only the number `0000`.
- `6f`: event 15, an attribute; type 6, an integer: name `sdkVersion`, value `00000025`, that is 37.

On the device, `abx2xml`[]{.idx key="Command!abx2xml"} and `xml2abx` convert between both formats:

```sh
abx2xml /data/system/packages.xml - | grep -A3 'name="org.example'
abx2xml -i FILE                      # convert in place, to edit
```

For a disk image, or a device that does not start any more, `examples/26-abx` contains a reader for the PC, in
Python and in `awk`. Its test compares it with `abx2xml` on three real files; the texts are identical.

::: tip
Do not edit `packages.xml` on a running device: the service has the state in memory and writes the whole file
again at the next change. Stop the framework first (`stop`), edit, `start`. And change the copy
`.reservecopy` too, or remove it.
:::

`packages.list` stays a text file, because native programs without Binder read it: `run-as`, `logd`,
`simpleperf`. The library is `libpackagelistparser`.

## Identity {#sec-pkg-identity}

### UIDs {#sec-pkg-uid}

At its first installation, an application receives an *app ID*[]{.idx key="App ID"} between 10000 and 19999, and
keeps it until it is removed. The UID of its processes combines it with the user of the device: `UID = user ×
100000 + app ID`. So `u0_a296` is 10296 for the owner of the device, and the same application would be 1010296 for
the user 10.

| App ID | Used for |
|----------------|-----------------------------------------------------------|
| 1000-9999 | system: `system`, `radio`, `shell`... (`android_filesystem_config.h`) |
| 10000-19999 | applications |
| 20000-29999 | the group of the cache directory of the same application |
| 50000-59999 | the group shared by the copies of an application for all users |
| 90000-98999 | isolated processes started by an application zygote |
| 99000-99999 | isolated processes |

: Ranges of identifiers {#tbl-pkg-uid}

With `android:sharedUserId`[]{.idx key="sharedUserId"}, several packages signed with the same key have one UID, so
one another's files and permissions. The attribute is deprecated since Android 10, but the platform still uses it:
`android.uid.system`, `android.uid.phone`, `android.uid.systemui` and nine others on our device. To leave it, a
package adds `sharedUserMaxSdkVersion`: new installations receive their own UID, devices already installed do not
change, because moving the data of an existing UID is too dangerous. The strategies that would do it are disabled in
the code (`SharedUidMigration`).

### Several users {#sec-pkg-users}

The code of an application is on the device once. Its data, its state and its permissions exist for each user. So
"installed" has two meanings: present in `/data/app`, and installed for this user.

```sh
pm create-user driver ; am switch-user 10          # needs a product with several users
pm install-existing --user 10 org.example.opal     # no copy: a change of state
pm uninstall --user 0 org.example.opal             # removed for the user 0 only
pm list packages -u --user 0                       # with those that are not installed
```

A *work profile* is a user too, attached to a parent and displayed with it. Cars and tablets run without a user on
the system user 0 (*headless system user mode*, see [chapter 65](#ch-variants)): a system application that assumes
"user 0 is the driver" fails there.

A last use of this mechanism is very practical: `pm uninstall --user 0` (or `pm disable-user`) removes a
preinstalled application from the eyes of the user, although its file is in a partition that nobody can write.

### Who sees whom {#sec-pkg-visibility}

Since Android 11 an application does not see the others, except some of the system and those it names in
`<queries>`[]{.idx key="Package visibility"}. `AppsFilterImpl` computes the table. When a call says "package not found"
for an application that exists, this is the first explanation; the log line contains `AppsFilter: interaction: ...
BLOCKED`. `dumpsys package queries` prints the table, and `pm log-visibility --enable PACKAGE` explains one case.

The same service answers `resolveActivity()`: it looks in the intent filters of all visible packages, sorts by
priority and by quality, and applies the choice of the user. For web links, a *verified link*[]{.idx key="Domain
verification"} opens the application directly: the application declares `android:autoVerify="true"`, the site
publishes the certificate of the application in `https://SITE/.well-known/assetlinks.json`, and an agent of the
device compares them (in AOSP, the application `com.android.statementservice`). It needs the network. To test, or for
a product without internet: `pm get-app-links PACKAGE` and `pm set-app-links --package PACKAGE STATE_APPROVED DOMAIN`.

## Updates {#sec-pkg-updates}

### Applications of the image {#sec-pkg-system}

A new version of a system application goes to `/data/app` and hides the one of the image. Its flags show it:
`UPDATED_SYSTEM_APP`[]{.idx key="Updated system application"}. The rules:

- The signature must be the same.
- The update keeps the privileges of the original (`priv-app`, platform signature).
- `pm uninstall PACKAGE` removes only the update; the version of the image comes back.
- After an update of the system, PMS compares the version numbers. If the image has a newer version, the copy in
  `/data` is deleted. If not, the copy stays, with the libraries of the new system: test this case.
- An application removed from the new image is removed from the device, except if the user had an update of it in
  `/data`; then it continues as a normal application, without privileges.

`-Stub.apk` with a compressed `.apk.gz` is a variation of the same idea: the image contains a small package, and the
complete one is decompressed in `/data` at the first boot. It saves space in a partition that is almost full.

### Staged sessions and rollback {#sec-pkg-rollback}

A session with the option `--staged`[]{.idx key="Staged installation"} is checked now and applied at the next boot. This
is the normal way for APEX modules ([chapter 53](#ch-updates)), and useful for groups of packages that must change
together (`install-create --multi-package`).

With `--enable-rollback`, `RollbackManagerService`[]{.idx key="RollbackManagerService"} (Android 10) keeps the old APK,
and can copy the data. If the new version crashes again and again, `PackageWatchdog` calls the rollback without any help.
For a product, this protects an application of the device better than an update system written by hand. It needs the
permission `MANAGE_ROLLBACKS` or `TEST_MANAGE_ROLLBACKS`, and the package on a list.

### Large files, small storage {#sec-pkg-incremental}

*Incremental installation*[]{.idx key="Incremental installation"} (Android 11) starts an application before it is
complete. The kernel module `incfs` shows the whole APK, and asks for a missing block when somebody reads it.
`adb install --incremental` uses it for large games, with a signature v4 file next to the APK.

*Archiving* (Android 15) is the opposite: `pm archive PACKAGE` deletes the code and the cache, and keeps the data and
the icon. A touch on the icon asks the store to install it again.

## Who may install {#sec-pkg-who}

- `INSTALL_PACKAGES`, a privileged permission: silent installation. The shell, a store of the image, a device owner
  or your updater have it ([chapter on two system applications](#ch-system-apps)).
- `REQUEST_INSTALL_PACKAGES`: an ordinary application can create a session, and the user must accept, first the
  installer (app op), then each package.
- An installer that already installed the package can update it without a question, under conditions on the target
  SDK (`UPDATE_PACKAGES_WITHOUT_USER_ACTION`).

PMS keeps the origin of a package: the installer, who gave the order, and since Android 14 the *update owner*. A store
can thus prevent another one from replacing its applications without a question to the user.

A *verifier* is a system application with the permission `PACKAGE_VERIFICATION_AGENT`. It receives each installation
before it happens. AOSP has none (the log says "No required verifiers"); the Google applications contain one. Android 17
contains a second check, the *developer verification*[]{.idx key="Developer verification"}: a service of the device answers
if the certificate belongs to a registered developer. In AOSP the mechanism is present and empty:

```
# pm get-developer-verification-policy
0
# pm get-developer-verification-service-provider
No verification service provider specified.
```

For an embedded product, this place is interesting: a small verifier in the image that accepts only the certificates of
your company closes the installation of other software, without any change in PMS.

::: {.history title="From the 2014 course"}
Slide 270 describes the package manager with "10 kloc": one class did all the work, with the installation, the permissions
and the resolution of intents. Today the package `com.android.server.pm` has more than 200 entries, the installation alone
is 5500 lines (`InstallPackageHelper`), sessions replaced the copy of a file to `/data/app` in Android 5.0, and the
permissions have their own service. What did not change: `installd`, the scan at each boot, one UID for one application,
and the fact that `packages.xml` is the first file to look at.
:::

## The pm command {#sec-pkg-cookbook}

| Command `pm`[]{.idx key="Command!pm"} | Effect |
|----------------------------------------|---------------------------------------|
| `list packages -f -s`, `-3`, `-d`, `-U` | with paths; system, others, disabled, with the UID |
| `path PKG` | the files of the application |
| `dump PKG` | the state of one package, asked to several services |
| `install -t -g -d FILE` | accept test builds, give the permissions, accept a downgrade |
| `install --user 10 FILE` | for one user |
| `uninstall -k PKG` | keep the data |
| `clear PKG` | erase the data, as after an installation |
| `disable-user --user 0 PKG`, `enable PKG` | hide a system application; show it again |
| `disable PKG/.COMPONENT` | one component only |
| `suspend PKG`, `unsuspend PKG` | gray icon, cannot start |
| `grant PKG PERMISSION`, `revoke` | permissions of the user |
| `resolve-activity --brief -a ACTION` | who answers to this intent |
| `query-receivers --brief -a ACTION` | all receivers |
| `compile -m speed -f PKG` | compile now ([chapter 27](#ch-art)) |
| `art dump PKG` | state of the compiled code |
| `get-privapp-permissions PKG` | content of the allow list |
| `install-create`, `install-write`, `install-commit` | the three steps of a session |
| `trim-caches SIZE` | erase caches until this size is free |

: Cookbook of the command `pm` {#tbl-pkg-cookbook}

`cmd package` is the same program. `dumpsys package PKG` prints everything about one application: UID, versions,
signatures, permissions with their flags, state for each user, declared components.

::: exercises
1. Install an application twice and compare `pm path` and the inode numbers of the data directory. What changed,
   what did not?
2. Read the first 64 bytes of `/data/system/users/userlist.xml` with `xxd` and decode them by hand. Check with
   `examples/26-abx/abxread.py`.
3. Write a script that lists the applications that have the same UID as another one. Which ones could leave the group?
4. Install a second version of `examples/26-splits` with only one of the two languages. Which split stays? Why must a
   store use `-p`?
5. Remove `com.android.calendar` for the user 0. Where is this information stored? What happens after `pm
   install-existing`, and after a factory reset?
6. An update of the system contains version 5 of your application, and the devices in the field have version 6 in
   `/data`. Which one runs after the update? Which test do you add?
7. Your product must accept only packages signed by your company. Compare three solutions: a verifier, a device owner
   policy, and a change in PMS.
:::
