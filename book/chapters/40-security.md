# The Security Model {#ch-security}

Android runs programs written by people who do not know each other, and that the user did not read.
Its security does not rest on the good behavior of these programs, but on the fact that each one runs
in a box that the kernel enforces. This chapter opens the box: the users and groups of Linux, used in
a way that no other system uses them; the permissions, which are decided in the framework; the
capabilities, the system call filter and the namespaces; the protections that the compiler adds to
the code. It ends with what a product must do. SELinux, which surrounds all of this, has its own
[chapter](#ch-selinux), and so do the [keys and verified boot](#ch-keys).

## One user per application {#sec-security-uid}

On a Unix server, a user identifier (UID) stands for a person. All the programs that this person
starts can read all their files. Android has another idea: **the user of the kernel is the
application**. When a package is installed, the package manager gives it a UID that no other package
has, and every process of this package runs with it [@aosp-app-sandbox]. The access control that Unix
has had for fifty years then does the isolation, and it is the kernel that enforces it: an
application that contains a native library, or that has been taken over by an attacker, stays in the
same box as an application written in Kotlin. The virtual machine of Java is *not* a security border.

The numbers are not taken from `/etc/passwd`. They are compiled into the C library, from
`system/core/libcutils/include/private/android_filesystem_config.h`, and each range has a meaning:

| Range | Owner |
|:----------------|:---------------------------------------------------------------------------|
| 0 | `root`: `init`, and a few services limited by their [capabilities](#sec-security-caps) |
| 1000 | `system`: `system_server`, and packages signed by the platform that ask for it |
| 1001 - 1999 | services of the platform: `radio` 1001, `keystore` 1017, `mediacodec` 1046 |
| 2000 | `shell`: what `adb shell` gives |
| 2900 - 2999, 5000 - 5999 | services of the manufacturer, declared in `config.fs` |
| 3000 - 3999 | groups that the kernel or a driver knows: `inet` 3003, `readproc` 3009 |
| 6000 - 7999 | services of the partitions: system, odm, product, system_ext |
| 10000 - 19999 | applications, one number per package (or per shared user) |
| 20000 - 29999 | SDK sandbox of the application (UID + 10000) |
| 30000 - 39999 | Private Compute Core processes |
| 50000 - 59999 | groups shared by the same application across users |
| 90000 - 99999 | isolated processes |

: The ranges of [UID and GID]{.idx key="UID!ranges"} (Android 17) {#tbl-security-uid}

The number that the kernel sees also contains the [human user]{.idx key="user (Android)"}: 100000 per
user, so that the application 10126 is 10126 for the first user and 1010126 for the user 10, two
different owners for the kernel. `ps` prints `u0_a126` and `u10_a126`. A tablet shared by a team, a
work profile, the driver and the passengers of a car: all of them rest on this multiplication
(`UserHandle.PER_USER_RANGE`).

A service of your product needs its own UID too. Never reuse `system` for a daemon: this gives it the
files of `system_server`. Declare a number in `config.fs`
[@aosp-config-fs], and the build generates the name for `chown` and `init`:

```ini
# device/example/opal/config.fs
[AID_VENDOR_OPAL]
value: 2901

[vendor/bin/hw/android.hardware.opal-service]
mode: 0755
user: AID_ROOT
group: AID_VENDOR_OPAL
caps: 0
```

::: warning
`android:sharedUserId` puts several packages in the same box: each one receives the files *and the
permissions* of all the others. The attribute is deprecated, but the UID 1000 is still shared by every
package that the platform certificate signs and that asks for `android.uid.system`. In a product, each
of these packages is as critical as `system_server`. Give a separate UID and a few signature
permissions instead.
:::

### Processes with less than an application {#sec-security-isolated}

Some code must have even fewer rights than its own application, typically code that reads content
from the network. A service declared with `android:isolatedProcess="true"` runs with a UID chosen at
each start, 99000 to 99999: it has no permission, no directory, no network, and may speak to almost no
service. The renderer of WebView uses this mechanism. An [app zygote]{.idx} (`android:useAppZygote`)
adds a parent process that has already loaded the code, for applications that need many isolated
processes; their numbers come from the range 90000 to 98999, one hundred per application.

The system does the same thing for itself. The parsers of media run in `media.swcodec`, a process of
the user `mediacodec` that can neither open a file nor a socket: it receives open file descriptors, and
nothing else.

## What the kernel checks {#sec-security-layers}

A UID is only the first check. [Figure](#fig-security-checks) shows the path of the two kinds of
requests that a process can make: a system call, and a call to a service over [Binder](#ch-binder).
They are not alternatives: each layer supposes that the previous one has failed.

![Two paths, two series of checks](figures/ch40-checks.pdf){#fig-security-checks width=68%}

The example `40-sandbox` measures these layers. The same probe, written in C++, attempts about twenty
operations in five different places: as root, from `adb shell`, under `run-as`, in an application, and
in an isolated service. Here is a part of its report:

| Attempt | `shell` | `run-as` | application | isolated |
|:-------------------------|:-------------|:-------------|:--------------------|:----------------|
| UID | 2000 | 10126 | 10126 | 99001 |
| SELinux domain | `shell` | `runas_app` | `untrusted_app` | `isolated_app` |
| bounding capabilities | all | all | none | none |
| seccomp filter | no | no | yes | yes |
| Internet socket | allowed | allowed | `EPERM` | `EACCES` |
| open `/dev/vndbinder` | `EACCES` | `EACCES` | `EACCES` | `EACCES` |
| read `/proc/1/cmdline` | allowed | `EACCES` | `ENOENT` | `EACCES` |
| `chroot()` | `EPERM` | `EPERM` | `SIGSYS` | `SIGSYS` |
| `io_uring_setup()` | `EACCES` | `EACCES` | `SIGSYS` | `SIGSYS` |
| execute a file it wrote | allowed | allowed | `EACCES` | cannot write |

: What each sandbox answers to the same attempts (Android 17, userdebug) {#tbl-security-probe}

The errors tell which layer said no. `EPERM` comes from the classic checks of the kernel: no
capability, or no permission `INTERNET` (the access to Internet sockets is given by the
group `inet` or by a program eBPF, not by SELinux). `EACCES` is most often SELinux. `ENOENT` is a
namespace or `hidepid`: the application does not even learn that the process 1 exists. `SIGSYS` is the
seccomp filter. When a program "works in `adb shell` and not in the application", this table is the
first place to look.

```{.cpp include="40-sandbox/jni/probe.cpp" snippet="attempt"}
```

The program needs a child process for each attempt, because the filter does not return an error: it
kills. It also shows a detail of the [Android runtime](#ch-art): ART installs its own handler for
`SIGSYS`, through `libsigchain`, so that the usual `signal()` is not enough to restore the default
action.

### The private view of the files {#sec-security-namespaces}

Since each application has its UID, it cannot read the directory of another one. But for a long time it
could learn that the directory exists: `stat("/data/data/com.example.bank")` answered `EACCES` instead of
`ENOENT`, and this was enough to list the installed applications. The zygote therefore gives each
application a [mount namespace]{.idx} where a `tmpfs` covers `/data/data`, `/data/user` and
`/data/user_de`, and in which only its own directories are mounted (`isolateAppData()` in
`frameworks/base/core/jni/com_android_internal_os_Zygote.cpp`). The device shows it: one directory seen
by an ordinary application, 153 by `system_server`.

```console
# for p in $(pidof com.android.camera2 system_server); do
>     readlink /proc/$p/ns/mnt; ls /proc/$p/root/data/data | wc -l; done
mnt:[4026533896]
1
mnt:[4026533859]
153
```

`/proc` is mounted with `hidepid=invisible,gid=3009`: a process that is not in the group `readproc`
sees only the processes of its own UID.

## How an application process loses its rights {#sec-security-specialize}

The zygote runs as root, and an application does not. The passage from one to the other happens in the
child, after `fork()`, in one function of 317 lines: `SpecializeCommon()`. The order of the operations is itself
a security property, and it answers many questions about "why is this not possible in an
application".

```{.seq caption="SpecializeCommon(): from root to an application" #fig-security-specialize}
participants: system_server, zygote64, Child, Kernel
system_server -> zygote64: package, UID, GIDs, seInfo, flags
zygote64 -> Child: fork()
Child -> Kernel: empties the capability bounding set
Child -> Kernel: unshare(CLONE_NEWNS), bind mounts of its data
Child -> Kernel: setgroups(), setrlimit(), setresgid()
Child -> Kernel: seccomp filter (needs CAP_SYS_ADMIN)
Child -> Kernel: setresuid(): root is lost here
Child -> Kernel: heap tagging, GWP-ASan
Child -> Kernel: capset(), then the SELinux context
Child: runs ActivityThread.main()
Child --> system_server: attachApplication()
```

Two points deserve an explanation. The filter is installed *before* the change of UID, because only a
process with `CAP_SYS_ADMIN` may do it without the flag `no_new_privs`, and this flag would prevent the
change of SELinux domain that comes later. And the domain changes last: until then, the process is
still in the domain `zygote`, which has the right to do all of the above. `selinux_android_setcontext()`
computes the domain from the UID, the signature, the target SDK level and the name of the package
([chapter 49](#sec-selinux-apps)).

### The filter of system calls {#sec-security-seccomp}

Linux has more than 360 system calls on x86-64, and an application may use about 230. The rest is attack
surface: a flaw in a rarely used call is worth as much as one in `read()`. The [seccomp]{.idx
key="seccomp!filter of applications"} filter of Android is a small BPF program generated at the build
from text files of bionic:

    allowed = SYSCALLS.TXT - SECCOMP_BLOCKLIST_*.TXT + SECCOMP_ALLOWLIST_*.TXT

`SYSCALLS.TXT` is the list from which the C library itself is generated. The block list removes calls
that no application should make: `setuid()` and its family, `mount()`, `chroot()`, `reboot()`,
`init_module()`, `swapon()`, the functions that set the clock. The allow list adds what programs need without the
C library. Calls that are in none of the lists, such as `io_uring_setup()` and `keyctl()`, are refused. The script
`bionic/libc/tools/genseccomp.py` sorts the numbers, and builds a binary search tree of comparisons; it
puts `futex()` and `ioctl()` first, because they are the most frequent. There are three filters: for
the applications, for the [app zygotes](#sec-security-isolated) (that may call `setresuid()`, but only
to a UID of their range), and for `system_server`.

The action is `SECCOMP_RET_TRAP`: the kernel sends `SIGSYS`, and `debuggerd` writes a tombstone with the line
"seccomp prevented call to disallowed x86_64 system call" and the number of the call.
A port of a Linux library that dies this way needs another call, not another
filter: the filter is part of the platform, not of the application. Programs started by
`init` have no filter by default; those that read untrusted data install their own with
`minijail` (`media.swcodec` is one of them).

### Capabilities {#sec-security-caps}

Linux cuts the power of root into about forty [capabilities]{.idx key="capabilities"}. In Android no
application has any, and even the *bounding set* is empty: a file with the bit setuid, if there was
one, would give nothing. Three classes of processes have some:

```console
/system/bin/init       CapEff: 000001ffffffffff CapBnd: 000001ffffffffff Seccomp: 0
system_server          CapEff: 0000001a06887c20 CapBnd: 0000000000000000 Seccomp: 2
/system/bin/netd       CapEff: 00000000000074ef CapBnd: 00000000000074ef Seccomp: 0
com.android.launcher3  CapEff: 0000000000000000 CapBnd: 0000000000000000 Seccomp: 2
```

`netd` runs as root with eleven capabilities. `surfaceflinger` runs as `system` with one,
`CAP_SYS_NICE`. For your own daemon, the script of `init` says what it needs, and nothing else:

```
service vendor.opal /vendor/bin/hw/android.hardware.opal-service
    class hal
    user vendor_opal
    group vendor_opal
    capabilities SYS_NICE
```

`init` removes all the others from the bounding set (`SetCapsForExec()`,
`system/core/init/capabilities.cpp`), and puts the requested ones in the *ambient* set, which survives
`execve()` for a user that is not root. Older products stored the capabilities in the extended attributes of the executable, through
`config.fs`; the source now recommends the ambient ones, since the right is then written next to the
service that uses it, and a program started from a shell has none. A service without the line
`capabilities` that runs as root keeps *all* of them: this is the most common mistake in the vendor
scripts of a new product. The policy must also allow each one (`allow opal self:capability sys_nice`).

## Permissions {#sec-security-permissions}

The kernel protects files, devices and processes. It knows nothing about contacts, the location or the
camera: these belong to services, and the services check who calls them. Binder gives the UID of the
caller, that the caller cannot forge ([chapter 24](#ch-binder)). A
[permission]{.idx key="permission"} is a string associated with a UID, such as `android.permission.CAMERA`. The
packages of the device declare 1238 of them, and only a small part is meant for ordinary applications.

| Level | Who receives it | Number |
|:--------------------|:-------------------------------------------------------------|-------:|
| `normal` | every application that asks | 91 |
| `dangerous` | the user decides at run time (219 of them for health data) | 263 |
| `signature` | packages with the certificate of the declaring package | 404 |
| `signature|privileged` | the same, and allowlisted packages of `priv-app` | 315 |
| `internal|role` | the holder of a [role]{.idx} (home, assistant, SMS...) | 113 |
| `signature|knownSigner` | the certificates listed by the declaration | 6 |

: Protection levels, with the number of permissions on the device {#tbl-security-levels}

A level is a base (`normal`, `dangerous`, `signature`, `internal`) and flags that open other doors:
`privileged`, `role`, `installer`, `preinstalled`, `module`, `development` (granted by `adb shell pm grant`),
`appop`. The decision is taken once, when a package is installed or changed, in
`evaluatePermissionState()` of `PermissionPolicy.kt`
(`frameworks/base/services/permission/java/com/android/server/permission/access/permission/`), and the
result is a set of flags, stored in
`/data/misc_de/0/apexdata/com.android.permission/access.abx`. `checkPermission()` then only reads a table.

![How a permission is granted](figures/ch40-permission.pdf){#fig-security-permission width=72%}

### Privileged permissions and their allow list {#sec-security-privapp}

An application preinstalled in `/product/priv-app` can receive permissions of the platform without the
platform key. This was used so freely by manufacturers that a second lock was added: each privileged
permission must be written in a file of *the same partition* [@aosp-privapp]:

```xml
<!-- /product/etc/permissions/privapp-permissions-org.example.opal.panel.xml -->
<permissions>
    <privapp-permissions package="org.example.opal.panel">
        <permission name="android.permission.REBOOT"/>
        <deny-permission name="android.permission.WRITE_SECURE_SETTINGS"/>
    </privapp-permissions>
</permissions>
```

With `ro.control_privapp_permissions=enforce`, a missing line stops the boot of the system: at the end of its start,
`system_server` throws an exception that lists all the missing permissions (`onSystemReady()` in `PermissionPolicy.kt`). This is deliberate. The file is read by a human
at each review of the product, and a new permission in an update of the application cannot enter
unnoticed. An allow list for *signature* permissions was added on the same model: on a build that
is not debuggable, a package signed with the platform key that did not come with the image does not receive them any more.

### Dangerous permissions, app ops and roles {#sec-security-appops}

For the dangerous permissions, the user answers in a dialog of the module `PermissionController`, for a
group (camera, location, microphone). The answer has nuances that a yes or no cannot represent: only
while the application is used, only once, approximate location. They are stored as
[app ops]{.idx key="app op"}, a second table that the services consult with
`AppOpsManager.noteOp()`. An app op can be *ignored*: the call succeeds and the
answer is empty, so that an old application does not crash. It is also the journal: the page "privacy
dashboard" is a view of the operations noted.

```console
$ adb shell appops get com.android.launcher3
Uid mode: COARSE_LOCATION: ignore
READ_CONTACTS: ignore
...
$ adb shell cmd role get-role-holders android.app.role.HOME
com.android.launcher3
```

A product without a screen has nobody to answer. Its applications are preinstalled, and their runtime
permissions are granted at the first boot by the files `etc/default-permissions/*.xml` of its partitions, which
belong to the security review like the previous one.

::: tip
`adb shell dumpsys package PACKAGE` prints the permissions requested, granted, and the flags that
explain why. `adb shell pm list permissions -f -g` prints the declarations.
:::

### Declaring your own permission {#sec-security-own}

A service of the product (`opal`, [chapter 37](#ch-new-service)) must protect itself. Declare a
permission of level `signature`, or `signature|knownSigner` with `android:knownCerts` when the client is signed by a partner
whose key you must not hold. Then check it at the *first line* of each method, before you read any argument:

```java
private void enforceControl() {
    mContext.enforceCallingPermission("org.example.opal.permission.CONTROL", "opal");
}
```

Three mistakes come back in every audit. `checkCallingOrSelfPermission()` succeeds when the
service calls itself, and hides a missing `clearCallingIdentity()`. A check made after
`clearCallingIdentity()` checks the service, not the client. And a permission of level `normal` protects nothing:
it is only a declaration. The annotation `@EnforcePermission` of AIDL ([chapter 25](#ch-aidl))
generates the check, and makes its absence visible to the analysis tools.

## Protections added by the compiler {#sec-security-mitigations}

In 2019, errors of memory in C and C++ caused 76 % of the vulnerabilities of Android. In 2024 they
caused 24 % [@google-memory-safety], and in 2025 less than 20 % [@google-rust-2025]. Two answers explain the fall:
errors that are difficult to use, and new code in which they cannot be written.

| Protection | What it stops | How a product uses it |
|:-----------------------------|:-------------------------------------------|:--------------------------------|
| `_FORTIFY_SOURCE=3`, stack protector, zeroed variables | overflow of known size, uninitialized data | default of Soong |
| ASLR, PIE, RELRO | fixed addresses | mandatory: the linker refuses non-PIE |
| Scudo | heap overflow, use after free, by chance | default allocator, except low memory |
| GWP-ASan | the same, sampled, with a report | on for system processes, manifest attribute |
| [CFI]{.idx key="CFI (control flow integrity)"} | an indirect call to a wrong function | `cfi: true`, `PRODUCT_CFI_INCLUDE_PATHS` |
| `integer_overflow` | wrong size computations | `sanitize: { integer_overflow: true }` |
| PAC and BTI (arm64) | return and jump to a modified address | default, `-mbranch-protection=standard` |
| [MTE]{.idx key="MTE (memory tagging)"} (Armv9) | overflow and use after free, by hardware | `memtag_heap`, `PRODUCT_MEMTAG_HEAP_*` |
| Rust | the whole class of errors | language of new system code |

: Protections in user space (`build/soong/cc/config/global.go`, `cc/sanitize.go`) {#tbl-security-mitigations}

[Scudo]{.idx} (`external/scudo/standalone`) is the allocator of the whole system. Every block has a header with a
checksum, the blocks are given in random order, and the freed ones wait in a quarantine. The
message "corrupted chunk header" of Scudo in the log is therefore an error of the *program*, that
another allocator would have hidden. [GWP-ASan]{.idx} chooses a few allocations at random, puts each on its own page, and
gives an exact report with the stack of the allocation and of the release. It costs almost nothing: leave
it on in production, and read the reports.

[MTE]{.idx} deserves a decision in every new arm64 product. The processor gives a tag of 4 bits to each 16
bytes, and the same tag to the pointer; an access with a different tag traps, immediately (`sync`) or at the
next entry in the kernel (`async`). The first mode gives the precise place of the error and suits
the tests; the second costs little and suits production. It exists in no x86 processor: the
virtual device of this book cannot show it.

The kernel has its own list, that the [GKI](#ch-kernel) imposes to everybody: CFI (`CONFIG_CFI`), address
space randomization, variables and pages initialized to zero, checked copies to user space
(`CONFIG_HARDENED_USERCOPY`), bounds checks that trap (`CONFIG_UBSAN_BOUNDS`), sampling of heap errors (KFENCE), signed modules, no
user mode helper chosen at run time. The configuration of the device confirms each of them.

### Rust {#sec-security-rust}

The second answer is a language in which these errors do not compile. The new code of the
platform is largely written in [Rust]{.idx key="Rust!security"}: keystore2, the reference KeyMint, the virtualization service, the DNS
resolver over HTTP/3, the ultra-wideband stack, and in the kernel the Binder driver of this device
(`binder.impl=rust`, [chapter 24](#ch-binder)). The argument is not only the language: flaws are mostly in *recent* code, and
old code becomes safer with time. Changing the language of the new code only is therefore enough to
make the total go down, without rewriting anything [@google-memory-safety]. For your product, the conclusion is
simple: write the next HAL in Rust ([chapter 25](#ch-aidl) shows how), and do not touch the one that has worked for five years.

## Attack surface and hardening {#sec-security-hardening}

An embedded product is rarely attacked where its designers look. [Figure](#fig-security-surface) lists
the entries by order of distance: from the other side of the world, from the parking lot, or with a
screwdriver.

![The entries of a connected product](figures/ch40-surface.pdf){#fig-security-surface width=62%}

What stops an attack is rarely one barrier. A flaw in a video codec gives a process that can do nothing; it needs a second
flaw to reach a service, a third in the kernel to become root, and a fourth to
survive the reboot, because verified boot refuses the modified partition. The work of the manufacturer is not to break this chain by its own additions:
a HAL that runs as root, a vendor driver with mode 0666, a debug service left on a port.

### `user` and `userdebug` {#sec-security-user}

The variant of the build is the first setting of security ([chapter 10](#ch-build)). A product that
ships as `userdebug` has no security, whatever else was done:

| | `userdebug` | `user` |
|:---------------------------|:--------------------------------|:-------------------------------|
| `ro.debuggable` | 1 | 0 |
| `adb root`, `su` | yes | no: `su` is not in the image |
| `adb` without authorization | depends on `ro.adb.secure` | no |
| SELinux | can be made permissive | `setenforce` is refused, no permissive domain |
| `debuggerd`, profilers | any process | only debuggable or profileable applications |
| verity | `adb disable-verity` if unlocked | no |
| Signature permissions | granted without allow list | allow list enforced |

: The two variants, seen by an attacker {#tbl-security-variants}

`build/soong/scripts/gen_build_prop.py` writes these properties. Test the `user` build from the first
month of the project, and not in the last week: the refusals of SELinux and the missing allow lists only
appear there.

### Advanced Protection {#sec-security-aapm}

Android has a switch for people who are targets: the [Advanced Protection mode]{.idx}. One setting forbids 2G,
unknown sources, WEP networks and automatic connection to open networks, restricts USB data when the screen is locked and the accessibility services
that are not real accessibility tools, turns MTE on when the processor has it, and blocks the debugging features. Each restriction is a
class in `frameworks/base/services/core/java/com/android/server/security/advancedprotection/features/`, and
an application can ask the state with `AdvancedProtectionManager`. For a manufacturer the list is interesting in itself: it is
what the authors of the platform turn off when compatibility no longer matters. A closed product can turn most of it off for everybody.

### Check list for a product {#sec-security-checklist}

1. Ship a `user` build, signed with [your own keys](#sec-keys-release), locked bootloader, `ro.adb.secure=1`, and no `adb` over the network.
2. No permissive domain, no `neverallow` disabled: `who.sh stats` says it ([chapter 49](#sec-selinux-tests)).
3. One UID and one domain per service. No service as root without a `capabilities` line.
   Look at your scripts with `grep -L capabilities $(grep -l 'user root' ...)`.
4. No device node in mode 0666. Read `/vendor/etc/ueventd.rc` line by line.
5. Review `privapp-permissions*.xml`, `default-permissions/*.xml` and `sysconfig/*.xml` at each version.
6. List the open ports (`ss -ltnup`), and the exported components of each preinstalled package.
7. Remove what the product does not use: applications, HALs, drivers, codecs. Code that is not there has no flaw.
8. Enable CFI and integer checks on your native code that parses data; MTE if the processor allows it.
9. Follow the [security bulletin]{.idx} each month, for the platform *and* for the components of the chip, and be able to
   [update the devices](#ch-updates). A product that cannot be updated is not secure for long.
10. Disable the serial console and the debug port of the processor in production, and decide what a returned device reveals.

::: {.history title="From the 2014 course"}
The slides 64 and 65 presented the sandbox as "one Linux user per application" and a permission list accepted
at the installation, all or nothing. The first half is still true. But in 2014 SELinux had just become enforcing for a few
domains, there was no seccomp filter, no runtime permission, no isolation of the mount points, and `/data/data` was visible to
everybody. The table of identifiers has moved too, from `system/core/include/private/` to `system/core/libcutils/include/private/`.
:::

::: {.history title="From the 2014 course"}
The slides 34 to 37 spoke of the legal environment. The dispute between Oracle and Google about the programming interfaces of Java
ended in April 2021, when the Supreme Court of the United States ruled that Google's use was fair [@eco-scotus-oracle]. The
Compatibility Definition Document and the tests of the CTS are still the condition to
use the name and the applications of Google: [chapter 3](#ch-ecosystem) and [chapter 64](#ch-testing). Section 9 of this document is a good specification of
security, even for a product that will never be certified.
:::

::: exercises
1. Run `./test.sh --table` of `40-sandbox`. For each refusal of the column `app`, name the layer that
   answered. Add an attempt of your choice to `probe.cpp`, for example `socket(AF_VSOCK)`.
2. Which processes of the device run as root with a full `CapEff`? Write the command with `/proc/*/status`. Which one would you
   reduce first?
3. Take the UID of an application, create a second user (`pm create-user test`, on the second device), start it, and
   show the two UIDs with `ps`. Remove the user.
4. Find a permission of level `signature|role` and the role that receives it. Which file defines the role?
5. Why does `SpecializeCommon()` install the seccomp filter before `setresuid()`, and why does it not use `no_new_privs`?
6. An application asks for a camera image and receives a black one, without an exception. Which mechanism answered? Show its
   state with a command.
7. A partner must control your service from an application that they sign themselves. Compare three solutions: platform signature,
   `sharedUserId`, `knownSigner`.
8. `media.swcodec` has no right to open files. How does it receive the data that it decodes?
:::
