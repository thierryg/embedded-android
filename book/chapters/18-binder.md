# Binder in the Kernel {#ch-binder}

Almost every operation of an application is a call to another process: showing a window, reading a
contact, vibrating. Android makes these calls with one mechanism, Binder, whose core is a driver of the kernel. This
chapter answers two questions. What does the driver really do, that a socket does not? And what do
the messages, the numbers, and the errors that you meet in a log or in a trace mean? Everything here
is observed without `libbinder`, with small C programs that speak to `/dev/binder` directly. The
interfaces and the generated code come in [chapter 25](#ch-aidl).

## Why not a socket {#sec-binder-why}

Linux has pipes, UNIX sockets, shared memory, and System V queues. Binder exists because a system of
services needs four properties that none of them gives together:

- **[Object references]{.idx key="Binder!object reference"}.** A message can contain an *object*. The receiver gets a number, valid only in its
  own process, with which it can call the object, or give it to a third process. The kernel guarantees that
  nobody can invent a reference: having one is a right, in the sense of a
  [capability]{.idx key="Capability (security)"}.
- **An identity that cannot be forged.** Each call arrives with the uid, the pid, and optionally the SELinux context of
  the caller, written by the kernel.
- **Threads and priorities.** The driver chooses the thread that executes the call, gives it the priority of
  the caller, and asks for more threads when all are busy.
- **Life cycles.** The kernel counts the references. It tells the owner of an object that nobody
  uses it any more, and it tells the users that the owner is dead.

One more property concerns speed: the data are copied once, not twice.

::: {.history title="From the 2014 course"}
The course presented Binder as an "ORB like CORBA or COM", chosen because "System V IPC leaks resources in the
kernel". Both statements remain true: a System V semaphore survives the process that created it, whereas everything
that Binder holds disappears with the file descriptor. The files to look at were in
`/proc/binder`; they moved to debugfs, then to binderfs. Binder itself comes from
[OpenBinder]{.idx}, written at Be, then at Palm [@openbinder]. The driver left the staging area of Linux in version
3.19, and its reimplementation in Rust entered Linux 6.18 [@kernelnewbies-319; @kernelnewbies-618].
:::

### Two drivers {#sec-binder-drivers}

Linux 7.3.11 contains two implementations of the same protocol: `drivers/android/binder.c`, in C, and the directory
`drivers/android/binder/`, in [Rust]{.idx key="Binder!Rust driver"}. In the mainline kernel, the configuration chooses one of them:
`ANDROID_BINDER_IPC_RUST` depends on `!ANDROID_BINDER_IPC`. The kernel of Android compiles both, the C one in the image and the
Rust one as a module, and chooses at boot with the parameter `binder.impl` [@ack-binder]. Our device runs the Rust
driver:

```console
$ adb shell su root cat /sys/module/binder/parameters/impl
rust
$ adb shell su root dmesg | grep "Rust Binder"
[    1.108341] rust_binder: Loaded Rust Binder.
```

The parameter must be known before binderfs is mounted. When the Rust module loads, it asks the C driver to
unregister itself (`binder_try_unload_builtin()`, in `drivers/android/binder_pick.c`); if the C driver already serves a file system,
it stays, with a warning in the log. The names in this chapter are the ones of the user interface,
`include/uapi/linux/android/binder.h`, which is common to both. When the
behavior differs, the text says so.

## Objects, nodes, and handles {#sec-binder-nodes}

An object lives in the process that implements it. For the driver, it is two numbers: a *pointer* and a
*cookie*, which are the addresses of the C++ object and of its reference counter, and which the driver
never follows. When an object crosses the driver for the first time, the driver creates a
[node]{.idx key="Binder!node"}: the owner, the two numbers, the counters, and a queue. When a node is given to another
process, the driver creates a *reference* in that process, with a small integer: the
[handle]{.idx key="Binder!handle"}.

![One object, one node, two references. A handle has no meaning outside its process](figures/ch18-nodes.pdf){#fig-binder-nodes width=88%}

Handles are like file descriptors: per process, small, reused. One of them is special.
**[Handle 0]{.idx key="Binder!handle 0"}** designates, in every process, the
[*context manager*]{.idx key="Binder!context manager"}: the process that called `ioctl(BINDER_SET_CONTEXT_MGR_EXT)`. This solves the
problem of the first reference: without any object, a process can already call one, and ask it for the others. The context manager of
Android is `servicemanager`. There is one for each device of the driver; a second candidate receives `EBUSY`, and the
security policy (`binder { set_context_mgr }`) says who may try.

An object travels as a `struct flat_binder_object` of 24 bytes in the middle of the data. The sender also gives
a table with the positions of the objects, so that the driver finds them without understanding the
rest. The driver replaces the content according to who sends and who receives:

| Sender writes | Receiver | Receiver reads |
|:----------------------------------|:------------------------------|:----------------------------------------|
| `BINDER_TYPE_BINDER`, its pointer | another process | `BINDER_TYPE_HANDLE`, a handle |
| `BINDER_TYPE_HANDLE`, its handle | the owner of the object | `BINDER_TYPE_BINDER`, the pointer |
| `BINDER_TYPE_HANDLE`, its handle | a third process | `BINDER_TYPE_HANDLE`, another handle |
| `BINDER_TYPE_FD`, a descriptor | any process | `BINDER_TYPE_FD`, a new descriptor |
| `BINDER_TYPE_PTR`, `..._FDA` | HIDL only | a buffer, an array of descriptors |

: The objects that the driver translates {#tbl-binder-objects}

The second line explains an elegant property of the C++ and Java libraries: an object that comes back home becomes the local
object again, and calls to it are function calls.

## The conversation with the driver {#sec-binder-protocol}

A process opens the device, checks the version of the protocol (8 on 64-bit systems), and maps an area
that the kernel will fill:

```{.c include="18-raw-binder/rawbinder.c" snippet="open"}
```

After this, everything passes through one ioctl, [`BINDER_WRITE_READ`]{.idx key="Binder!BINDER_WRITE_READ"}. It takes two buffers. The first contains
*commands* for the driver, `BC_*`; the second receives *returns* from the driver, `BR_*`. Each entry is a 32-bit code followed by a
structure whose size is encoded in the code itself. A call with an empty read buffer only sends; a call with a read buffer executes the commands and then waits.
`libbinder` accumulates its commands in a parcel, `mOut`, and sends them with the next wait: one system call
sends a reply and waits for the next request.

| Command or return | Direction | Meaning |
|:-------------------------------------------|:------------|:--------------------------------------------|
| `BC_TRANSACTION`, `BC_REPLY` | to driver | call an object; answer the last call received |
| `BR_TRANSACTION`, `BR_TRANSACTION_SEC_CTX` | from driver | a call for you, with the SELinux context |
| `BR_REPLY` | from driver | the answer to your call |
| `BR_TRANSACTION_COMPLETE` | from driver | your message is accepted |
| `BC_FREE_BUFFER` | to driver | the received data are no longer needed |
| `BC_ACQUIRE`, `BC_RELEASE` | to driver | one more, one less strong reference |
| `BC_INCREFS`, `BC_DECREFS` | to driver | the same for weak references |
| `BR_ACQUIRE`, `BR_RELEASE`, `BR_INCREFS`, `BR_DECREFS` | from driver | somebody uses your object; nobody does |
| `BC_ENTER_LOOPER`, `BC_REGISTER_LOOPER` | to driver | this thread serves the process |
| `BR_SPAWN_LOOPER` | from driver | please start another thread |
| `BC_REQUEST_DEATH_NOTIFICATION`, `BR_DEAD_BINDER` | both | tell me when the owner dies; it died |
| `BC_REQUEST_FREEZE_NOTIFICATION`, `BR_FROZEN_BINDER` | both | tell me when it is frozen or thawed |
| `BR_DEAD_REPLY`, `BR_FAILED_REPLY`, `BR_FROZEN_REPLY` | from driver | your call failed: see the section on errors |
| `BR_NOOP` | from driver | nothing (always first) |

: The protocol of the driver: the commands and returns in use {#tbl-binder-protocol}

A transaction is described by a `struct binder_transaction_data` of 64 bytes: the target (a handle for the sender, a pointer and a cookie
for the receiver), a `code` that identifies the method, flags, the address and the size
of the data, and the address and the size of the table of objects. The driver
fills `sender_pid` and `sender_euid`. Here is a complete call:

```{.c include="18-raw-binder/rawbinder.c" snippet="call"}
```

The example runs a client and a server which print every command. The first call, `shout("hello")`, gives this exchange (`>`: to the driver, `<`: from
it):

```
client  > BC_TRANSACTION            handle 0 code 0x1 flags 0x00, 16 bytes, 0 objects
server  < BR_NOOP
server  < BR_TRANSACTION_SEC_CTX    node 0x0 from pid 1695 uid 0 code 0x1 flags 0x00, 16 bytes
server    shout("hello") for pid 1695, uid 0, u:r:su:s0
server  > BC_FREE_BUFFER
server  > BC_REPLY                  flags 0x00, 16 bytes, 0 objects
server  < BR_NOOP
server  < BR_TRANSACTION_COMPLETE
client  < BR_NOOP
client  < BR_TRANSACTION_COMPLETE
client  < BR_REPLY                  flags 0x00, 16 bytes, 0 objects
client    the server says "HELLO"
client  > BC_FREE_BUFFER
```

The client receives `BR_TRANSACTION_COMPLETE` and `BR_REPLY` together. The driver could return the first one
immediately, but this would wake the client for nothing: for a synchronous call, it keeps it until the answer arrives.

```{.seq caption="A synchronous call: two system calls and two context switches" #fig-binder-call}
participants: Client, Driver, Server
Server -> Driver: ioctl: BC_ENTER_LOOPER, read
Server: sleeps
Client -> Driver: ioctl: BC_TRANSACTION, read
Driver: copies the data, chooses a thread
Driver --> Server: BR_TRANSACTION
Client: sleeps
Server: runs with the priority of the client
Server -> Driver: ioctl: BC_FREE_BUFFER, BC_REPLY, read
Driver --> Client: BR_TRANSACTION_COMPLETE, BR_REPLY
Client -> Driver: BC_FREE_BUFFER, with the next call
```

The second call of the example returns an object. The server creates it and writes its pointer, 0x1000; the client reads handle 1,
and takes a reference *before* it frees the buffer of the reply, because until then the buffer is what holds
the handle:

```
client  < BR_REPLY                  flags 0x00, 28 bytes, 1 objects
client  > BC_ACQUIRE                0x1
client  > BC_FREE_BUFFER
client  > BC_TRANSACTION            handle 1 code 0x1 flags 0x00, 4 bytes, 0 objects
server  < BR_INCREFS                0x1000
server  > BC_INCREFS_DONE           0x1000
server  < BR_ACQUIRE                0x1000
server  > BC_ACQUIRE_DONE           0x1000
server  < BR_TRANSACTION            node 0x1000 from pid 1695 uid 0 code 0x1 flags 0x00, 4 bytes
```

The 28 bytes are the object (24) and an integer that `libbinder` adds after it, the *stability* of the
interface, explained in [chapter 25](#ch-aidl). `BR_ACQUIRE` tells the server that the object is
used elsewhere: the C++ library then keeps it alive with `incStrong()`. When the last handle disappears,
`BR_RELEASE` arrives, and the object can be destroyed. This is a distributed reference counter, with one center,
the driver; cycles between two processes are therefore never collected, and are a classic leak.

## One copy {#sec-binder-memory}

With a socket, the data are copied to the kernel, then from the kernel. Binder allocates pages of the
kernel and maps the same pages in the receiver, so that the copy from the sender is the only one.

![The path of the data of a transaction](figures/ch18-copy.pdf){#fig-binder-copy width=72%}

The area that the receiver has mapped when it opened the driver is an *address space*, not memory. `libbinder` asks for 1 MB minus two pages (`BINDER_VM_SIZE`
in `ProcessState.cpp`), so 1016 KB on a system with pages of 4 KB. The driver accepts at most 4 MB,
and refuses a writable mapping: the receiver can only read. Physical pages arrive when a transaction needs them, and stay for the
next one; a shrinker gives them back when the system lacks memory. In `system_server`, 264 KB of
the 1016 were present:

```console
$ adb shell su root grep -A3 binderfs/binder /proc/$(pidof system_server)/smaps
7bb6543ae000-7bb6544ac000 r--p 00000000 00:21 4             /dev/binderfs/binder
Size:               1016 kB
Rss:                 264 kB
```

A buffer belongs to the receiver until it sends `BC_FREE_BUFFER`. Three consequences:

- **The [limit of 1 MB]{.idx key="Binder!size limit"} is per process, not per call.** All the transactions that a process has received and not
  finished share its area. A service with 16 busy threads and 100 KB per call has reached
  the limit. The caller gets an error, although it did nothing wrong.
- **One-way calls may use only half of the area.** They wait in a queue, so a client could fill everything. This
  half (`free oneway space: 520192` in the statistics) protects the synchronous calls.
- **Large data go beside.** Send the descriptor of a memory area (`memfd`, dma-buf) and keep
  Binder for the message. Images, sounds, and database cursors work this way.

Our program `states` looks for these limits on a server that has mapped only 128 KB:

```console
# ./world ./states /dev/binder
the server maps 131072 bytes
largest synchronous call:      131072 bytes
one byte more:                 BR_FAILED_REPLY, extended error: No space left on device
largest one-way call:          65536 bytes
one-way call 7 of 8000 bytes:  BR_ONEWAY_SPAM_SUSPECT
one-way call 8 of 8000 bytes:  BR_ONEWAY_SPAM_SUSPECT
one-way call 9 of 8000 bytes:  BR_FAILED_REPLY, extended error: No space left on device
```

The last lines come from a server that does not read its messages. When less than a tenth of the area remains for one-way
calls, the driver looks at the sender: if it owns more than 50 buffers, or more than a quarter of the area, it receives
[`BR_ONEWAY_SPAM_SUSPECT`]{.idx key="Binder!one-way spam"}, for which `libbinder` writes *"Process seems to be sending
too many oneway calls"* and the stack in the log. The message designates the guilty one,
where the error would fall on the next innocent caller.

## Threads {#sec-binder-threads}

A process that offers objects gives threads to the driver. A thread calls `BC_ENTER_LOOPER` if the
process decided to create it (the main thread, the first of the pool), or `BC_REGISTER_LOOPER` if the driver asked for it. The driver
keeps the list of the threads that wait. Its choice for a new transaction, in
`Process` and `Transaction` of the Rust driver, follows this order:

1. If a thread of the target already waits for the end of a call that led to this one, take it. A calls B, which
   calls A: the second call runs on the thread that made the first one, as a recursive function call would. This
   avoids the deadlock of a process with one thread.
2. Otherwise, take a thread that waits.
3. Otherwise, put the transaction in the queue of the process. The first thread that finishes takes it.

When a thread returns with work and no other thread waits, the driver replaces the `BR_NOOP` at the beginning of the buffer by
`BR_SPAWN_LOOPER`, if the maximum is not reached. The maximum, given by `ioctl(BINDER_SET_MAX_THREADS)`, counts
only the threads that the *driver* asks for. The default of `libbinder` is 15
([`DEFAULT_MAX_BINDER_THREADS`]{.idx key="Binder!number of threads"}); with the thread of `startThreadPool()`, an ordinary process has therefore 16 threads. `system_server`
asks for 31, `servicemanager` for 0.

```{.seq caption="Nested calls: the thread A1 executes the call that comes back" #fig-binder-nested}
participants: Thread A1, Thread B1, Thread A2
Thread A1 -> Thread B1: f()
Thread A1: waits for its reply
Thread B1 -> Thread A1: g(), during f()
Thread A1: executes g()
Thread A1 --> Thread B1: reply of g()
Thread B1 --> Thread A1: reply of f()
Thread A2: was free and was not used
```

This has a cost for the programmer: a method can run on a thread that is already in the middle of another operation of the same process, with
its locks taken. A recursive lock then hides an inconsistent state; a normal one stops everything. The rule is
the same as for callbacks: never make a Binder call with a lock held.

**[One-way calls]{.idx key="Binder!one-way call"}** (`TF_ONE_WAY`) return as soon as the driver has queued them. The driver guarantees their order for one object:
it delivers the next one only when the buffer of the previous one is freed. For two different objects,
even in the same process, there is no order at all. Between synchronous and one-way calls to the same object,
there is none either.

### Priorities {#sec-binder-priority}

For the time of a synchronous call, the thread of the server receives the scheduling policy and the priority of the client, and gets its own back
at the reply. Without this, an animation that calls a service would wait like the background process that this service usually serves. The
server of [chapter 25](#ch-aidl) prints its own nice value in a method; the client starts with `nice -n -10`:

```
read(1) from pid 15021 uid 0, thread 14971, nice 0
read(2) from pid 15064 uid 0, thread 15023, nice -10
```

Two details matter. An object can have a *minimum* priority, under which it never runs, for all its clients. And a
[real-time priority]{.idx key="Priority inheritance!Binder"} is inherited only if the object asks for it
(`FLAT_BINDER_FLAG_INHERIT_RT`, set by `setInheritRt()` in C++); the services of audio do. This flag is an addition of the
Android kernel: mainline transmits only the nice value.
The rest of the scheduler context is not inherited: the control group of the server stays the same.

## Death, freezing, and errors {#sec-binder-death}

### Death {#sec-binder-deathnote}

A process that dies closes its descriptors, and closing the driver destroys its nodes. Every process
that asked for it with `BC_REQUEST_DEATH_NOTIFICATION` receives [`BR_DEAD_BINDER`]{.idx key="Binder!death notification"}, with a number that it chose:

```{.c include="18-raw-binder/client.c" snippet="death"}
```

```
server    exits, the kernel tells the clients
client  < BR_NOOP
client  < BR_DEAD_BINDER            0xdead
client  > BC_DEAD_BINDER_DONE       0xdead
client  > BC_TRANSACTION            handle 1 code 0x1 flags 0x00, 0 bytes, 0 objects
client  < BR_NOOP
client  < BR_DEAD_REPLY
```

The first version of this client waited forever. The notification is work for the *process*; the driver
gives it only to a thread that entered the loop. The same trap exists with `libbinder`: a program that
calls `linkToDeath()` without starting its thread pool is never told anything.

Death notifications are the backbone of the robustness of Android. `ActivityManagerService` learns this way that an application crashed,
`servicemanager` removes the name of a dead service, and `WindowManagerService` removes the windows of a dead client.

### Freezing {#sec-binder-freeze}

Android stops the processes of cached applications with the [freezer]{.idx key="Freezer!Binder"} of cgroup v2 ([chapter 32](#ch-memory)). A frozen
process cannot answer: its callers would wait forever, and one-way calls would accumulate. The framework therefore first tells
the driver, with `ioctl(BINDER_FREEZE)`, for a pid and with a delay:

```{.c include="18-raw-binder/states.c" snippet="freeze"}
```

If transactions are in progress at the end of the delay, the ioctl returns `EAGAIN` and the process is not frozen. Afterwards, a synchronous
call fails immediately, one-way calls are kept, and `BINDER_GET_FROZEN_INFO` tells what happened during the freeze:

```
BINDER_FREEZE:                 done
call to a frozen process:      BR_FROZEN_REPLY
one-way to a frozen process:   BR_TRANSACTION_PENDING_FROZEN
BINDER_GET_FROZEN_INFO:        sync_recv=3 async_recv=1
after the thaw:                BR_REPLY
```

`sync_recv` has two bits: a synchronous call arrived after the freeze (bit 0), or while it was being installed (bit 1).
The framework (`CachedAppOptimizer`) kills an application for which bit 0 is set: the caller has received an error, and the state of
the two sides may be different. Two additions reduce the damage. `BC_REQUEST_FREEZE_NOTIFICATION` tells a
service that a client is frozen, so that it stops sending callbacks. And with the flag `TF_UPDATE_TXN`, a new one-way call
*replaces* the identical one that waits in the queue of a frozen process: only the last volume level is useful, not the
forty before it.

### The errors {#sec-binder-errors}

| Return | In `libbinder` | In Java (`android.os`) |
|:------------------------|:-----------------------------|:----------------------------------------------|
| `BR_DEAD_REPLY` | `DEAD_OBJECT` | `DeadObjectException` |
| `BR_FROZEN_REPLY` | `FROZEN_OBJECT` | `DeadObjectException` (1) |
| `BR_FAILED_REPLY` | `FAILED_TRANSACTION` | `DeadObjectException`, or `TransactionTooLargeException` |

: The errors of the driver and their names above it {#tbl-binder-errors}

(1) `FrozenObjectException` where the flag `enable_frozen_object_exception` is on.

`BR_FAILED_REPLY` covers everything that the driver refuses: a full area, a denial of SELinux, an invalid object or descriptor. The precise reason is available with `ioctl(BINDER_GET_EXTENDED_ERROR)`, which
returns an `errno`: `ENOSPC` for a full area, `EPERM` for the security policy. Java guesses: in
`android_util_Binder.cpp`, a failure with a parcel of more than 200 KB becomes `TransactionTooLargeException`, and a
smaller one becomes `DeadObjectException`. The second name is misleading when the remote area was filled by others.

## Security {#sec-binder-security}

The driver checks each transaction at four levels.

1. **The reference.** Without a handle, there is no call. An application obtains one from `servicemanager` or from a
   service that chose to give it.
2. **SELinux.** The hooks `binder_transaction`, `binder_transfer_binder`, and `binder_transfer_file` check that the domain of
   the sender may `call` the domain of the receiver, `transfer` a reference, and that the receiver may use the file
   ([chapter 49](#ch-selinux)).
3. **The identity.** `sender_euid` for all calls; the pid for synchronous calls only. A one-way call arrives with
   *pid 0*: when it is executed, the sender may be dead and its pid given to another. Never base a permission on a pid.
4. **The context.** A node with the flag `FLAT_BINDER_FLAG_TXN_SECURITY_CTX` receives the SELinux context of the caller with
   each transaction. `servicemanager` needs it to decide who may find which service.

`libbinder` exposes the identity as `getCallingUid()`. Outside a transaction, the function returns the identity of the process itself: a service that saves work for another thread must
save the uid too. The reverse operation, `clearCallingIdentity()`, does not remove anything in the driver: it changes a variable of the thread, so
that the checks which follow see the service in place of its client.

## The three devices and binderfs {#sec-binder-devices}

The names `/dev/binder`, `/dev/hwbinder`, and `/dev/vndbinder` are three
[*contexts*]{.idx key="Binder!context"}: three context managers, three sets of nodes, and no way to pass an object from one to another.

| Device | Context manager | Use | On our device |
|:------------------|:----------------------|:-----------------------------------------------|:------------------|
| `/dev/binder` | `servicemanager` | the framework, applications, AIDL HALs | 125 processes |
| `/dev/hwbinder` | `hwservicemanager` | HALs in HIDL, before AIDL replaced it | not started |
| `/dev/vndbinder` | `vndservicemanager` | services between processes of the vendor | not present |

: The Binder devices {#tbl-binder-devices}

The three files are links to [binderfs]{.idx}, a file system whose files are devices [@kernel-binderfs]. Each mount of binderfs
is a new, empty world: its own contexts, its own nodes. A container needs exactly this. It is also a perfect
laboratory. The program `world` of the example leaves the mount namespace of the system, mounts a new
binderfs on `/dev/binderfs`, and executes a command:

```{.c include="18-raw-binder/world.c" snippet="world"}
```

Since `/dev/binder` points to `/dev/binderfs/binder`, unmodified programs use the new driver instance. A second
`servicemanager` runs in it, and knows nobody:

```console
# ./world -s service list
Found 1 services:
0	manager: [android.os.IServiceManager]
```

[Chapter 26](#ch-hal) uses the same tool to test a HAL without modifying the device. The mounts of Android are *shared*: the
line with `MS_PRIVATE` is not optional. Without it, the new and empty file system would cover `/dev/binderfs` in every process of the device.

The file `/dev/binderfs/binder-control` adds a device with `ioctl(BINDER_CTL_ADD)`, and `features/` contains a file for each extension
of the protocol: `extended_error`, `freeze_notification`, `oneway_spam_detection`.

## servicemanager {#sec-binder-sm}

[`servicemanager`]{.idx} is the directory of the system: it associates names with objects. It is a small C++ program
(`frameworks/native/cmds/servicemanager`), one of the first services that `init` starts, and its death restarts the
framework, as [chapter 19](#ch-initrc) explains. It has one thread, no pool (its maximum is 0), and it aborts if
its own code makes a call that is not one-way (`CallRestriction::FATAL_IF_NOT_ONEWAY`): a directory that waits for a client
would stop everybody.

Its interface is itself in AIDL, `IServiceManager.aidl`. The table lists the methods that are used most; the number is the code
of the transaction, which appears in traces.

| Code | Method | Use |
|-----:|:-------------------------------|:------------------------------------------------------------|
| 1, 2 | `getService`, `getService2` | return the service; start it if it is declared and lazy |
| 3, 4 | `checkService`, `checkService2` | return it or null, immediately |
| 5 | `addService` | register a name |
| 6 | `listServices` | the names |
| 7 | `registerForNotifications` | be called when a name is registered |
| 9 | `isDeclared` | is this HAL in the VINTF manifest? |
| 14 | `registerClientCallback` | know when a lazy service has clients |

: The main methods of `IServiceManager` {#tbl-binder-sm}

Our program `sm` (`examples/18-raw-binder`; the command `sm` of Android is about storage) speaks to it with the raw protocol. The request starts with a *token* that `libbinder` checks: the policy of
StrictMode, the identifier of the work source, the four letters `SYST` (or `VNDR` for the library of the vendor), and the name
of the interface. Then comes the argument, a UTF-16 string:

```{.c include="18-raw-binder/sm.c" snippet="get"}
```

```console
$ adb shell /data/local/tmp/rb-sm get activity
activity: handle 1, interface android.app.IActivityManager
$ adb shell /data/local/tmp/rb-sm get opal
opal: not found, or not allowed
```

"Not found" and "not allowed" are the same answer on purpose. For each request, `servicemanager` looks for the label of the name in the files
`service_contexts`, and asks SELinux whether the domain of the caller may `add`, `find`, or `list` it. It also refuses the names that
applications try to register: the uid must be under 10000. The kernel log keeps the reason:

```
avc: denied { find } for pid=17265 uid=2000 name=opal.meter scontext=u:r:shell:s0
  tcontext=u:object_r:default_android_service:s0 tclass=service_manager permissive=0
```

Many clients never ask twice: `BackendUnifiedServiceManager`, in `libbinder`, keeps the proxies of the services that every process uses, and
`ActivityManagerService` transmits a few of them to each new application (`getCommonServicesLocked()`).

## Observation {#sec-binder-observe}

**The state files.** The mount option `stats=global` creates `/dev/binderfs/binder_logs`, readable by root:

| File | Contents |
|:----------------|:--------------------------------------------------------------------------------|
| `state` | all the processes: threads, nodes with the list of their users, references, queues |
| `stats` | counters of each command and return, for the driver and per process |
| `transactions` | the transactions in progress: the first file to read when the system hangs |
| `proc/PID` | the state of one process |

: The files of `binder_logs` {#tbl-binder-logs}

```console
$ adb shell su root cat /dev/binderfs/binder_logs/stats
...
proc 885
context binder
  threads: 110
  requested threads: 0+27/31
  free oneway space: 520192
  buffers: 0
  nodes: 696
  refs: 1416 s 1416 w 1416
```

`0+27/31` reads: 0 threads requested and not yet started, 27 started, 31 at most. When the middle number stays at the maximum and
`buffers` grows, the pool is exhausted; `libbinder` also writes *"binder thread pool (31 threads) starved for 120 ms"*.

**The threads of a call.** `debuggerd -b PID`, or the traces of an ANR, show stacks that stop in `IPCThreadState::talkWithDriver`. The state `transactions` gives
the other end: *outgoing* transactions of this thread, *incoming* transactions of the server.

**The traces.** `/sys/kernel/tracing/events/binder` contains events for the commands, the returns, the choice of the thread, and the priority. Perfetto collects
them and draws an arrow from the client to the server ([chapter 62](#ch-tracing)).

**`dumpsys --pid`, `--thread`, `--clients`.** They ask the driver, through `libbinderdebug`, which process implements a service, how many threads it has, and who uses it.
The driver has no request for this: the library reads the text of `binder_logs`, in the form that the C driver writes. The Rust driver writes the references on one line and uses other flags for the threads. We compared them on the same image:

| Command | C driver | Rust driver |
|:-----------------------------------|:-------------------------------------|:-----------------------------|
| `dumpsys --clients SurfaceFlinger` | `Client PIDs: 3108, 3000, 2770, 893, 411` | `Client PIDs:` (empty) |
| `dumpsys --thread SurfaceFlinger` | `Threads in use: 0/5` | `Threads in use: 5/5` |

: The same commands with the two drivers (Android 17 QPR2, kernel 6.18) {#tbl-binder-dumpsys}

With the Rust driver, do not conclude that a service has no client or that its pool is full. Read the lines `node` of `binder_logs/proc/PID`, which are correct: each one ends with the list of the processes that hold a reference.

::: warning
`service call` and the examples `sm` and `client` can send any code to any service. A transaction that a service does not expect can crash it. Practice in a
private world, or on a device that you can restart.
:::

## What a call costs {#sec-binder-cost}

The program `meter` of [chapter 25](#ch-aidl) measures a method that returns the array that it receives. Three runs of 5000 calls
on the virtual device give these ranges:

| Call | Median | 99% |
|:-------------------------------------|----------------:|-----------------:|
| ping (no data) | 19 to 21 µs | 78 to 271 µs |
| `echo()`, 4 bytes | 19 to 31 µs | 192 to 278 µs |
| `echo()`, 1 KB in each direction | 22 to 37 µs | 75 to 1103 µs |
| `echo()`, 16 KB in each direction | 29 to 39 µs | 84 to 191 µs |
| `echo()`, 256 KB in each direction | 902 to 987 µs | 2557 to 4507 µs |
| one-way call | 2 to 5 µs | 18 to 61 µs |

: Time of a Binder call on the virtual device (Rust driver, computer under load) {#tbl-binder-cost}

The absolute values depend on the computer; the relations between them do not.

- **Below 16 KB, the size does not matter.** A call costs two system calls, two wake-ups, and two switches
  between processes. The value depends first on the frequency of the processors and on the time that they need to leave a sleep state. A method called 1000 times to draw a screen is a design error: return a list.
- **Large calls are expensive for another reason than the copy.** Copying 256 KB takes some tens of microseconds. During this test,
  the *server* had 195 page faults per call, three times 64 pages: the array received, the array returned, and the parcel of the reply are
  large blocks that the allocator of the C library maps and unmaps each time ([chapter 22](#ch-bionic)).
- **A one-way call is not faster work.** The client only does not wait. If it sends faster than the server
  executes, the queue grows up to the limit of the area.
- **The 99th percentile is five to forty times the median.** It is the competition for the processors, and it is what the user sees. A method
  that must be regular needs the priorities of the section on threads, not a faster driver.



::: exercises
1. Run the example `./sm -v get activity` and explain each line. Which command would leak a handle if the program ran for months?
2. In a private world, start the example `server` and call it from `client` twice at the same time. How many threads execute the calls? Modify the server
   so that it has two.
3. Find with `binder_logs/state` which processes hold a reference to the node of `surfaceflinger`. Then use the lines `node` of `binder_logs/proc/PID`, and compare the two methods with `dumpsys --clients SurfaceFlinger`.
4. A service returns a list of 3000 objects of 400 bytes. It works in the laboratory and fails for one user out of a thousand. Explain, and propose two solutions.
5. In `states.c`, stop the frozen server with `SIGSTOP`, as the freezer of the system does, and send it five identical one-way calls, first without, then with `TF_UPDATE_TXN`. What does `binder_logs/proc/PID` show?
6. An application calls `getCallingPid()` in a one-way method to identify its client. What does it get, and what should it do?
7. Why does the driver refuse a writable mapping of its buffers? Describe an attack that it would permit.
:::
