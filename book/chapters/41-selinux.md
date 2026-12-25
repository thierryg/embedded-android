# SELinux in Practice {#ch-selinux}

[SELinux]{.idx key="SELinux"} is the second lock on every door of Android: after the UIDs, permissions, and capabilities of [chapter 48](#ch-security) have said yes, it
may still say no. The [next chapter](#ch-kernel-security) shows what happens in the kernel, and compares SELinux with its competitors. This one is about the
*policy*: how it is written, compiled, tested, and repaired. It answers the question that every
integrator meets in the first week: "my daemon works on my desk with `setenforce 0`; what do I do now?"

::: {.history title="From the 2014 course"}
The slides on security had a few lines on SELinux: Android 4.4 enforced it for four daemons, and a manufacturer could
leave the rest permissive. The policy was one file, `/sepolicy`, in the ramdisk. The policy of our device has 376
domains, all enforced except one, in seven files on four partitions, that are updated separately.
:::

## The model, on a real device {#sec-selinux-model}

Every process and every object has a [security context]{.idx key="SELinux!context"}, or *label*:

```console
$ ps -AZ | grep -E 'vold$|systemui$|launcher3|settings'
u:r:vold:s0                       vold
u:r:platform_app:s0:c512,c768     com.android.systemui
u:r:priv_app:s0:c512,c768         com.android.launcher3
u:r:system_app:s0                 com.android.settings
$ ls -Zd /system/bin/vold /data/system /sys/power/wake_lock
u:object_r:vold_exec:s0  /system/bin/vold
u:object_r:system_data_file:s0  /data/system
u:object_r:sysfs_wake_lock:s0  /sys/power/wake_lock
```

A context has four fields: user, role, type, and level. In Android the first two never change (`u`, then `r` for a process, `object_r` for
the rest). The third is what matters: the [type]{.idx key="SELinux!type"}, called [domain]{.idx key="SELinux!domain"} for a process. The fourth, with its *categories* such as
`c512,c768`, separates applications and users ([below](#sec-selinux-apps)).

A decision takes three names and gives a set of permissions:

    allow vold vold_data_file:dir { add_name remove_name write ... };
          who  on what        class permissions

The [class]{.idx key="SELinux!class"} is the kind of object: `file`, `dir`, `tcp_socket`, `capability`, `binder`, `property_service`... Each has its own
permissions. What no rule allows is refused, for root as well. There is no order, and no rule can
take back what another gives: the policy is a sum.

The kernel is not the only one to ask. Several daemons own objects that the kernel does not know, and ask the same policy about them:

![Who asks, and what answers](figures/ch41-askers.pdf){#fig-selinux-askers width=100%}

The [contexts files]{.idx key="SELinux!contexts files"} give a type to a name: a service, a property, a package. When a daemon receives a
request about a name, it looks up its type, then asks the kernel through `/sys/fs/selinux/access`.

## Asking questions to a policy {#sec-selinux-query}

Before writing a rule, learn to read the 15,995 that exist. Everything is on the device, in text: the files `*.cil` in `/system/etc/selinux`,
`/vendor/etc/selinux`, and so on. [CIL]{.idx key="SELinux!CIL"} (Common Intermediate Language) is made of nested lists,
easy to parse, and the statements keep the file and line of their source in comments:

```text
;;* lmx 347 system/sepolicy/private/vold.te
(allow vold vold_data_file (dir (add_name remove_name write ...)))
```

The example `41-sepolicy` copies these files (`fetch.sh`) and answers the useful questions. The parser of the Python version is short:

```{.python include="41-sepolicy/who.py" snippet="parse"}
```

"Who may write in `/data/misc/vold`, where the keys of the storage are?" Two domains, and the source line that says it:

```console
$ ./who.sh who vold_data_file dir write
vold                  vold vold_data_file                  .../private/vold.te:347
vold_prepare_subdirs  vold_prepare_subdirs vold_data_file  .../vold_prepare_subdirs.te:44
2 lines
```

"Which applications may *execute a program* that they wrote themselves?" The answer tells a part of the history of Android:

```console
$ ./who.sh who app_data_file file execute_no_trans
runas_app         runas_app app_data_file         system/sepolicy/private/runas_app.te:11
untrusted_app_25  untrusted_app_25 app_data_file  system/sepolicy/private/untrusted_app_25.te:36
untrusted_app_27  untrusted_app_27 app_data_file  system/sepolicy/private/untrusted_app_27.te:24
3 lines
$ ./who.sh never untrusted_app app_data_file file execute_no_trans
system/sepolicy/private/app_neverallows.te:72  neverallow base_typeattr_309 app_data_file:file
```

Only applications with an old `targetSdkVersion` may; for the recent ones, a rule forbids it forever. (`base_typeattr_309` is a name that the compiler
gives to a set such as `{ all_untrusted_apps -untrusted_app_25 -untrusted_app_27 ... }`.)

The attributes make this program more than a `grep`: the rule that gives a right often names neither the domain nor the
type that you look for. An [attribute]{.idx key="SELinux!attribute"} is a set of types; `untrusted_app` belongs to `appdomain`, `netdomain`,
`untrusted_app_all`, and thirteen others, and has the rights of all of them. To expand them is the main work of `who.py`:

```{.python include="41-sepolicy/who.py" snippet="who"}
```

Its answer comes from the files. The kernel can be asked directly, and it also knows what was *loaded*:

```{.bash include="41-sepolicy/ask-kernel.sh" snippet="access"}
```

For the pairs that we tried, the two methods name the same domains. They may differ in one case: the
[constraints]{.idx key="SELinux!constraint"}, conditions on the levels that only the kernel evaluates here.

```console
$ ./who.sh stats
   2475 types
    361 named attributes
    376 domains
     41 domains of applications
  15995 allow statements
   5877 neverallow statements
    940 dontaudit statements
    582 typetransition statements
    424 genfscon statements
      1 permissive domains: su
```

## From the sources to the kernel {#sec-selinux-sources}

The sources are in the directory `system/sepolicy`, written in the language [TE]{.idx key="SELinux!TE language"} (type enforcement) with macros of `m4`:

| Directory of `system/sepolicy` | Contents |
|:-----------------|:-------------------------------------------------------------------------------|
| `private/` | the policy of the platform: 388 files. All the `allow` and `neverallow` rules, and the types that nobody else needs |
| `public/` | the types, attributes, and macros that a vendor may use: 155 files. No rule any more: rules here became a part of the vendor image, and could not be changed |
| `vendor/` | domains of the HAL implementations that are in AOSP: 94 files |
| `private/compat/`, `compat/` | how to translate the names of older versions |
| `prebuilts/api/202504/`, ... | the frozen public policy of each version, to test compatibility |
| `flagging/`, `reqd_mask/`, `microdroid/` | release flags; the minimum for `checkpolicy`; the policy of Microdroid ([chapter 52](#ch-avf)) |
| `tests/`, `tools/`, `docs/` | tests of the build, helpers, and short documents, worth an hour |

: The source of the policy {#tbl-selinux-tree}

A product adds directories, never edits these. The choice of the variable decides the partition:

| Variable | Goes to | For |
|:-----------------------------------------|:-------------|:---------------------------------------|
| `BOARD_VENDOR_SEPOLICY_DIRS` | `/vendor` | HALs, daemons of the board, labels of `/sys` and `/dev` |
| `BOARD_ODM_SEPOLICY_DIRS` | `/odm` | the same, for one variant of the board |
| `SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS` | `/system_ext` | daemons and services added to the platform |
| `SYSTEM_EXT_PUBLIC_SEPOLICY_DIRS` | `/system_ext` | the same, types that the vendor must see |
| `PRODUCT_PRIVATE_SEPOLICY_DIRS`, `PRODUCT_PUBLIC_...` | `/product` | the same, for `/product` |

: Where a product puts its policy {#tbl-selinux-dirs}

![The two halves of the policy are compiled separately, and joined at the build or by init](figures/ch41-build.pdf){#fig-selinux-build width=100%}

### Two halves, several years apart {#sec-selinux-treble}

With [Treble](#sec-hal-history), a vendor image of 2026 must work with a system image of 2029. If the platform splits the type `sysfs` in ten, or removes a
domain, the rules of the old vendor image must keep their sense. Three files do this:

- `/vendor/etc/selinux/plat_pub_versioned.cil` is a copy of the public types as they were when the vendor was built, with
  their version in the name: `init_202604`, not `init`.
- `/vendor/etc/selinux/vendor_sepolicy.cil` contains the rules of the vendor, which use these names.
- `/system/etc/selinux/mapping/202604.cil` belongs to the *platform*, and says what each old name designates today:

```text
(typeattributeset init_202604 (init))
```

When a type is split, the mapping of the older versions receives the list of the new types. A system image carries the mapping of each version that it still
supports: 31.0 to 202504 on ours, in addition to the current one. Someone at Google must complete these files for each new public type, or say in `202504.ignore.cil` that no older vendor can need
it; a test of the build verifies it. A manufacturer who exports types from `system_ext` has the same duty.

The attribute [`coredomain`]{.idx key="SELinux!coredomain"} marks the processes of the platform. A long list of `neverallow` rules keeps the halves apart: a `coredomain` may not open the devices of
the vendor or its data files, and a domain of `/vendor` may not use services or files of the platform that are not in its interface.

### Macros {#sec-selinux-macros}

Nobody writes the low-level permissions. The macros of `public/global_macros` name the usual sets (`r_file_perms`, `rw_dir_perms`,
`create_file_perms`), and those of `public/te_macros` name complete situations:

| Macro | What it allows |
|:-----------------------------------|:-------------------------------------------------------------------|
| `init_daemon_domain(opald)` | `init` executes `opald_exec`, and the process enters the domain `opald` |
| `domain_auto_trans(a, x_exec, b)` | the same between two other domains |
| `file_type_auto_trans(d, dir, new)` | the files that `d` creates in `dir` get the type `new` |
| `binder_use(opald)` | talk to `servicemanager` |
| `binder_call(a, b)` | `a` calls `b`, and passes file descriptors; replies are included |
| `add_service(d, s)` | register `s`, and nobody else may (`neverallow`) |
| `hal_server_domain(d, hal_x)`, `hal_client_domain(...)` | everything between a HAL and its clients |
| `set_prop(d, p)`, `get_prop(d, p)` | write, read the properties of type `p` |
| `userdebug_or_eng(...)` | the rules inside disappear from the `user` build |

: The macros that a product uses every day {#tbl-selinux-macros}

Read `public/te_macros` once: 1,200 lines, a third of them comments, that explain when to use what.

## Labels: the files that name things {#sec-selinux-labels}

Half of the problems are not a missing rule, but a missing or wrong label. Each kind of object gets its label from another
file, at another moment:

| File `*_contexts` | Names | Applied |
|:--------------------|:----------------------------|:-------------------------------------------------|
| `file_contexts` | paths, regular expressions | at the build in the images; by `init` (`restorecon`, `/dev`), `installd`, `vold` |
| `genfs_contexts` | `/proc`, `/sys`, `debugfs`: prefixes | by the kernel when the file is used; compiled into the policy |
| `property_contexts` | properties | by `init`, one memory area per type ([chapter 18](#sec-init-properties)) |
| `service_contexts` | names of Binder services | by `servicemanager`, at each request |
| `hwservice_...`, `vndservice_contexts` | HIDL; Binder of the vendor | by the two other managers |
| `keystore2_key_contexts` | namespaces of keys | by `keystore2` |
| `tee_service_contexts` | services of the secure world | by `virtualizationservice`, for the machines of [chapter 52](#ch-avf) |
| `seapp_contexts`, `mac_permissions.xml` | applications | by `zygote` and `installd`: [next section](#sec-selinux-apps) |

: The contexts files {#tbl-selinux-contexts}

In `file_contexts`, the expression is anchored at both ends, and the most specific entry wins. A few properties cause most of the errors:

- **A new file takes the type of its directory**, unless the policy has a `type_transition`. The contexts file is not
  consulted when a file is created. A daemon that creates `/data/misc/opal/state` gets the right type only if the directory
  already has it: declare the directory in the `.rc` file, `mkdir /data/misc/opal 0750 system system`, since `init` labels what it creates.
- **`/data` is relabeled when the rules change.** At each start, `init` executes `restorecon --recursive --skip-ce /data`. Each
  directory keeps, in the attribute `security.sehash`, a hash of the entries that concern it: what did not change is skipped. The data of the applications are
  the task of `installd`. A new type for an existing directory needs nothing else than the new `file_contexts`.
- **`sysfs` has no expressions.** `genfscon sysfs /devices/platform/opal u:object_r:sysfs_opal:s0` designates everything below
  the prefix, and the *real* path, not the link in `/sys/class`. A device whose path changes
  from one boot to the next needs a label by `ueventd` and `file_contexts`.
- **The partitions read-only at run time have their labels in the image.** For `/vendor/bin/opal`, a missing line is visible at once: the program has the type
  `vendor_file`, and `init` says "File /vendor/bin/opal has incorrect label or no domain transition".

`ls -Z`, `ps -Z`, `getprop -Z`, and `id -Z` show the labels; [`chcon`]{.idx} changes one to test an idea, and
`restorecon -v` comes back to the official one.

## Applications {#sec-selinux-apps}

An application is not declared in the policy: the 153 packages of our device enter one of 41 domains. The file [`seapp_contexts`]{.idx} chooses, with an extract
here in the order of our device:

```text
user=system seinfo=platform domain=system_app type=system_app_data_file
user=_isolated domain=isolated_app levelFrom=user
user=_app minTargetSdkVersion=37 seinfo=platform domain=platform_app levelFrom=user ...
user=_app seinfo=platform domain=platform_app_36 levelFrom=user ...
user=_app minTargetSdkVersion=37 isPrivApp=true domain=priv_app levelFrom=user ...
user=_app minTargetSdkVersion=37 domain=untrusted_app type=app_data_file levelFrom=all
user=_app minTargetSdkVersion=34 domain=untrusted_app_34 type=app_data_file levelFrom=all
...
user=_app domain=untrusted_app_25 type=app_data_file levelFrom=user
```

On the left, what is tested: the kind of UID, the signature (`seinfo`, which [`mac_permissions.xml`]{.idx} deduces from the
certificate), a preinstalled privileged application or not, and `targetSdkVersion`. On the right, the result: the domain of the process, the type of its data. The file is not read from top to bottom:
the most specific entry wins, in an order of precedence described in the comments of `private/seapp_contexts`.

[`targetSdkVersion`]{.idx key="targetSdkVersion!SELinux domain"} thus selects a domain. When a version removes a right, only the
domain of the new target loses it. In Android 17, `platform_app` and `priv_app` follow the same model, with `platform_app_36` and `priv_app_36`
for the applications that are not yet ready: a privileged application of a product may lose rights the day its target
becomes 37.

Two applications in the same domain `untrusted_app` are separated by [categories]{.idx key="SELinux!categories"}. With `levelFrom=all`,
the UID and the user give four categories, and a constraint requires that those of the process and of the file agree:

```console
$ ps -A -o LABEL,USER,NAME | grep untrusted_app
u:r:untrusted_app_34:s0:c69,c256,c512,c768   u0_a69   com.android.calendar
u:r:untrusted_app:s0:c57,c256,c512,c768      u0_a57   com.android.printspooler
u:r:untrusted_app:s0:c70,c256,c512,c768      u0_a70   com.android.camera2
```

The UIDs already separate them; the categories remain when an application makes its directory readable by all (`chmod 777`).

For a product, the usual need is a domain for *one* application, with a right that no other application has. The rule of the platform is strict: `neverallow` rules forbid
direct access to devices and to most HALs for all the untrusted domains. So create a domain for your privileged or platform-signed
application, or better, keep the application ordinary, and give the right to a service that checks a
permission ([chapter 37](#ch-new-service)):

```text
# seapp_contexts of system_ext, one line:
user=_app seinfo=platform isPrivApp=true name=org.example.opal
          domain=opal_app type=app_data_file levelFrom=all
```

## A policy for `opal` {#sec-selinux-opal}

`opald` is a native daemon of `/system_ext`. It has a directory in `/data`, a Binder service, and one
property. [Chapter 26](#sec-hal-sepolicy) did the same for a HAL. The complete policy of the daemon:

```{.sh include="41-sepolicy/aosp/device/example/opal/sepolicy/private/opald.te" snippet="domain"}
```

Three lines in the contexts files give the names:

```text
/(system_ext|system/system_ext)/bin/opald   u:object_r:opald_exec:s0      # file_contexts
/data/misc/opal(/.*)?                       u:object_r:opal_data_file:s0
opald                                       u:object_r:opald_service:s0   # service_contexts
persist.opal.                               u:object_r:opal_prop:s0       # property_contexts
```

### Rules that nobody may write {#sec-selinux-neverallow}

A [`neverallow`]{.idx key="SELinux!neverallow"} is not stored in the kernel and refuses nothing at run time. It is an assertion about all the other
rules, checked by the compiler. Protect your own objects with one: the day a colleague adds a broad rule for `domain`, the build stops.

```{.sh include="41-sepolicy/aosp/device/example/opal/sepolicy/private/opald.te" snippet="guard"}
```

The 5,877 `neverallow` statements of the platform describe the security model better than any document. They are also a contract: the CTS extracts those of the reference
version, and verifies them against the policy of *your* device (`SELinuxNeverallowRulesTest`). `SELINUX_IGNORE_NEVERALLOWS := true` in `BoardConfig.mk` only
hides the problem until then.

### Compiling without the source tree {#sec-selinux-compile}

In a tree, `m selinux_policy` compiles and tests everything in a few minutes. `compile.sh` does the same on a laptop, for a file of
rules, with `m4`, `checkpolicy`, and `secilc`. The steps are those of Soong:

```{.bash include="41-sepolicy/compile.sh" snippet="steps"}
```

```console
$ ./compile.sh aosp/device/example/opal/sepolicy/private/opald.te
extra.cil: 22 allow rules, 5 types
policy: 909985 bytes, no neverallow violated
```

How do we know that this is the real thing? Without any new file, the result is identical, byte for byte, to
`precompiled_sepolicy` of the device. The compilation takes 2 seconds, and the verification of the `neverallow` rules 25 more.

Now the three "solutions" that one finds in forums, in `bad.te`:

```console
$ ./compile.sh aosp/device/example/opal/sepolicy/private/opald.te bad.te
(allow untrusted_app opal_data_file (file (read open)))
    .../sepolicy/private/opald.te:28: (neverallow base_typeattr_1221 opal_data_file ...
(allow opald self (capability (sys_ptrace)))
    system/sepolicy/private/domain.te:1750: (neverallow base_typeattr_514 self (capability ...
(allow opald system_data_file (file (read write open)))
    system/sepolicy/private/domain.te:1455: (neverallow base_typeattr_493 system_data_file ...
policy REFUSED
```

The first is stopped by our own guard, the others by the platform. Open the file at that line: the comment above the rule usually gives the reason, and often the correct way.

## Denials {#sec-selinux-denials}

A refusal leaves a line in the log, from the kernel (`auditd`) or from a daemon (`SELinux`):

```console
$ adb logcat -b all -d | grep 'avc:'
I auditd  : type=1400 audit(0.0:1860): avc:  denied  { read } for  comm="g.example.cross"
  name="max_map_count" dev="proc" ino=3151743 scontext=u:r:untrusted_app:s0:c48,c257,c512,c768
  tcontext=u:object_r:proc_max_map_count:s0 tclass=file permissive=0
```

Read it from the end: this was enforced (`permissive=0`); the object is a `file` of type `proc_max_map_count`; the subject, an application; the permission, `read`; the program and the name help to
recognize the case. Here nothing is to repair: a library tries, fails, and continues.

`logd` limits the kernel to five *records* per second (`persist.logd.audit.rate`), and one refusal makes up to four of them: the message above, the
system call, the command line, and an end. In practice you see one or two refusals per second, and `dmesg` says *rate limit exceeded*. For a
test, `setprop persist.logd.audit.rate 0` removes the limit. And a rule [`dontaudit`]{.idx key="SELinux!dontaudit"} hides refusals that are expected: 940 on our device. If something fails without any trace, `who.sh` finds in
the CIL what a `dontaudit` hides.

### From the log to a decision {#sec-selinux-audit2allow}

[`audit2allow`]{.idx} turns each line of log into a rule. The documentation of the policy warns: "Never blindly copy `audit2allow` output into policy." The
tool answers "which rule would hide this message?", not "what is wrong?". Our `denials.sh` groups the messages, proposes the same rule, and adds what
is missing: is it even possible?

```console
$ ./denials.sh
  10 enforced  g.example.cross: max_map_count
     allow untrusted_app proc_max_map_count:file read;
   6 enforced  android.hardware.security.keymint.IKeyMintDevice/default
     allow shell hal_keymint_service:service_manager find;
     FORBIDDEN by system/sepolicy/private/shell.te:564: neverallow shell ...
...
```

Ask these questions, in this order, before accepting a proposal:

1. *Is the access necessary?* If the program works without it, use `dontaudit`, or nothing.
2. *Is the label of the object right?* A generic type in `tcontext` (`device`, `sysfs`, `proc`, `vendor_file`, `system_data_file`, `unlabeled`, `default_prop`, `default_android_service`)
   means "nobody named this object". Write the line in the contexts file; do not open the generic type.
3. *Is the domain right?* `init`, `shell`, or `su` in `scontext` for a daemon means that the transition did not happen.
4. *Is it the right process?* Perhaps the framework, or a HAL, should do this work.
5. *Is it a UNIX problem?* `capability { dac_override }` means that root, without the capability, fails on the ordinary permissions. Correct the owner or the mode.
6. Then only, write the rule: the smallest set, with a macro, and with a comment.

### The experiment {#sec-selinux-live}

`live.sh` plays the complete loop on the second virtual device. The daemon is a shell started with
`runcon` in the domain `opald`, and it does what a real one would:

```{.bash include="41-sepolicy/live.sh" snippet="daemon"}
```

First, a policy in which we forgot the rules for `/data/misc/opal`. Then the same, with one more line, `permissive opald;`: a [permissive domain]{.idx key="SELinux!permissive domain"} is refused nothing, and every
access that would be refused is logged. Then the real one. `load_policy` replaces the policy of the kernel in a userdebug build; a
restart brings back the official one.

```console
== enforced
u:r:opald:s0
sh: can't create /data/misc/opal/state: Permission denied
   2 enforced  cat: opal
     allow opald opal_data_file:dir search;
== permissive domain
started
   3 permissive sh: state
     allow opald opal_data_file:dir { search write add_name };
   3 permissive cat: state
     allow opald opal_data_file:file { create write open read };
   2 permissive cat: /data/system/packages.list
     allow opald packages_list_file:file { read open };
   1 permissive cat
     allow opald self:capability dac_read_search;
     FORBIDDEN by system/sepolicy/private/domain.te:2110: neverallow base_typeattr_535 ...
== the rules of opald.te
started
cat: /data/system/packages.list: Permission denied
```

In enforcing mode, you find one error per attempt: `search` on the directory was refused, so nobody knows yet that the daemon will also need
`create`. In a permissive domain, all of them come at once, and the two first proposals are exactly the rules that we forgot. The others
are a trap. The program continued, and read a file that is not its own. Nothing forbids the third rule: only a review can stop it. The
fourth is the fifth question of the list: `packages.list` belongs to `system:package_info`, mode 640, and root without its capabilities is not in this
group. The comment in `domain.te` says the same: "it is usually better to add the domain to a Unix group or change the permissions of a file".

Never use `setenforce 0`: it makes *every* domain permissive, and the code of others then takes paths that it will not take in the product.

| Symptom | Cause |
|:-----------------------------------------------|:------------------------------------------------------|
| `init`: "has incorrect label or no domain transition" | the program is not in `file_contexts`, or `init_daemon_domain()` is missing |
| the service runs, in the domain `init` or `shell` | started by hand or by another program; no transition for this pair |
| `tcontext=...:unlabeled` | the type was removed or renamed; the file on `/data` still has it |
| works with `adb root`, not at boot | `su` is permissive in userdebug: the shell of root proves nothing |
| works in userdebug, not in user | a rule in `userdebug_or_eng()`, or a permissive domain |
| `avc: denied { find }`, then a null service | no rule for the client, or the name is absent from `service_contexts` |
| a property cannot be set | the type is `default_prop`: no entry in `property_contexts`; or a vendor name without the prefix `vendor.` |
| `ioctl` refused although `ioctl` is allowed | an `allowxperm` rule exists for this type: list the command too |
| works alone, not with the GSI | the vendor uses a type that is not public |
| the build fails on `coredomain` | a platform domain touches an object of the vendor: use a HAL |

: The usual errors {#tbl-selinux-errors}

## Tests, from the desk to the CTS {#sec-selinux-tests}

The policy is one of the best tested parts of Android, because it is data. Use the same levels for yours:

| When | Test | Finds |
|:--------------|:---------------------------------------------|:------------------------------------------|
| on the desk | `compile.sh`, or `m selinux_policy` | syntax, `neverallow` |
| build | `sepolicy_tests` | a type of `/data` without its attribute, a file of `/vendor` labeled as platform |
| build | `treble_sepolicy_tests` | a public type without a mapping for the older vendors |
| build | `checkfc`, `fc_sort` | contexts files: unknown types, bad order |
| build (`user`) | the list of permissive domains | anything but `su`: the build stops |
| device | `CtsSecurityHostTestCases` | the `neverallow` rules of the reference, enforcing mode, permissive domains |
| device | boot, use the product, `denials.sh` | what is missing |
| each release | `who.sh` on the sensitive types | rights that appeared without a review |

: The tests of a policy {#tbl-selinux-tests}

The last line costs nothing in a continuous integration, and pays quickly. Keep the answers to ten questions in the repository of the
product ("who may read `opal_data_file`?", "who may set `opal_prop`?", "which domains may load a module?"), and compare them at each build: a change of the policy becomes visible in a review, with the name of
the file that made it.

For the denials, start each test campaign with an empty log, and make the test fail if a new pair (domain, type) appears. AOSP follows the known ones in `bug_map`, whose references are added to the message (`bug=b/...`): a good habit
to copy, with your own tracker.

::: exercises
1. Which domains may load a kernel module on your device? Ask `who.sh` about the class `system`, permission `module_load`. Where do the files that they may load come from?
2. `opald` must read the clock of the hardware in `/sys/class/rtc/rtc0/time`. Write the rule, starting from `ls -lZ` on the real path. Is a new type necessary?
3. An engineer adds `allow untrusted_app opal_data_file:file read;` with the comment "for the demonstration". Name two different places where it is stopped.
4. Why must a vendor rule use `init_202604`, and where is this name written in its source file?
5. A daemon creates `/data/misc/opal/log/today`. The directory `log` was created by hand with `adb shell`, as root. Which type does the file get? Correct the product.
6. Take the ten first proposals of `denials.sh` on your device. For each, answer the first question that is not satisfied.
7. Change `targetSdkVersion` of a test application from 28 to 37, and try to execute a file that it wrote in its own directory. Predict the two messages with `who.sh`, then verify.
8. Write a `neverallow` that ensures that only `opald` and `init` can ever set the properties `persist.opal.*`. Break it on purpose.
:::
