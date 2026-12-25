# The Zygote {#ch-zygote}

Every Android application runs in its own process, and every process needs the runtime of [chapter 27](#ch-art), thousands of framework classes and several megabytes of resources. Building all that takes about one second of processor time. This chapter explains how Android pays this price once: a process called the zygote prepares everything, then each application is a copy of it, made by `fork()`. It follows a request on the zygote socket byte by byte, lists what happens in the child between the fork and the first line of the application, and presents the family of zygotes of Android 17, one of which is written in Rust and has no virtual machine.

## What the zygote prepares {#sec-zygote-preload}

The [zygote]{.idx key="zygote"} is a service of `init`, declared in `/system/etc/init/hw/init.zygote64.rc`:

```
service zygote /system/bin/app_process64 -Xzygote /system/bin --zygote --start-system-server
        --socket-name=zygote
    class main
    priority -20
    user root
    group root readproc reserved_disk
    socket zygote stream 660 root system
    socket usap_pool_primary stream 660 root system
    onrestart restart audioserver
    onrestart restart cameraserver
    onrestart restart netd
    ...
    task_profiles ProcessCapacityHigh MaxPerformance
    critical window=${zygote.critical_window.minute:-off} target=zygote-fatal
```

The property `ro.zygote`[]{.idx key="Property!ro.zygote"} chooses the file: `zygote64` for a device with 64-bit applications only, like our reference device, or `zygote64_32` when a second zygote serves 32-bit applications. The `onrestart` lines matter as much as the command: the zygote is the parent of the whole framework, so when it dies, the daemons that keep connections to the framework restart too.

`app_process64`[]{.idx key="app\_process"} creates the virtual machine and calls `ZygoteInit.main()`[]{.idx key="ZygoteInit"} (in `frameworks/base`, file `core/java/com/android/internal/os/ZygoteInit.java`). The method first calls `ZygoteHooks.startZygoteNoThreadCreation()`: from now on, creating a thread is an error. The reason is `fork()`[]{.idx key="fork()!and threads"} itself, which copies the calling thread only. A lock held by another thread at that moment would stay locked for ever in the child. The runtime obeys the same rule and stops its own threads, for the garbage collector and the compiler, before each fork (`ZygoteHooks.preFork()`).

Then `preload()` fills the memory that all the applications will share, in the order of the [table](#tbl-zygote-preload).

| Method | What is loaded | Why in the zygote |
|:----------------|:-------------|:------------|
| `preloadClasses()` | the classes named in `/system/etc/preloaded-classes` (18,738 lines), with their static initializers | initialized once; the file also decides which classes get a place in the boot image |
| `cacheNonBootClasspath...()` | class loaders of libraries outside of the boot class path, for example `org.apache.http.legacy` or the window extensions | opening a DEX file and its `.vdex` costs milliseconds |
| `preloadResources()` | drawables and colors of `framework-res.apk` | used by every theme |
| `maybePreload...Driver()` | the graphics allocator, the OpenGL ES and Vulkan drivers | big libraries with many relocations; no drivers if `ro.zygote.disable_gl_preload` is set |
| `preloadTextResources()` | fonts and hyphenation data | same reason |
| `HttpEngine.preload()` | the network stack of the module `com.android.tethering` | new, behind the flag `preload_httpengine_in_zygote` |
| `prepareWebViewInZygote()` | nothing but a reservation of address space for the WebView library | the library is loaded at the same address everywhere, so its relocated data can be shared |
| `warmUpJcaProviders()` | the cryptography providers | slow to find by reflection |
: What `ZygoteInit.preload()` loads {#tbl-zygote-preload}

The static initializers of 18,000 classes run as root, which would be dangerous if one of them had a bug. `preloadClasses()` therefore changes the effective user to 9999 (`nobody`) for the time of the loop, then takes root back.

The list of [preloaded classes]{.idx key="zygote!preloaded classes"} is made from profiles of real applications. A class that is missing costs a little time in each application; a class that is useless costs memory once and boot time at each start. `build/make/target/product/base_system.mk` copies the list `frameworks/base/config/preloaded-classes` into the image, unless the product already copies a file of its own to that place.

On our device, the events `boot_progress_preload_start` and `boot_progress_preload_end` say that the whole preload takes 328 ms:

```
$ adb logcat -d -b events | grep -E "boot_progress_(start|preload)"
12-24 16:17:42.843   627   627 I boot_progress_start: 4700
12-24 16:17:43.252   627   627 I boot_progress_preload_start: 5110
12-24 16:17:43.580   627   627 I boot_progress_preload_end: 5438
```

After a last garbage collection, `main()` forks [system_server](#ch-system-server), then waits for requests in `ZygoteServer.runSelectLoop()`.

::: {.history title="From the 2014 course"}
The slides show the same chain, `app_process`, `AndroidRuntime.cpp`, `ZygoteInit.java`, `preloadClasses()`, `startSystemServer()`, and it is still correct. What changed is the rest of the drawing: in 2014 there was one zygote, or two on the first 64-bit devices, one protocol handled in Java, and one kind of child. The sections below describe the seccomp filters, the mount namespaces, the pool of prepared processes and the four other zygotes that were added since.
:::

## The socket protocol {#sec-zygote-protocol}

The zygote does not use Binder. A process that has Binder threads could not fork safely, and Binder needs a `servicemanager` that the zygote should not depend on. It listens on the Unix socket `/dev/socket/zygote`, which `init` creates with the owner `root:system` and the mode 660.

[The protocol]{.idx key="zygote!protocol"} is text in one direction and binary in the other:

- a request is a number of arguments on a line, then one argument per line;
- the answer to a fork is a 32-bit number in big-endian order, the process number or a negative number, then one byte that says if the process uses a wrapper.

`ZygoteProcess.java` is the client, used by system_server only, and `ZygoteArguments.java` parses the arguments. The [table](#tbl-zygote-args) gives the main ones.

| Argument | Meaning |
|:-----|:--------|
| `--setuid=`, `--setgid=`, `--setgroups=` | identity of the new process |
| `--runtime-flags=` | bits of `Zygote.java`: debuggable, memory tagging, GWP-ASan, profileable... |
| `--mount-external-default` and others | which view of the shared storage to mount on `/storage` |
| `--target-sdk-version=` | compatibility behavior of the runtime |
| `--seinfo=` | label of the application, used to choose the SELinux domain |
| `--nice-name=` | name of the process |
| `--pkg-data-info-map=` | the only data directories that the process may see |
| `--invoke-with` | command to run in place of the plain process, for `wrap.sh` and debugging tools |
| `--start-child-zygote` | the new process is a zygote itself |
| `--usap-pool-enabled=`, `--query-abi-list`, `--get-pid`, `--boot-completed` | requests that do not fork |
| last argument | class whose `main()` runs: `android.app.ActivityThread` for every application |
: Arguments of a request to the zygote {#tbl-zygote-args}

The protocol is simple enough to be spoken by hand. The example `examples/22-zygote-client` builds the message like this:

```{.python include="22-zygote-client/zygotectl.py" snippet="fork"}
```

The zygote accepts one peer only, the user `system`, so the program sends the bytes through `su system nc -U /dev/socket/zygote`:

```
$ ./zygotectl.sh pid
pid 627
$ ./zygotectl.sh abi
abi x86_64,arm64-v8a
$ ./zygotectl.sh fork -n org.example.fork android.app.ActivityThread
pid 18923 wrapper 0
```

The third command made a real application process, without the activity manager. The log shows what happened next:

```
16:52:32.100   627   627 D Zygote  : Forked child process 18923
16:52:32.120 18923 18923 I Zygote  : Process 18923 created for org.example.fork
16:52:32.131   885  2825 W ActivityManager: No pending application record for pid 18923
                              (IApplicationThread android.app...@f2c06be); dropping process
```

The new process ran `ActivityThread.main()`, which registered with the activity manager as always. The activity manager looked for the start request that corresponds to this process, found none, and killed it. The whole life of the process took 31 ms, and it shows the division of the work: the zygote makes processes and asks no question; the activity manager decides which ones may live.

::: warning
Do this on a device that nobody else uses. The zygote is made for one client. After a fork it enters a native loop, `nativeForkRepeatedly()` in `core/jni/com_android_internal_os_ZygoteCommandBuffer.cpp`, that saves the return to Java between two launches and watches the newest connection only. When we wrote this example, a client that forked and disconnected left system_server waiting for an answer on the older connection: no application could start for three minutes, until another request arrived. A message with a wrong count of lines is worse: the zygote aborts, and the framework restarts. The programs of the example end each fork with a second request that brings the zygote back to its normal loop.
:::

```{.seq caption="Start of an application process, from the request to the first message" #fig-zygote-seq}
participants: system_server, zygote64, new process
system_server -> zygote64: 1 line per argument on the socket
zygote64: stops its helper threads, checks open files
zygote64 -> new process: fork()
zygote64 --> system_server: pid (4 bytes) and wrapper (1 byte)
new process: identity, mounts, seccomp, SELinux
new process: starts Binder threads, ActivityThread.main()
new process -> system_server: attachApplication() (Binder)
system_server --> new process: bindApplication()
```

## Between the fork and the application {#sec-zygote-specialize}

The child of the fork is still a zygote: root, with all the capabilities and the domain `u:r:zygote:s0`. [Specialization]{.idx key="zygote!specialization"} takes these rights away. The function `SpecializeCommon()` in `core/jni/com_android_internal_os_Zygote.cpp` does it in an order that is not free, because each step may need a right that a later step removes:

1. Keep the capabilities across the change of user (`PR_SET_KEEPCAPS`), empty the bounding set.
2. Create a mount namespace, mount the right view of the storage on `/storage`, hide the data of the other applications.
3. Create the cgroup of the process, `/sys/fs/cgroup/apps/uid_N/pid_M`.
4. Set the groups and the resource limits, then the group ID.
5. Install the [seccomp]{.idx key="seccomp!zygote"} filter. It comes before `setresuid()`, because a process without privileges could not install it without the flag `no_new_privs`, which would break the change of SELinux domain.
6. Set the user ID: from here the process is not root any more.
7. Configure the allocator: memory tagging level, GWP-ASan, zeroing of the memory.
8. Set the final capabilities: none for an application.
9. Change the SELinux domain with `selinux_android_setcontext()`.
10. Change the name of the process, and call the hooks that restart the threads of the runtime.

Before all this, `ForkCommon()` checked the open files. The zygote keeps descriptors open, the JAR files of the framework and a few sockets, and a child must not inherit one that it could abuse. `FileDescriptorTable` (`core/jni/fd_utils.cpp`) has a list of allowed paths; it opens the files again in the child, so that the parent and the child do not share a file position, and replaces the sockets by `/dev/null`. A vendor library that leaves a file open during the preload makes the zygote abort with a message like `Not allowlisted` or `Unsupported st_mode`: this is a classic failure when a product adds its own library to the preload.

### Mount namespace {#sec-zygote-mounts}

`ls /data/data` shows 152 directories on our device. The same command inside the mount namespace of the keyboard shows one:

```
# nsenter -t $(pidof com.android.inputmethod.latin) -m ls /data/data /data/user_de/0
/data/data:
com.android.inputmethod.latin

/data/user_de/0:
com.android.inputmethod.latin
```

[Application data isolation]{.idx key="data isolation"} is made by `isolateAppData()`: it mounts an empty `tmpfs` over `/data/data`, `/data/user` and `/data/user_de`, then binds the directory of the application from `/data_mirror`, a second mount of the same data that only the zygote may read. The permissions already forbade to read the data of the others; the point is to hide the names, because the list of installed applications is personal information. The property `persist.zygote.app_data_isolation` (default true) and the compatibility change `APP_DATA_DIRECTORY_ISOLATION` control it. Applications with the user `system`, like Settings, keep the full view.

### Seccomp and SELinux {#sec-zygote-seccomp}

`SetUpSeccompFilter()` chooses one of three filters, compiled from the lists `SECCOMP_*.TXT` of `bionic/libc`: the system filter for a user ID below 10000, the application filter, and the filter for application zygotes, which must keep `setresuid()`. A call that is not in the list sends `SIGSYS` to the process. The status files of `/proc` show the result:

```
                       Uid    Groups                   CapEff            Seccomp  Filters
zygote64               0      1065 3009                000001ffffffffff  0        0
system_server          1000   1001...1032 3001...3012  0000001a06887c20  2        1
webview_zygote         1053   50079                    00000000000001c0  2        2
com.android.launcher3  10084  9997 20084 50084         0000000000000000  2        1
```

The [SELinux domain]{.idx key="SELinux!seapp\_contexts"} depends on data that the zygote receives and does not judge: the user ID, `seinfo`, and the name. libselinux compares them with the lines of `seapp_contexts`, from the most precise to the most general. system_server changes twice: the table gives it `system_server_startup`, where the runtime may still create the memory of its JIT compiler, then `SpecializeCommon()` moves it to `system_server`, where it may not. The `neverallow` rules at the top of `system/sepolicy/private/seapp_contexts` guarantee that no application receives one of these two domains. [Chapter 49](#ch-selinux) reads this file in detail.

### The first lines of Java {#sec-zygote-java}

The child returns to `ZygoteConnection.handleChildProc()`, then `ZygoteInit.zygoteInit()` sends `System.out` to the log, installs the default handler of uncaught exceptions, calls `nativeZygoteInit()`, which opens `/dev/binder` and starts the Binder thread pool, and finds the `main()` of the class named in the request. The method is not called there: it is returned as a `Runnable` to `ZygoteInit.main()`. This removes from the stack of the application all the frames of the zygote. For an application, the class is always `android.app.ActivityThread`, and its first action is to call the activity manager: [chapter 31](#ch-am) continues from this point.

## Copy on write, measured {#sec-zygote-cow}

After `fork()`, the parent and the child share all their pages, marked read-only. The first write to a page makes a private copy: this is [copy on write]{.idx}. The gain can be measured with `/proc/PID/smaps_rollup`, which gives for each process the pages present (RSS), the same with each page divided by its number of users (PSS), and the state of the pages. A page that is *dirty* and *shared* in a child was written by the zygote before the fork and not modified since.

The example `examples/22-cow` reads this file for all the children of the zygote:

```
$ ./cow.sh -n 5 < data.txt
   pid      rss      pss     file   zygote  private  name
   627   193572    30814   136968    44044    12560  zygote64
   885   429804   226423   197768    43052   188984  system_server
  2782   336720   158423   154908    44360   137452  com.android.systemui
  3062   258564    87176   152700    42116    63748  com.android.launcher3
  2996   174596    30422   110360    42316    21920  com.android.settings
  2934   161976    34245    93212    42156    26608  com.android.phone
49 children: sum of rss 6201 MB, sum of pss 902 MB
pages of the zygote: 2065 MB seen by the children, 43 MB in memory
```

The 49 children use 902 MB of memory. Without sharing they would use 6.2 GB, on a device that has 3.8 GB. Two thirds of the difference come from file pages, the code and the DEX files, which any program shares. The last line is the part of the zygote: 43 MB written once serve as 2065 MB.

The column `zygote` is almost constant, between 42 and 44 MB of 44: the children write very little in the pages that they inherit. This is the result of a long work:

- the objects of the boot image and of the zygote heap are in their own spaces, which the garbage collector does not move (`Zygote space` in the traces of [chapter 27](#sec-art-gc));
- the zygote compacts its heap before the first fork, so that the free space of its last pages is not used by the children;
- `ForkCommon()` calls `mallopt(M_PURGE_ALL)` before the fork, which gives the free pages of the native heap back to the kernel;
- the mark bits of the garbage collector are outside of the objects.

::: tip
The table explains two common mistakes with memory. The sum of the RSS of the processes counts the shared pages 49 times and says nothing. And killing an application does not free its RSS, only its private pages: 22 MB for Settings above, not 175. [Chapter 32](#ch-memory) uses this distinction for the whole system.
:::

## Prepared processes: the USAP pool {#sec-zygote-usap}

The event `am_proc_start` is written when the zygote has answered with the pid, and `am_proc_bound` when the new process has called the activity manager: about 20 ms on our device, for the specialization and the start of `ActivityThread`. The fork comes before. The [USAP pool]{.idx} (unspecialized application process) takes it out of the waiting time: the zygote forks a few children in advance, and they wait, still generic, on the socket `usap_pool_primary`. A start request then goes to one of them, which only has to specialize itself. The socket is the one that `init` creates in the `.rc` file above.

The feature is off in AOSP. It is controlled by properties with the prefix `dalvik.vm.`, or by the same names in the namespace `runtime_native` of the device configuration, read again every minute at most:

| Property | Default | Meaning |
|:-----|:--|:-------|
| `usap_pool_enabled` | `false` | use the pool |
| `usap_pool_size_max` | 3 | number of processes that wait |
| `usap_pool_size_min` | 1 | level at which the pool is filled without delay |
| `usap_refill_threshold` | 1 | number of used processes that triggers a refill |
| `usap_pool_refill_delay_ms` | 3000 | delay of the refill, to let the application that starts use the processors |
: Properties of the USAP pool (`ZygoteConfig.java`, `ZygoteServer.java`) {#tbl-zygote-usap}

A request with one of the arguments of `INVALID_USAP_FLAGS` in `ZygoteProcess.java`, for example `--invoke-with` or `--start-child-zygote`, always goes to the zygote itself.

The pool is disabled on the reference device. We enabled it on a second, private device with `setprop dalvik.vm.usap_pool_enabled true`; the change
takes effect within a minute, without a restart:

```console
ZygoteProcess: usapPoolEnabled = true
ZygoteServer: USAP Pool status change: ENABLED
zygote  : Delayed USAP Pool refill. New USAPs: 3
```

Three children named `usap64` appear. Each one shows 60 MB in the column RSS, but 1.8 MB of PSS and 320 KB of private memory: a waiting
process costs almost nothing. Three seconds after each launch, the log shows `New USAPs: 1`.

The gain was within the noise of our virtual device. Four cold starts of Settings took 830 to 1067 ms without the pool, median 852 ms, and
710 to 895 ms with it, median 766 ms. The fork itself lasts a few milliseconds here, so it cannot explain the difference: measure on your own hardware, with
many repetitions, before you enable this in a product.

## A family of zygotes {#sec-zygote-family}

Android 17 has five kinds of zygote, shown in the [figure](#fig-zygote-family). All of them do the same thing, prepare then fork; they differ by what they prepare.

![The zygotes of Android 17 (yellow) and their children](figures/ch22-family.pdf){#fig-zygote-family width=88%}

### WebView {#sec-zygote-webview}

[webview_zygote]{.idx key="zygote!webview\_zygote"} is a child zygote: `zygote64` forks it with `--start-child-zygote` and the class `WebViewZygoteInit`. It runs with the user 1053, keeps only the capabilities needed to change identity, and loads the WebView library. The processes that decode web pages, which are the most exposed of the system, are its children with isolated users.

### Application zygote {#sec-zygote-app}

An application can have a zygote of its own for its [isolated services]{.idx key="isolated process"}, those that run with a temporary user and no permission. A browser uses it to start its sandboxed processes quickly. Two attributes are needed, and a class that does the preload:

```{.xml include="22-zygote-species/AndroidManifest.xml" snippet="preload"}
```

The service has `android:isolatedProcess="true"` and `android:useAppZygote="true"`. The activity manager starts the zygote at the first need and kills it five seconds after its last child (`KILL_APP_ZYGOTE_DELAY_MS`). This zygote runs code of the application, so the kernel must limit it: a second seccomp filter, `install_setuidgid_seccomp_filter()`, allows `setresuid()` to the 100 isolated users reserved for this application only (90000 to 98999, by groups of 100).

### zygote_next and native services {#sec-zygote-next}

The Java runtime is a heavy load for a service that is written in C++ or Rust. Android 17 adds [native services]{.idx key="service!native"}: an isolated service can have the attribute `android:nativeService="true"`, and its process has no virtual machine at all. The public API is `<android/native_service.h>`, level 37. The system loads the library and calls one function:

```{.cpp include="22-zygote-species/jni/species.cpp" snippet="entry"}
```

```{.xml include="22-zygote-species/AndroidManifest.xml" snippet="native"}
```

These processes come from [zygote_next]{.idx key="zygote!zygote\_next"}, a new program written in Rust, in `system/zygote`. Its README describes a server that is independent of what it launches: a *species*, a library given on the command line, knows how to preload and how to specialize. The device has one, `libzygote_species_android_native.so`; the tree also contains a species for managed applications, which is not on the device. The protocol is not text any more: the socket `/dev/socket/zygote_next` is of type `seqpacket`, one message per packet, and the messages are FlatBuffers described in `zygote-messages/schemas/messages.fbs`. On the Java side, `NativeZygoteProcess.java` implements the same interface as `ZygoteProcess.java`.

In `/system/etc/init/zygote_next64.rc` the service is `disabled`. It starts at the first native service, when `ServiceRecord` calls `NativeZygoteProcess.prewarmNativeZygote()`, or at boot if `persist.zygote.zygote_next.start_on_boot` is true. A small client, `zygote_cli`, speaks its protocol:

```
# ps -A -o PID,PPID,RSS,NAME | grep zygote
  627     1 193412 zygote64
 2848   627  88756 webview_zygote
20060     1  48132 zygote_next
# zygote_cli /dev/socket/zygote_next IdentityQuery
IdentityQueryResponse { name: "zygote_next", species: "android-native-app", arch: "x86_64" }
```

::: note
Do not stop `zygote_next` by hand. We did: the property `zygote.zygote_next.server_ready` stayed `true`, because the `onrestart` line that clears it does not run for `ctl.stop`. system_server believed that the server was ready, could not connect, and every native service failed with `Failure starting process`. `setprop zygote.zygote_next.server_ready false` repaired it.
:::

The example `examples/22-zygote-species` contains the same small bound service four times, in Java and in C++, with and without a zygote of its own:

```
$ adb shell am instrument -w org.example.species/.Report
service pid ppid uid rss_kb preload_pid bind_ms
Managed 26962 627 99008 97968 0 43
ManagedPreloaded 26987 26977 90006 96228 26977 44
Native 26996 20060 99009 17484 0 13
NativePreloaded 27001 27000 90007 16904 27000 26
```

Column `ppid` proves the four origins. The resident memory goes from 98 MB to 17 MB, and the time from `bindService()` to the connection from 43 to 13 ms. When the four services start again a moment later, the managed one needs 20 ms and the native one 12 ms: the process is only a part of the cost. The first native service of the device is slower, because `zygote_next` must start: we measured 319 ms.

| Zygote | Program | Started | Preloads | Children |
|:-------|:-----|:------|:-------|:------|
| `zygote64`, `zygote` | `app_process`, Java and C++ | at boot | framework | system_server, applications |
| `webview_zygote` | child of `zygote64` | after the boot | WebView library | renderers |
| `<package>_zygote` | child of `zygote64` | first service with `useAppZygote` | the class of `zygotePreloadName` | isolated services |
| `zygote_next` | Rust | first native service | native framework libraries | native isolated services |
| `<package>_zygote_native` | child of `zygote_next` | first native service with `useAppZygote` | library of the application | native isolated services |
: The zygotes of Android 17 {#tbl-zygote-family}

## Going further {#sec-zygote-further}

- `frameworks/base/core/java/com/android/internal/os/`: `ZygoteInit`, `ZygoteServer`, `ZygoteConnection`, `ZygoteArguments`; the native part is in `core/jni/com_android_internal_os_Zygote.cpp`.
- `system/zygote/README.md` and `TESTING.md` for the Rust implementation.
- The guide to native services and to the application zygote is in the reference of the manifest element `<service>` [@android-service-element].
- [Chapter 21](#ch-boottime) measures the place of the zygote in the boot time.

::: exercises
1. Run `examples/22-cow` before and after the start of three applications. How much does the sum of the PSS grow for each one? Compare with their RSS.
2. Find in the event log the time between `am_proc_start` and `am_proc_bound` for ten applications. What is in this interval, and what is not?
3. With `nsenter`, compare `/storage` in the mount namespace of `zygote64`, of an application and of the shell. Which arguments of the request make the difference?
4. Change `examples/22-zygote-species` so that the managed preload allocates and fills an array of 20 MB. Measure the PSS and the private memory of two instances of `ManagedPreloaded`. What happens if the service writes in the array?
5. Write the message that asks the zygote for a process with the user 1000 and the class `android.app.ActivityThread`. Which rule of `ZygoteArguments` or `Zygote.applyUidSecurityPolicy()` applies? What would happen with the user 0?
6. A vendor adds a library to the preload. It opens `/dev/vendor0` and keeps the descriptor. What happens at the next boot, and where is the check?
7. Why does the seccomp filter of the application come before `setresuid()`, but the filter that limits `setresuid()` in an application zygote come after it?
:::
