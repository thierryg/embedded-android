# Adding a System Service {#ch-new-service}

A product with its own hardware needs, sooner or later, a function that several applications share, that
continues without them, and that Android does not have. This chapter builds it from the interface to an
application: a service named `opal`, which controls an imaginary device with a level from 0 to 100.
Everything is in `examples/30-system-service`; it runs in the `system_server` of an unmodified Android 17,
with SELinux enforcing, and without a build of the system. The chapter shows both this experiment and what a
product writes in the source tree. The HAL below it is the subject of [chapter 26](#ch-hal).

## Is it the right place? {#sec-newsvc-choice}

`system_server` is the most expensive place to put code: an exception that is not caught restarts the whole
framework, a lock held for one minute too, and the code runs with the rights of the user `system`. Consider the
others first:

| Solution | A failure stops | Can be updated | Choose it when |
|:-------------------------------------|:-----------------|:----------------|:-----------------------------------|
| Library in the application | the application | with the application | only one application uses the device |
| Service of a privileged application (`bindService`) | this application | as an APK | several applications of the product share a function |
| Native daemon with an AIDL interface | the daemon; `init` restarts it | system image or APEX | C++ or Rust code, sockets, no need of the framework |
| HAL | the HAL process | vendor image | access to hardware that varies between boards |
| Service in `system_server` | the framework | system image or APEX | needs the state of the framework: users, windows, packages, power |

: Where to put a new function {#tbl-newsvc-choice}

Choose the last line if the service must check permissions per user, react to packages and users, hold a system-wide
state, and be available before the first application. That is the case that we treat; a daemon
written with [chapter 25](#ch-aidl) needs the sections about the interface, the manager, and SELinux only.

::: {.history title="From the 2014 course"}
The slides added the files in the middle of `frameworks/base`: the interface in `core/java/android/os`, the
class in `services/java`, a line in an `Android.mk`, and `ServiceManager.addService()` in `SystemServer`; the
application then called `ServiceManager.getService()` itself. The principle is intact. But this recipe
misses what a device now demands: a base class with boot phases, a [permission]{.idx key="permission!declared by the platform"}, an SELinux type (without
it nothing can register), an API file, and, if possible, *no* modification of the framework, which each new version would break.
:::

## The pieces {#sec-newsvc-pieces}

![The pieces of the service and their processes](figures/ch30-pieces.pdf){#fig-newsvc-pieces width=88%}

Eight pieces have to agree. The table gives their place in the example, in a product, and in the framework itself:

| Piece | `examples/30-system-service` | Service of AOSP (for instance `serial`) |
|:--------------------------|:----------------------------------|:-------------------------------------------|
| Interface | `aidl/` | `core/java/android/hardware/serial/` |
| Manager | `framework/`, a shared library | same directory, `Context.getSystemService()` |
| Implementation | `service/src/` | `services/serial/java/` |
| Native half | `service/jni/` | `services/core/jni/`, or a daemon |
| Start | an overlay of a resource | `SystemServer.java` |
| Permission | `resources/`, a package | `core/res/AndroidManifest.xml` |
| SELinux type | `system_ext` policy | `system/sepolicy` |
| API description | none: private library | `core/api/current.txt`, `system-current.txt` |

: The pieces of a service {#tbl-newsvc-pieces}

## The interface and its manager {#sec-newsvc-manager}

The interface is a contract between two classes that are built together, so it does not have to be a stable one [@aosp-stable-aidl]. It has two
files. The first goes from the application to the service:

```{.java include="30-system-service/aidl/org/example/opal/IOpalManager.aidl"}
```

The second, `IOpalListener`, goes the other way. It is declared `oneway`: a service of `system_server` never
waits for an application, since the application can be slow, frozen, or malicious, and the waiting thread
would hold a lock of the system.

Applications do not see these interfaces. They see a [manager]{.idx key="manager (class of the framework)"}, an ordinary class that hides Binder:

```{.java include="30-system-service/framework/src/org/example/opal/OpalManager.java" snippet="manager"}
```

It looks trivial, but it fixes four decisions that are difficult to change later:

- **The exceptions.** `RemoteException` means that `system_server` died. The application will die with it, so there is
  nothing to handle: `rethrowFromSystemServer()` turns it into an unchecked exception. In
  2014, managers logged it and returned a false value: the caller then believed a wrong answer.
- **The threads.** A callback arrives on a Binder thread. `addOnLevelChangedListener(Executor, ...)` makes the application
  choose where its code runs.
- **The names.** `setLevel`, `addOnLevelChangedListener`, and `OnLevelChangedListener` follow the
  [API guidelines](https://android.googlesource.com/platform/developers/docs/+/refs/heads/master/api-guidelines/index.md),
  which the tool `metalava` checks in the framework.
- **The absence.** `get()` returns `null` on a product without the service. An application must be able to ask.

## The service {#sec-newsvc-service}

### Life cycle {#sec-newsvc-life}

The class that `system_server` starts extends [`SystemService`]{.idx} ([chapter 30](#ch-system-server)). It creates the object, publishes
it, and does the rest in the boot phases:

```{.java include="30-system-service/service/src/org/example/opal/server/OpalService.java" snippet="lifecycle"}
```

`onStart()` runs in the critical path of the boot: a millisecond here is a millisecond for the user. It must not
call another service, that may not exist yet. The phases tell when it can:

| Phase | Value | What works |
|:--------------------------------------------|------:|:------------------------------------------------|
| `PHASE_WAIT_FOR_DEFAULT_DISPLAY` | 100 | the display has a size |
| `PHASE_WAIT_FOR_SENSOR_SERVICE` | 200 | sensors |
| `PHASE_LOCK_SETTINGS_READY` | 480 | lock settings |
| `PHASE_SYSTEM_SERVICES_READY` | 500 | the other services can be called |
| `PHASE_DEVICE_SPECIFIC_SERVICES_READY` | 520 | the services of the product, such as ours |
| `PHASE_ACTIVITY_MANAGER_READY` | 550 | broadcasts |
| `PHASE_THIRD_PARTY_APPS_CAN_START` | 600 | `bindService()` to applications |
| `PHASE_BOOT_COMPLETED` | 1000 | everything; the home screen is there |

: The boot phases {#tbl-newsvc-phases}

::: warning
A service started by the mechanism of the section [below](#sec-newsvc-start) is created *after* phase 500. Our first
version restored its level in `PHASE_SYSTEM_SERVICES_READY`: no error, no log, and a level that was never
restored. The first phase that it receives is 520. The phases may also run on several threads at the same time
(`InitThreadPoolExec:OnBootPhase_520_...` in the log): never assume the main thread.
:::

### A call {#sec-newsvc-call}

A method of the interface runs on a Binder thread, together with others, and with the identity of the caller:

```{.java include="30-system-service/service/src/org/example/opal/server/OpalServiceImpl.java" snippet="setlevel"}
```

The order of the lines is the lesson:

1. **Permission first**, before looking at the arguments. A service that validates them first tells
   an attacker about its state.
2. **Validation.** Never trust the manager: a hostile application calls the Binder object directly.
3. **Who?** `Binder.getCallingUid()` must be read *before* [`clearCallingIdentity()`]{.idx}.
4. **`clearCallingIdentity()`**: until then, a call to the settings would be made with the rights of
   the application, and refused. After it, the service acts as itself, thus the permission must already be verified.
   `finally` restores the identity, since the thread will serve another caller.
5. **Two locks.** `mLock` protects the fields and is never held during a call. `mWriteLock` puts the
   writes in order, and is held during the access to the device, which can be slow. `getLevel()` needs only the first, so a
   read never waits for the hardware.
6. **Listeners last**, without `mLock`. [`RemoteCallbackList`]{.idx} removes the dead ones. The policy given to its builder,
   `FROZEN_CALLEE_POLICY_ENQUEUE_MOST_RECENT`, keeps only the last event for a frozen application, instead of a queue that
   fills its Binder buffer.

In the framework, one annotation replaces the first line: `@EnforcePermission` in the AIDL file makes the compiler
generate the verification, and an error if the implementation forgets to call it. `aosp/0001-opal-framework.patch`
uses it.

### Dump and shell {#sec-newsvc-dump}

Without them, a service cannot be diagnosed on a device in the field. Both are methods of `Binder`:

```{.java include="30-system-service/service/src/org/example/opal/server/OpalServiceImpl.java" snippet="dump"}
```

`dump()` is called for `dumpsys opal` and for each bug report. It must be fast, take no lock that another
thread may hold for ever, and contain no personal data. The history with the caller of each change is the part that is
missed the most often, and the first one that one looks for:

```console
$ adb shell su root dumpsys opal
OPAL SERVICE (dumpsys opal)
  level=77 device=simulated listeners=1
  50 -> 50 by restored
  50 -> 77 by uid 10126 pid 2177
```

## Down to the hardware {#sec-newsvc-native}

The service has a class `OpalDevice` with four native methods, whose C++ half registers itself:

```{.cpp include="30-system-service/service/jni/opal_jni.cpp" snippet="jni"}
```

`RegisterNatives()` is preferable to the names `Java_org_example_...`: a wrong signature fails when the library is loaded,
at each start, and not at the first call, one day. The example keeps a simulated device, so that it runs everywhere.

But should JNI be there at all? In 2014 it was the only way to reach a HAL. Today a HAL is a Binder service that Java calls directly,
and JNI remains for what Binder does not give: a system call, an existing C library, shared memory. This is the
connection to the HAL of `examples/20-opal-hal`; almost all the services of `system_server` that have a HAL
contain a class of this form:

```{.java include="30-system-service/aosp/vendor/example/opal/service/hal/OpalHal.java" snippet="hal"}
```

`isDeclared()` reads the VINTF manifest: the hardware exists or not, whatever the state of the process. `waitForDeclaredService()` starts a lazy
HAL and waits. After `binderDied()`, the new HAL has lost every setting: the service writes them again, or
the user loses them without a message.

## Starting it in system_server {#sec-newsvc-start}

There are three doors into `system_server`:

**1. A line in `SystemServer.java`.** This is what AOSP does. For a product it is a patch of the
framework, to merge again at each version.

**2. A resource.** The array [`config_deviceSpecificSystemServices`]{.idx} of the framework contains class names. After its own
services, `SystemServer.startOtherServices()` starts each one, then runs phase 520. An overlay fills the array, and
no file of the framework changes:

```{.xml include="30-system-service/overlay/res/values/config.xml"}
```

A class that fails is logged as `BOOT FAILURE starting ...`, and the boot continues.

**3. An APEX.** Its manifest declares `<apex-system-service android:name="..." android:path="...jar"/>`. The
service is then updated with the module, without the system.

The class must also be found. The class path of `system_server` is not a constant any more: at each boot,
`derive_classpath` reads the files `/system/etc/classpaths/*.pb` and `/apex/*/etc/classpaths/*.pb`, small protocol buffers
that list the jars, and writes the variable `SYSTEMSERVERCLASSPATH`
in `/data/system/environ/classpath`. In a build, the file follows from one line of the product:

```make
PRODUCT_SYSTEM_SERVER_JARS += system_ext:opal-service
```

The same line makes `dex2oat` compile the jar with the class loader context of `system_server`. If the jar is
forgotten, `system_server` interprets it or compiles it at the first boot: this appears in the boot time ([chapter
15](#ch-boottime)).

## The permission {#sec-newsvc-permission}

A permission is a name with an owner. In the framework, it is declared in `core/res/AndroidManifest.xml` and belongs to
the package `android`. Outside, it needs a package of its own: `OpalResources.apk` has no code, only this:

```xml
<permission android:name="org.example.opal.permission.CONTROL"
        android:label="@string/permission_label"
        android:description="@string/permission_description"
        android:protectionLevel="signature|privileged"/>
```

The protection level decides who may receive it: `signature`, an application signed with the same key as the declarer;
`privileged`, an application in a directory `priv-app`. The second condition is not
sufficient: the build enforces `ro.control_privapp_permissions=enforce`, and an application whose privileged permission is not in an
allowlist *stops the boot*. The allowlist is a file, next to the declaration of the shared library:

```{.xml include="30-system-service/etc/org.example.opal.xml"}
```

Do not declare a permission in the application that uses it: if it is removed, or
installed after another application that declares the same name, the protection disappears.

## SELinux {#sec-newsvc-selinux}

`servicemanager` asks SELinux before each registration and each search ([chapter 49](#ch-selinux)). Each service has a type, and
the file [`service_contexts`]{.idx} associates the name with it. Two lines are enough for ours:

```text
# service.te
type opal_service, app_api_service, system_server_service, service_manager_type;
# service_contexts
opal                                      u:object_r:opal_service:s0
```

The attributes do the rest. The policy of the platform allows `system_server` to *add* everything that is
`system_server_service`, and all the applications to *find* what is `app_api_service`. With `system_api_service`, only
platform and privileged applications find it. Without the second line, the name gets the type
`default_android_service`, that nobody can add. The error is quoted here because everybody meets it:

```console
avc:  denied  { add } for  pid=885 uid=1000 name=opal scontext=u:r:system_server:s0
  tcontext=u:object_r:opal_service:s0 tclass=service_manager permissive=0
```

Here the type existed, but without the attribute `system_server_service`: the registration is refused, and `onStart()` throws a
`SecurityException`. An error on the other side is more discreet: if the caller may not *find* the
service, `getService()` returns `null`, as if it did not exist. On our device, `service check opal` answers "not found" to the user `shell` and "found"
to root, for the same service.

In a product, the two files go to a directory of `SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS`. In `system/sepolicy`, a
third file is necessary: `build/soong/service_fuzzer_bindings.go` must name a fuzzer for each service, or say
`EXCEPTION_NO_FUZZER`; the build fails otherwise.

## The API {#sec-newsvc-api}

There are two ways to give the manager to the applications.

**In the framework**, the class is registered in [`SystemServiceRegistry`]{.idx}, and `Context.getSystemService()` creates it:

```java
registerService(Context.OPAL_SERVICE, android.opal.OpalManager.class,
        new StaticServiceFetcher<android.opal.OpalManager>() {
            @Override
            public android.opal.OpalManager createService() throws ServiceNotFoundException {
                IBinder b = ServiceManager.getServiceOrThrow(Context.OPAL_SERVICE);
                return new android.opal.OpalManager(
                        android.opal.IOpalManager.Stub.asInterface(b));
            }
        });
```

`StaticServiceFetcher` keeps one object per process; `CachedServiceFetcher` keeps one per `Context`, for managers that
depend on the user, the display, or the resources. The modules, whose classes the framework cannot name, do the same in a *framework
initializer* (`WifiFrameworkInitializer`, `JobSchedulerFrameworkInitializer`).

The class is then visible, or not, according to its annotation:

| Surface | Marked by | File | Visible to |
|:----------------|:------------------------------|:----------------------------|:-------------------------------|
| public | nothing | `core/api/current.txt` | all the applications |
| system | `@SystemApi` and `@hide` | `core/api/system-current.txt` | privileged applications, `sdk_version: "system_current"` |
| module | `@SystemApi(client=MODULE_LIBRARIES)` | `core/api/module-lib-current.txt` | Mainline modules |
| test | `@TestApi` | `core/api/test-current.txt` | CTS |
| none | `@hide` | | code of the platform; applications are blocked |

: The API surfaces of the framework {#tbl-newsvc-surfaces}

The text files are the contract. `m update-api` writes them; a change that breaks a published line stops the build, and a review reads
these files first. An API of the platform also carries `@FlaggedApi` during its development ([chapter 10](#ch-build)). The
compatibility program forbids a product to modify the *public* surface: it may not add a class in
`android.*` for ordinary applications.

**In a shared library**, which is our choice, the class is in `org.example.opal.jar`, outside the framework. The XML file above declares it; an
application asks for it in its manifest, and does not install where it is absent:

```xml
<uses-library android:name="org.example.opal" android:required="true"/>
```

To publish it to other companies, [`java_sdk_library`]{.idx} replaces `java_library`: Soong then generates the
[stubs]{.idx key="API!stubs"}, the API files, and their verification ([chapter 38](#ch-customizing)).

## Building it, and running it without a build {#sec-newsvc-run}

In a tree, the modules of `aosp/vendor/example/opal/service/Android.bp` and one line of the product are sufficient:

```make
$(call inherit-product, vendor/example/opal/service/opal-service.mk)
```

The example goes further: it installs the same files on a device that runs. A `userdebug` build accepts it, after
`adb disable-verity` and `adb remount`, which puts a writable `overlayfs` above the partitions:

```{.seq caption="What check-system.sh does" #fig-newsvc-check}
participants: Script, Device, init, system_server
Script -> Device: disable-verity, reboot, remount
Script -> Device: jars, .so, 3 APKs, XML file
Script -> Device: systemserverclasspath.pb with one more jar
Script -> Device: policy (CIL), service_contexts, another hash
Script -> Device: reboot
init: the hash differs: compiles the policy with secilc
init: derive_classpath
init -> system_server: zygote starts it
system_server: loads the overlay, starts OpalService
Script -> system_server: application, dumpsys, cmd opal
```

Two steps are not obvious. The policy that `init` loads is precompiled in `/odm/etc/selinux`,
with the hashes of the policies that it was made from; when one hash differs, `init` compiles the CIL files
of all the partitions again. And `classpath.sh` adds an entry to a protocol buffer with standard tools; it writes the same bytes as its
Python version. The result, on the second virtual device:

```console
$ make check-system
ok   SELinux is enforcing
ok   the class path has the jar
ok   system_server started the class
ok   it lives in system_server
ok   the application reads the level
ok   dumpsys names the caller
ok   the shell may read
ok   the shell may not write
ok   restored from the settings
30-system-service: 14 passed, 0 failed
```

During the development, even this is too slow. `make check` starts the same `OpalServiceImpl` in a process of its own, with
`app_process` ([chapter 27](#ch-art)), registers it under the same name, and tests it in twenty seconds without a reboot.

### When it does not work {#sec-newsvc-debug}

| Symptom | Probable cause | Where to look |
|:------------------------------------------|:---------------------------------------|:-----------------------------|
| The class is never started | overlay not enabled, or bad target | `cmd overlay lookup android android:array/...` |
| `ClassNotFoundException` | jar absent from the class path | `/data/system/environ/classpath` |
| `UnsatisfiedLinkError` | library in another partition or namespace | `logcat -s linker` |
| `SecurityException` in `onStart()` | no SELinux type or attribute | `logcat -b all | grep avc` |
| `getService()` returns `null` | `find` refused to the caller | same, with the domain of the caller |
| The device restarts in a loop | exception in a phase, privileged permission not in the allowlist | `logcat -b crash`, `logcat -s PackageManager` |
| `system_server` killed after a minute | lock held during a call | traces in `/data/anr`, `Watchdog` |
| Works as root, not in the application | SELinux, permission, or `uses-library` | the three, in this order |

: Diagnosis of a new service {#tbl-newsvc-debug}

## Tests {#sec-newsvc-tests}

The design prepares them. `Injector` contains all that depends on the environment, so a unit test creates
`OpalServiceImpl` with a false one, on the host with Ravenwood or on the device. Above, an *instrumented* test plays the role of the
application, with and without the permission; `check-system.sh` is a version of it in shell. If the API is public, these tests become CTS-like tests of
the product, the only ones that will find a regression two versions later. [Chapter 64](#ch-testing) shows the tools.

The list below summarizes what a review of a new service verifies:

- a permission or a justification for each method, `DUMP` for `dump()`;
- no call to another process under a lock, `oneway` listeners;
- [death]{.idx key="Binder!death of a client"} of the clients, limits of the number of listeners and of the size of the parameters;
- several users: does the state belong to the device or to the user (`onUserStarting()`, `onUserStopping()`)?
- nothing slow in `onStart()`, measured in `SystemServerTiming`;
- [`dumpsys`]{.idx}, shell command, history, trace points;
- the behavior when the HAL is absent, and when it dies.

::: exercises
1. Run `make check`, then `make check-system`. Find in the log how long `OpalService` took to start, and compare it with the
   ten slowest services of the same boot.
2. Remove the attribute `system_server_service` from the CIL file and start the device again. What do `logcat`, `service check opal`,
   and `dumpsys opal` show? Do the same with `app_api_service`.
3. Add the method `getHistory()` to the interface, the manager, and the application. How do you limit the size of its
   result, and which permission should protect it?
4. The level now belongs to the user: each Android user has their own. Modify the storage and the service. Which callbacks of
   `SystemService` do you need, and which level applies to the device?
5. Replace the simulated device by the HAL of `examples/20-opal-hal`, with the class `OpalHal`. Kill the HAL while the service runs.
   What does the application see?
6. A colleague proposes to call the listeners while `mLock` is held, "to keep the order". Build the
   deadlock that this makes possible, although `IOpalListener` is `oneway`. (Think of an application that
   is in the same process as the service.)
7. Convert the service into a native daemon with the same AIDL interface. Which pieces of the table disappear, which ones
   remain, and what can the daemon no longer do?
:::
