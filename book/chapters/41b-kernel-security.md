# Securing the Kernel: LSMs, Hardening, Namespaces, and Cgroups {#ch-kernel-security}

Linux offers a dozen security modules, about a hundred hardening options, eight kinds of namespaces and
two versions of cgroups. Which ones does Android use, which ones does it leave out, and what may
a product change? This chapter describes each mechanism, measures its state on the running device,
and shows the same daemon confined in six ways. The model as a whole is the subject of
[chapter 48](#ch-security); writing SELinux rules for Android, of [chapter 49](#ch-selinux).

## The Linux Security Modules framework {#sec-ksec-lsm}

### Four kinds of control

A kernel may decide who does what in four ways, and Android uses all of them:

- *Discretionary*: the owner of an object chooses who may use it. These are the mode bits and the
  access control lists of files. A process that is compromised may give away all that it owns.
- *By capability*: the power of root is cut into 41 rights, such as `CAP_NET_ADMIN`. The object
  does not count, only the operation.
- *Mandatory* ([MAC]{.idx key="mandatory access control"}): a policy, loaded by the administrator, applies to
  everyone, root included. Neither the owner nor the process can change it.
- *Voluntary*: a process gives up rights for itself and its children, and never gets them back.
  Seccomp and Landlock belong here.

A mandatory policy must name the objects. A *label-based* module writes a label on each object and
gives rules between labels: a file keeps its label when it is renamed. A *path-based* module gives
rules on names: the policy is easier to read, but the same file may have several names, through a
hard link or a mount.

### Hooks, blobs, and static calls

[LSM]{.idx key="LSM (Linux Security Modules)"} is the framework that lets such modules live in the kernel without a patch in each
subsystem [@ksec-lsm]. It dates from 2002, when several projects, SELinux among them, asked to be merged.
It has three parts:

- *Hooks*: functions named `security_*()`, called at the places where the kernel is about to act on an
  object. Linux 6.18 has 273, listed in `include/linux/lsm_hook_defs.h`. They come *after* the
  classic permissions: a module can refuse what the mode bits accept, never the contrary.
- *[Security blobs]{.idx key="LSM (Linux Security Modules)!blob"}*: each credential, inode, open file, socket or IPC
  object has a pointer to one block of memory. At boot each module says how many bytes it needs; the
  framework gives it an offset (`struct lsm_blob_sizes`).
- *[Static calls]{.idx key="static calls"}*: since Linux 6.12, each hook has one slot per compiled module, and
  the address of the function is written directly into the code at boot. Before, the kernel walked a list of
  pointers, and each indirect call paid for the protection against Spectre.

![From openat() to the modules](figures/ch41b-lsm.pdf){#fig-ksec-lsm width=92%}

The first module that answers something else than 0 stops the walk, and its value is the result of the
system call (`call_int_hook()` in `security/security.c`).

### Which modules, in which order

Two lists decide what runs. The configuration says what is compiled; the option `CONFIG_LSM`, or
`lsm=` on the kernel command line, gives the order and leaves out what it does not
name. The file `/sys/kernel/security/lsm` gives the result:

```console
# zcat /proc/config.gz | grep CONFIG_LSM=
CONFIG_LSM="landlock,lockdown,yama,loadpin,safesetid,selinux,smack,tomoyo,apparmor,ipe,bpf"
# cat /sys/kernel/security/lsm
capability,landlock,safesetid,selinux,bpf
```

`CONFIG_LSM` is the default text of Linux. The names that are not compiled are ignored without
a message: *only the second file says the truth*. The module `capability` is always active, and
`ima` and `evm`, when present, are always last. Since Linux 6.8 a program may ask the same question with
`lsm_list_modules()`, and read the context of a process under several modules with
`lsm_get_self_attr()` [@ksec-lsm-api]; the older `/proc/self/attr/current` can only show one.

*[Stacking]{.idx key="LSM (Linux Security Modules)!stacking"}* means that several modules are active together. It is normal for the small
ones. SELinux, AppArmor, and Smack, however, have the flag `LSM_FLAG_EXCLUSIVE`: the first in the order wins, and
the others stay off. Parts of the kernel still expect one owner for the numbers that they carry on behalf
of a module, for example the label of a network packet. A series named "No exclusive LSMs" was proposed in June 2025
[@ksec-lsm-exclusive]; Linux 7.4, released on December 20, 2026, still has the flag in the three modules.
Ubuntu has a patch: with its kernel, `lsm=selinux,apparmor` starts both, as our laboratory shows.

### The path of an open()

An `open()` meets the hooks several times, once for each
directory of the path:

```{.seq caption="The checks of openat(\"/data/misc/opal/conf\", O_RDONLY) on the running device" #fig-ksec-open}
participants: Process, VFS, LSM, Landlock, SELinux
Process -> VFS: openat()
== for each directory of the path ==
VFS: mode bits, ACL, else CAP_DAC_OVERRIDE
VFS -> LSM: security_inode_permission(dir, MAY_EXEC)
LSM -> SELinux: selinux_inode_permission()
SELinux: AVC: domain, type of dir, dir:search
== then for the file ==
VFS -> LSM: security_inode_permission(file, MAY_READ)
LSM -> SELinux: file:read
VFS -> LSM: security_file_open(file)
LSM -> Landlock: hook_file_open(): rules from the file up to the root
LSM -> SELinux: selinux_file_open(): file:open
LSM --> VFS: 0
VFS --> Process: descriptor
```

SELinux checks again at `read()` and `write()`, but only if the label of the process, that of the file or the
policy has changed since `open()`. A descriptor received through Binder or a UNIX socket passes
another hook, `security_file_receive()`: this is why giving a descriptor is not a way
around the policy.

## The modules, one by one {#sec-ksec-modules}

### One daemon, six policies {#sec-ksec-lab}

The best way to compare modules is to make them say the same thing. The daemon `opald` runs as root, with all
its capabilities. Its policy: read `/etc/opal.conf`, write `/var/opal/state`, nothing else. The kernel of Android does
not contain all the modules, so the script `lsmlab/lab.sh` of `examples/41b-confine` boots the kernel of a
distribution in QEMU, once per module, and asks `opald` to try seven operations:

```console
$ lsmlab/lab.sh
operation               none      selinux   apparmor  smack     tomoyo    landlock
read the configuration  yes       yes       yes       yes       yes       yes
write the state         yes       yes       yes       yes       yes       yes
read another secret     yes       EACCES    EACCES    EACCES    EPERM     EACCES
write the configuration yes       EACCES    EACCES    EACCES    EPERM     EACCES
execute a shell         yes       EACCES    EACCES    EACCES    EPERM     EACCES
connect to a TCP port   yes       EACCES    EACCES    EACCES    EPERM     EACCES
signal process 1        yes       EACCES    EACCES    EACCES    yes       EPERM
```

Here is the policy for *AppArmor*, which names files, and for *Smack*, which has one rule per line:
subject, object, access.

```{.txt include="41b-confine/lsmlab/apparmor.opald"}
```

```{.txt include="41b-confine/lsmlab/smack.opald"}
```

*TOMOYO* identifies a process by the chain of programs that led to it. *SELinux* first declares types, then
rules between types; here is the file without the 50 lines of declarations that any policy needs.

```{.txt include="41b-confine/lsmlab/tomoyo.opald"}
```

```{.txt include="41b-confine/lsmlab/selinux.opald"}
```

With *Landlock* there is no policy file. The daemon itself, in C, announces the rights that it
wants to control, then opens the exceptions:

```{.c include="41b-confine/lsmlab/opald.c" snippet="landlock"}
```

Three lessons come from writing them. The two label-based policies are only half of the work: something must put
the labels on the files (`setx` in `guest-init`; `restorecon` and `file_contexts` on Android). AppArmor and TOMOYO say
nothing on the pipe that receives the output, SELinux must allow it: it sees more, and asks more. And the
policy of Landlock is part of the program: nobody has to install it, but nobody can add it from outside either.

### The large modules: SELinux, AppArmor, Smack, TOMOYO

**[SELinux]{.idx key="SELinux!model"}** (2003, from the US National Security Agency) gives a context `user:role:type:level` to
each process and object. Three models work together. *Type enforcement* (TE) gives the rules between types; the type of a
process is called its *domain*. *Multi-level security* (MLS) compares levels, from public to
secret. *Multi-category security* (MCS) compares sets of categories, without hierarchy; Android uses it to separate
two applications that have the same domain (`c126,c256`). Everything is refused by default, for more than 100
classes of objects. The compiled policy answers a question in microseconds; the *[access
vector cache]{.idx key="SELinux!access vector cache (AVC)"}* (AVC) keeps the recent answers. On the running device:

```console
# cat /sys/fs/selinux/avc/cache_stats        (one line per core, first columns)
lookups hits misses
16455635 16353166 102469
18395786 18297626 98160
# cat /sys/fs/selinux/avc/hash_stats
entries: 507
buckets used: 296/512
longest chain: 6
```

The hit rate is 99.4 %. The table has 512 entries by default; a value larger than 512 in
`/sys/fs/selinux/avc/cache_threshold` helps a server with many domains, rarely a device.

**[AppArmor]{.idx key="AppArmor"}** (merged in 2.6.36, 2010; maintained by Canonical) attaches a *profile* to the path of a program. A process
without profile is not confined at all, which makes the adoption gradual: one profile at a time.
The mode *complain* logs instead of refusing, and `aa-logprof` turns the log into rules. Debian and Ubuntu enable it by
default; the packages Snap generate a profile for each application [@ksec-snap]. openSUSE, for a long time its
other home, installs SELinux by default since February 2025 [@ksec-opensuse].

**[Smack]{.idx key="Smack"}** (2.6.25, 2008) is label-based, like SELinux, but there is no language: a label is a
word, a rule is a line, and a few labels have a fixed meaning (`_` may be read by all, `*` is
accessible to all). Labels may be carried by IPv4 and IPv6 packets. Tizen has chosen it: each
application has its label [@ksec-tizen]. It is precise enough for one vendor and a known set of
applications; with thousands of labels, the number of lines grows as the product of subjects and objects.

**[TOMOYO]{.idx key="TOMOYO"}** (2.6.30, 2009, from NTT DATA) learns: in the mode *learning* it writes the rules
that a system needs while the administrator uses it. A domain is the history of the
executions, for example `<kernel> /sbin/init /bin/sh /usr/sbin/sshd`. It controls files, networks, mounts and
environment variables, but not signals, as our table shows. Two relatives exist outside the
kernel: *AKARI* is a loadable module made from the first version, and
*CaitSith* writes the rules by resource instead of by domain; it was proposed for Linux several times, the last one in
2022 [@ksec-caitsith], and it is not in Linux 7.4.

### The small modules

They do one thing, need no labels, and are designed to be added to a large module:

- *capability* (`security/commoncap.c`): the 41 capabilities themselves are a module, always active.
- *[Yama]{.idx key="Yama"}* (3.4, 2012): lets a process trace only its own children, or lets only root trace, or nobody.
- *[LoadPin]{.idx key="LoadPin"}* (4.7, 2016): modules and firmware must all come from one read-only file system, the
  first one used. Written for ChromeOS, where the root is protected by dm-verity.
- *[SafeSetID]{.idx key="SafeSetID"}* (5.1, 2019): a process that has `CAP_SETUID` may only change to the UIDs that a list allows.
  Written for ChromeOS, and used by Android since version 17 ([below](#sec-ksec-android)).
- *[Lockdown]{.idx key="lockdown (kernel)"}* (5.4, 2019): separates root from the kernel. At the level *integrity*, root cannot
  modify the running kernel (`/dev/mem`, kexec without signature, unsigned modules); at the level
  *confidentiality*, it cannot read its memory either (`/proc/kcore`, some uses of BPF and perf). Distributions switch it on when Secure Boot is
  active.
- *[IMA and EVM]{.idx key="IMA (Integrity Measurement Architecture)"}* (2.6.30, 2009 and 3.2, 2012): IMA computes the hash of files before their use, keeps the list in the TPM,
  and can require a signature; EVM protects their attributes. The cost is a hash of each whole file.
- *[IPE]{.idx key="IPE (Integrity Policy Enforcement)"}* (6.12, 2024, from Microsoft): does not measure anything; it asks where a file comes from. The policy
  is signed, and a rule names a property: "execute only what is on a dm-verity volume whose root hash is signed"
  [@ksec-ipe]:

```
policy_name=Opal policy_version=0.0.1
DEFAULT action=ALLOW
DEFAULT op=EXECUTE action=DENY
op=EXECUTE dmverity_signature=TRUE action=ALLOW
op=EXECUTE boot_verified=TRUE action=ALLOW
```

This policy has not been tested here: IPE needs a signed policy and a dm-verity volume. Two other ideas are
often announced and are not in Linux 7.4: the *integrity digest cache*, which would let IMA trust the lists of
hashes of the packages, and *Hornet*, a module that verifies the signature of BPF programs.

### Landlock and BPF: policies that arrive at run time

**[Landlock]{.idx key="Landlock"}** (5.13, 2021) is the only module made for unprivileged programs [@ksec-landlock]. Three system
calls build a set of rules and apply it to the calling thread; the children inherit it, up to 16 sets may be stacked, and each can
only remove rights. The program asks for the version (ABI) first, and adapts itself:

| ABI | Linux | New control                                                        |
|----:|:------|:-------------------------------------------------------------------|
| 1–3 | 5.13 to 6.2 | files: 15 rights; rename across directories; truncation      |
| 4   | 6.7   | TCP: `bind()` and `connect()` by port                              |
| 5   | 6.10  | `ioctl()` on devices                                               |
| 6   | 6.12  | *scopes*: abstract UNIX sockets and signals outside the sandbox    |
| 7   | 6.15  | refusals written in the audit log                                  |
| 8–12 | 7.0 to 7.4 | all threads at once; named UNIX sockets; UDP; capabilities and namespaces |

: The versions of Landlock. The running device has version 7; Linux 7.4 has version 12 {#tbl-ksec-landlock}

**[BPF LSM]{.idx key="BPF!LSM"}** (5.7, 2020) lets a privileged process attach a program to any hook [@ksec-bpf-lsm]. The policy is then
code, checked by the verifier, that can be replaced in a second, and may concern one cgroup only.
systemd uses it to restrict the file systems that a service may open. The following module, for one cgroup, forbids to start
programs and accepts connections to port 443 only:

```{.c include="41b-confine/bpf/gate.bpf.c" snippet="gate"}
```

On the kernel of the laboratory it works, and the processes outside the group see no difference:

```console
$ lsmlab/lab.sh --gate
bprm_check_security  load: yes, attach: yes
socket_connect       load: yes, attach: yes
outside        execve: yes, port 443: yes, port 80: yes
in the group   execve: Operation not permitted, port 443: yes, port 80: Operation not permitted
```

::: {.warning title="On the GKI, the module bpf is active but unusable"}
`bpf` is in the list of active modules of `android17-6.18`, and the kernel accepts to load the program above.
Attaching it fails with `EBUSY`. BPF redirects the hook by replacing an instruction at the start of a
kernel function, and that instruction is only there when the kernel is compiled with
`CONFIG_FUNCTION_TRACER`, which the GKI does not have. On arm64 the source answers `ENOTSUPP` before trying
(`bpf_arch_text_poke()`, `arch/arm64/net/bpf_jit_comp.c`). Do not design a product on BPF LSM without trying it
on its kernel. The other types of programs on cgroups work, and Android
[relies on them](#sec-ksec-cgroup-bpf).
:::

### Outside mainline

**[grsecurity]{.idx key="grsecurity"}** (2001) and **[PaX]{.idx key="PaX"}** (2000) are the origin of much of the hardening of today. PaX invented the randomization
of addresses and the pages that are never both writable and executable; grsecurity added a role-based access
control and restrictions of `/proc`, `chroot()` and `ptrace()`. The stable patches became reserved to customers in 2015, and the
last public patch, for Linux 4.9, dates from April 26, 2017 [@ksec-grsec]. In December 2026 it is a commercial product of
Open Source Security, Inc. for Linux 6.6 and 6.18, with its own compiler plugins (RAP for the control flow, KERNSEAL
for the data). The conditions attached to the subscription have been criticized as incompatible with the license of Linux; the
company sued the author of such an opinion for defamation and lost, a decision confirmed on appeal in February 2020 without a
judgment on the license itself [@ksec-perens].

Mainline took over many of the ideas, often rewritten. The copyright notices still say so in `mm/usercopy.c` (hardened user copy, 4.8, 2016) and in
the plugins that randomize the layout of structures (4.13, 2017) and erase the kernel stack (4.20, 2018). This
work is coordinated by the *[Kernel Self-Protection Project]{.idx key="Kernel Self-Protection Project (KSPP)"}* (KSPP), started in November 2015, which publishes the options that it recommends [@ksec-kspp].

Three other projects are alive in December 2026:

- *linux-hardened*: a small set of patches on each stable release, with stricter defaults; packaged by Arch Linux
  [@ksec-linux-hardened].
- *[LKRG]{.idx key="LKRG"}* (Linux Kernel Runtime Guard): a loadable module that checks at run time the integrity of the kernel code and
  of the credentials of the processes. It detects known methods of attack after the fact; its authors say that it can be bypassed
  by design. Version 1.0.1 dates from April 2026 [@ksec-lkrg].
- *[RSBAC]{.idx key="RSBAC"}*: a framework of its own, older than LSM, with several models at once. It is ported to 6.18, by a very small team, and
  publishes a continuous patch rather than releases [@ksec-rsbac].

None of them fits a certified Android device: they change the kernel, and the kernel is the one of Google
([chapter 56](#sec-kernel-gki)).

### The comparison

| Module      | Merged        | Names objects by   | Policy written in        | GKI 6.18 |
|:------------|:--------------|:-------------------|:-------------------------|:---------|
| SELinux     | 2.6.0, 2003   | label              | TE, CIL; compiled        | yes      |
| AppArmor    | 2.6.36, 2010  | path               | profile; compiled        | no       |
| Smack       | 2.6.25, 2008  | label              | triples in a file        | no       |
| TOMOYO      | 2.6.30, 2009  | path, history      | learned text             | no       |
| Landlock    | 5.13, 2021    | file tree, port    | C, in the program        | yes      |
| BPF LSM     | 5.7, 2020     | anything           | C, compiled to BPF       | loads only |
| Yama        | 3.4, 2012     | process            | one sysctl               | no       |
| LoadPin     | 4.7, 2016     | file system        | none                     | no       |
| SafeSetID   | 5.1, 2019     | UID, GID           | `source:destination`     | yes      |
| Lockdown    | 5.4, 2019     | operation          | a level                  | no       |
| IPE         | 6.12, 2024    | origin (dm-verity) | rules, signed            | no       |
| IMA, EVM    | 2.6.30, 3.2   | content (hash)     | rules on files, keys     | no       |
| grsecurity  | never         | path, role         | RBAC file, learned       | no       |
| LKRG        | never         | internal state     | none                     | no       |

: The modules in December 2026: identity {#tbl-ksec-modules}

Those that are merged are all *Supported* or *Maintained* in the file `MAINTAINERS` of Linux 7.4.

| Module     | Strong points                              | Limits                                   | Found in                    |
|:-----------|:-------------------------------------------|:-----------------------------------------|:----------------------------|
| SELinux    | complete, analyzable, applies to root      | long to write; every file has a label    | Android, Fedora, RHEL       |
| AppArmor   | readable; one program at a time            | several names per file; the rest is free | Ubuntu, Debian, Snap        |
| Smack      | tiny; network labels                       | few tools; many lines                    | Tizen                       |
| TOMOYO     | learns by itself; good for analysis        | no signals; paths                        | rare                        |
| Landlock   | no privilege, no administrator             | files, ports, a few scopes               | browsers, sandboxes         |
| BPF LSM    | any logic, replaced live                   | needs root, BTF and ftrace               | servers, systemd            |
| Yama       | one number                                 | `ptrace()` only                          | Ubuntu, ChromeOS            |
| LoadPin    | no key to manage                           | modules and firmware only                | ChromeOS                    |
| SafeSetID  | tames `CAP_SETUID`                         | static list                              | ChromeOS, Android 17        |
| Lockdown   | protects the kernel from root              | useless without verified boot            | distributions, Secure Boot  |
| IPE        | almost free at run time                    | needs a verified volume                  | embedded, cloud             |
| IMA, EVM   | works on any file system; attestation      | hash cost; keys to manage                | servers, RHEL               |
| grsecurity | the most complete                          | commercial; large patch                  | private systems             |
| LKRG       | added to any kernel                        | detects late; can be bypassed            | servers                     |

: The modules in December 2026: choice {#tbl-ksec-choice}

## What Android uses, and why {#sec-ksec-android}

### Why SELinux

The first versions of Android relied on one UID per application. That separates applications, but does nothing about the
daemons that run as root: the well-known exploits of 2010 and 2011, GingerBreak or Exploid, attacked one of them. In 2013 Stephen Smalley and Robert Craig, of the NSA,
published *SE Android* [@ksec-seandroid], which became the code of AOSP. The reasons still hold:

- the policy covers everything, including Binder, properties and services, for which *user-space*
  programs ask SELinux questions; a path-based module has nothing to say on a Binder call;
- the label of a file follows it, and the partitions of Android are built with their labels;
- a policy without a fallback can be *tested*: `neverallow` rules are assertions verified at
  the build and by the CTS on the final product;
- the authors compared it with an earlier work based on TOMOYO, and preferred labels to
  names for the separation of data.

SELinux was permissive in Android 4.3 (2013), enforced for a few domains in 4.4 (`installd`, `netd`, `vold`, `zygote`), and for all
since 5.0 (2014) [@intro-selinux].

### The other modules of the GKI

| Module     | Since       | What Android does with it                                              |
|:-----------|:------------|:-----------------------------------------------------------------------|
| capability | always      | the lines `capabilities` of the `.rc` files; `system_server`           |
| selinux    | 4.3         | the policy of the platform and of the vendor ([chapter 49](#ch-selinux)) |
| landlock   | May 2025    | available to applications; probed by the GPU process of Chrome          |
| safesetid  | Oct. 2025   | locks the UID of the application zygotes                               |
| bpf        | March 2025  | nothing in AOSP; cannot be attached                                    |

: The active modules of android17-6.18, and the date of the option in gki_defconfig {#tbl-ksec-gki}

SafeSetID closes an old hole. An [application zygote](#sec-security-isolated) belongs to an application, but must create
isolated processes that have other UIDs, so it keeps the capability `CAP_SETUID`. Until Android 16 only a seccomp filter
kept it inside its range of UIDs. In Android 17, `system_server` writes the allowed changes into
the kernel (`UidTransitionPolicy.java`):

```console
# cat /sys/kernel/security/safesetid/uid_allowlist_policy
10131:10131
10134:10134
10135:10135
```

A UID that appears on the left may only change to those of its lines; a UID that does not appear is not limited. These three
zygotes may thus become nobody else. When one must start an isolated process, `system_server` adds a line
such as `10131:90007`, and removes it as soon as the process is initialized: the right exists for a few
milliseconds. Only `system_server` may write this file, and the SELinux policy says it with a `neverallow`.

What the missing modules would do is done otherwise. For Yama: rules on the permission `process ptrace`. For LoadPin: the permission `system module_load`, which a
`neverallow` limits to files of the read-only partitions. For Lockdown: root has a domain like the
others, and none may write to the memory of the kernel. For IMA and IPE: verified boot with
dm-verity for the partitions, fs-verity and APK signatures for the rest ([chapter 51](#ch-keys)).

### May a product add a module?

Technically an LSM cannot be a loadable module: `security_add_hooks()` is an `__init` function and is not
exported. Adding one means compiling another kernel, and that is where the problems begin:

- A device that uses the GKI must boot the binary signed by Google; the VTS verifies it
  ([chapter 56](#sec-kernel-gki)).
- The option may change the *interface of the modules*. `struct lsm_prop`, for example, receives a field when AppArmor or
  Smack is compiled: the modules built for the GKI no longer fit.
- AppArmor and Smack are exclusive. Put before SELinux in the order, they turn it off: `init` cannot
  load its policy, and the CTS fails (`SELinuxHostTest`).
- Yama, LoadPin, Lockdown and IPE could be added next to SELinux. The right way is to propose the option for the Android
  Common Kernel, as was done for Landlock and SafeSetID, not to keep a private kernel.

A vendor may *observe* SELinux from its modules: five restricted hooks (`include/trace/hooks/selinux.h`
and `avc.h`) report the changes of its state and of the AVC. They return nothing, so that they cannot
modify a decision. A product that is not certified by Google (a fixed-function device, for example) is free to compile what it wants, at the price
of its own maintenance.

### What others chose

ChromeOS shows how much can be stacked. Its kernel 6.12 has LoadPin, SafeSetID, Yama, Landlock, BPF and SELinux. The main tool,
however, is [Minijail]{.idx key="Minijail"}, a library that combines namespaces, seccomp and capabilities for each
service [@ksec-chromeos]. Ubuntu and Debian use AppArmor; Fedora, RHEL and openSUSE use SELinux; Tizen uses Smack. The
pattern is clear: *one* large module that names everything, and small ones for what
it cannot express.

## Hardening the kernel itself {#sec-ksec-hardening}

A security module protects nothing if the kernel that runs it is taken over. Hardening aims at making a memory error in
the kernel impossible to use, or at least visible.

### The mechanisms

| Mechanism                          | What it stops                              | GKI arm64          | Device x86_64   |
|:-----------------------------------|:-------------------------------------------|:-------------------|:----------------|
| [KASLR]{.idx key="KASLR"} (`RANDOMIZE_BASE`) | addresses known in advance       | yes                | yes             |
| `STRICT_KERNEL_RWX`                | changing code, executing data              | yes                | yes             |
| [kCFI]{.idx key="kCFI"} (`CFI`)    | indirect call to a function of another type | yes               | yes, with IBT   |
| [Shadow call stack]{.idx key="shadow call stack"} | overwritten return address  | yes, or PAC        | no              |
| `STACKPROTECTOR_STRONG`            | overflow of an array on the stack          | yes                | yes             |
| `VMAP_STACK`                       | overflow of the stack itself               | yes                | yes             |
| `INIT_STACK_ALL_ZERO`              | use of an uninitialized variable           | yes                | yes             |
| `INIT_ON_ALLOC_DEFAULT_ON`         | secrets left in new memory                 | yes                | yes             |
| `HARDENED_USERCOPY`                | copy beyond an object, to or from a program | yes               | yes             |
| `FORTIFY_SOURCE`, `UBSAN_BOUNDS`   | `memcpy()` and index out of bounds         | yes                | yes             |
| `SLAB_FREELIST_*`, `SLAB_BUCKETS`  | corruption and placement in the heap       | yes                | yes             |
| `LIST_HARDENED`                    | corrupted linked lists                     | yes                | yes             |
| `PAN`, `KPTI`                      | the kernel led to user memory; Meltdown    | yes                | yes (SMAP)      |
| [KFENCE]{.idx key="KFENCE"}        | use after free, by sampling: 63 objects    | every 500 ms       | every 500 ms    |
| [MTE]{.idx key="MTE!in the kernel"} (`KASAN_HW_TAGS`) | use after free, overflow, always | built, often off | no     |
| `RANDSTRUCT`                       | knowing the layout of structures           | no                 | no              |

: Self-protection of the kernel, android17-6.18 {#tbl-ksec-hardening}

The last column is read on the device; that of arm64 comes from `gki_defconfig` and from the defaults of Linux. A few
words on what differs from a distribution:

- *Return addresses*. On arm64 the kernel is compiled for *pointer authentication* (PAC): each return address is signed. On a processor without
  PAC, the kernel replaces these instructions, at boot, by those of a *shadow call stack*, a second stack that keeps only the
  addresses (`UNWIND_PATCH_PAC_INTO_SCS`). *BTI*, which marks the valid targets of a jump, is disabled in the kernel since 2023: it costs instructions on
  processors that lack it, and kCFI covers nearly the same attacks.
- *kCFI* [@ksec-kcfi]. Before each indirect call the code compares a hash of the type of the function. A mismatch stops the
  kernel. This is why a vendor module with a bad cast crashes on Android and not elsewhere.
- *MTE*. The hardware gives a tag to each 16 bytes of memory and to each pointer. Google recommends turning the kernel part off in production
  (`kasan=off`), because of its cost and of the errors that it would reveal in drivers [@ksec-mte]; turn it on
  for the tests of a product. GrapheneOS makes the opposite choice.
- *`RANDSTRUCT`* shuffles the fields of structures. It cannot work with modules compiled by somebody else.
- *Rust* removes the errors instead of catching them. The GKI contains a Binder driver in Rust
  ([chapter 24](#sec-binder-drivers)).

The modules are signed at the build (`MODULE_SIG_ALL`), but the signature is not required: the vendor could not sign its own. The
option `MODULE_SIG_PROTECT`, specific to Android, is the compromise: an unsigned module is loaded, but cannot take the
place of a [module of Google](#sec-kernel-hooks).

### Comparing with the recommendations

The tool `kernel-hardening-checker` compares a configuration with the advice of KSPP, grsecurity, CLIP OS, GrapheneOS and others
[@ksec-khc]. Given the configuration and the sysctls of the running device, it reports 201 checks satisfied and
99 not. The number means little by itself: 43 of the 99 are about features that exist and that a server could remove
(`COMPAT`, `KPROBES`, `BPF_SYSCALL`, `USERFAULTFD`...), and two come from the renaming of `CFI_CLANG` to `CFI` in
6.18. The script `secstate.py` of `examples/41b-confine` (`secstate.sh` is the same in bash) asks a shorter question: which
*important* recommendation is not followed, and what does Android do instead? For the requirements of
Android itself, see the [script of the kernel chapter](#sec-kernel-config).

```console
$ ./secstate.py
== security modules
active: capability landlock safesetid selinux bpf
in CONFIG_LSM, not in the kernel: lockdown yama loadpin smack tomoyo apparmor ipe
SELinux: enforcing
SafeSetID: 3 rules
== options of the kernel: 27 as advised, 9 different
RANDOMIZE_KSTACK_OFFSET_DEFAULT     n  boot parameter randomize_kstack_offset=1
INIT_ON_FREE_DEFAULT_ON             n  boot parameter init_on_free=1
RANDOM_KMALLOC_CACHES               n  not in the GKI
RANDSTRUCT_FULL                     n  would change the interface of the modules
MODULE_SIG_FORCE                    n  modules of the vendor are not signed: MODULE_SIG_PROTECT
LEGACY_TIOCSTI                      y  SELinux: neverallowxperm on TIOCSTI
SECURITY_YAMA                       n  SELinux: rules on process:ptrace
SECURITY_LOCKDOWN_LSM               n  SELinux: root is confined too
SECURITY_SELINUX_DEVELOP            y  init of a user build refuses the permissive mode
== sysctls: 7 as advised, 8 different
kernel.dmesg_restrict               0  SELinux: applications have no syslog_read
kernel.perf_event_paranoid         -1  SELinux: class perf_event
kernel.unprivileged_bpf_disabled    0  SELinux: class bpf
kernel.io_uring_disabled            0  SELinux: class io_uring, and seccomp in applications
kernel.modules_disabled             0  SELinux: modules come from read-only partitions
fs.protected_symlinks               0  SELinux: services do not read the links of applications
fs.protected_hardlinks              0  SELinux: applications have no permission link outside
net.core.bpf_jit_harden             0  SELinux: only bpfloader has prog_load
```

::: {.warning title="Read the sysctls with the policy, not alone"}
An audit tool made for servers marks `perf_event_paranoid = -1` and `unprivileged_bpf_disabled = 0` as severe faults. On Android
the first is written by `init-perfetto.rc`, the second by the BPF loader of the network module, and both on purpose: the
sysctl only knows "privileged" and "not privileged", while SELinux knows which daemon asks. The consequence is
that a *permissive domain loses these protections too*. One more reason to have none in a product.
:::

Two of the nine options can be corrected without another kernel, from the command line in `BoardConfig.mk`: `init_on_free=1`
and `randomize_kstack_offset=1`. The first has a real cost in allocations: measure it before.

### Reducing the attack surface

The safest code is that which nobody can reach. Android removes what it can from the GKI (`/dev/mem`, kexec, `/proc/kcore`, System V IPC, the automatic
loading of modules), then hides the rest:

- `/proc` is mounted with `hidepid=invisible`: a process sees only its own entries, except the group `readproc` (3009).
- `kptr_restrict` is 2: the addresses in `/proc/kallsyms` are zeros, for root too.
- [io_uring]{.idx key="io\_uring"} was used by 60 % of the exploits submitted to the kernel reward program of Google, according to its report of 2023 [@ksec-uring]. It is
  compiled, because `snapuserd`, `fastbootd`, `logd` and `statsd` use it. Applications cannot call it: their seccomp
  filter does not have it, and `untrusted_app` cannot own its descriptors.
- `userfaultfd` is reserved to the garbage collector of ART and to page faults that come from user space
  (`vm.unprivileged_userfaultfd` is 0).
- Seccomp gives each application [230 system calls](#sec-security-seccomp) out of 360. On the running device, 57 processes
  have a filter: the applications, `system_server`, and the media services.

When all of this fails and the kernel is taken over, one line remains: on arm64, *pKVM* runs above the kernel, which cannot read the memory
of protected virtual machines ([chapter 52](#ch-avf)).

## Namespaces {#sec-ksec-namespaces}

A [namespace]{.idx key="namespaces"} gives a group of processes its own version of a global table. A process
enters a new one with `clone()` or `unshare()`, an existing one with `setns()` on a file of `/proc/PID/ns` [@ksec-namespaces]. The
question asked is not "may you?" but "does it exist?": what is not in the namespace cannot be named, thus not attacked.

| Kind    | Private table                       | GKI | Used by Android for                                       |
|:--------|:------------------------------------|:---:|:----------------------------------------------------------|
| mount   | mount points                        | yes | each application, `system_server`, `init` at boot         |
| network | interfaces, routes, ports           | yes | automotive products; nothing on a phone                   |
| UTS     | host name                           | yes | nothing                                                   |
| cgroup  | root of the cgroup tree             | yes | nothing                                                   |
| PID     | process numbers                     | no  | –                                                         |
| user    | UIDs, capabilities                  | no  | –                                                         |
| IPC     | System V IPC, POSIX queues          | no  | neither exists in the kernel                              |
| time    | monotonic and boot clocks           | no  | –                                                         |

: The eight kinds of namespaces and android17-6.18 {#tbl-ksec-ns}

On the running device, `secstate.py` counts:

```console
== namespaces
mnt      54 different, 343 of 398 processes in the first
net       1 different, 398 of 398 processes in the first
uts       1 different, 398 of 398 processes in the first
cgroup    1 different, 398 of 398 processes in the first
not in the kernel: ipc pid time user
```

### How Android uses them

*Mounts* are the only kind used everywhere. When the zygote creates an application, the child calls `unshare(CLONE_NEWNS)`
(`com_android_internal_os_Zygote.cpp`), then hides the directories of the other applications and mounts the
view of the shared storage that corresponds to the permissions ([chapter 48](#sec-security-namespaces)). When a permission changes, `vold`
enters the namespace of each process of the application with `setns()` and replaces the mount. A daemon of `init` may
have its own namespace with the line `namespace mnt`. At boot, `init` may itself use two of them, one for the programs that start before `/data`
is available and one for the others (`system/core/init/mount_namespace.cpp`); on the running device, the property `ro.init.mnt_ns.count` is
1, because the APEX files can be mounted early.

*Networks* are not separated by namespaces. All the applications share the same interfaces, and Android selects the network of a socket
with marks, routing tables per UID, and BPF ([chapter 44](#sec-net-fwmark)). A namespace per profile would need as many virtual cables
and would hide the interfaces from `netd`. An OEM may nevertheless isolate a component: `init` has the line `enter_namespace net PATH`, used by the
automotive targets of AOSP (`device/google/sdv`).

*PID namespaces* are absent, although `init` still accepts `namespace pid` in an `.rc` file, and Minijail its option
`-p`: with this kernel the service does not start. An isolated service of an application is isolated by its UID, its domain and
its filter, not by a namespace.

*[User namespaces]{.idx key="namespaces!user"}* are absent too. They let a process without privilege be root *inside*, with all the capabilities on the
other namespaces that it creates; it then reaches code of the kernel that was written for administrators, such as netfilter or the mount of file systems.
This is the foundation of rootless containers, and a frequent first step of exploits; Ubuntu restricts them with
AppArmor since 2023 for this reason [@ksec-userns]. Android, whose applications have an identity and a sandbox already, simply does without:

```console
$ unshare -U true
unshare: Invalid argument
```

Microdroid, the small Android of the virtual machines, goes further: it has no network, UTS, PID nor time namespace.

*Minijail* is the tool of ChromeOS that puts namespaces, capabilities, UID and seccomp behind one library and one command. Android
uses a small part of it: the media processes that parse files, `mediaextractor` and `media.swcodec`, call `SetUpMinijail()`, which sets
`no_new_privs` and a seccomp filter (`frameworks/av/media/module/minijail/minijail.cpp`). The filter is a text file with one system call per line,
such as `futex: 1`, or a condition on an argument: `mmap: arg2 in ~PROT_EXEC || arg2 in ~PROT_WRITE` refuses memory that is both
writable and executable. crosvm, the monitor of the virtual machines, could isolate each of its
devices with Minijail; Android starts it with `--disable-sandbox` and relies on its SELinux domain.

### Why containers are difficult on Android

| Element             | Docker container           | Android application             | Virtual machine (AVF)         |
|:--------------------|:---------------------------|:--------------------------------|:------------------------------|
| Identity            | UID in a user namespace    | one UID per application         | a kernel of its own           |
| Files               | own root (overlay)         | shared root, private view       | own disks                     |
| Processes           | PID namespace              | `hidepid`, SELinux              | invisible                     |
| Network             | network namespace, bridge  | UID, marks, BPF                 | virtual interface             |
| System calls        | all but about 45           | 230 of 360                      | all, of its own kernel        |
| MAC                 | AppArmor or SELinux        | SELinux, with categories        | SELinux on both sides         |
| Resources           | cgroup limits              | cgroup per process, `lmkd`      | memory and cores fixed        |

: Three ways to isolate {#tbl-ksec-containers}

Android itself runs in a container without difficulty: *Waydroid* starts it with LXC on a Linux distribution, provided that the host has the Binder
driver ([chapter 65](#ch-variants)). The contrary is hard. The script `check-config.sh` of Docker [@ksec-moby], given the configuration of the GKI,
finds nine necessary options missing, among them `PID_NS`, `IPC_NS`, `POSIX_MQUEUE`, `CGROUP_DEVICE`, and `BRIDGE_NETFILTER`; for a container without root,
`USER_NS` is missing too. There are also conflicts of ownership: `init` has mounted the cgroups its own way, `netd` believes that it alone
writes the firewall, and the SELinux policy has no domain for a container engine.

There are three answers, from the best to the worst:

1. Put the Linux programs in a *virtual machine* with AVF: this is how the Terminal application runs Debian ([chapter 52](#ch-avf)). The
   GKI does not change.
2. Port the program as an Android daemon, with its domain, its user and its limits.
3. Compile a kernel with the missing options and write the policy. This is acceptable for a product that will not be certified, and the
   surface of attack of the kernel grows for all the applications.

## Cgroups {#sec-ksec-cgroups}

Namespaces limit what a process sees; [cgroups]{.idx key="cgroups"} (control groups) limit what it consumes. They are directories: a process
belongs to one directory of each hierarchy, its children are born in the same, and files give the limits
and the counters. The second version [@ksec-cgroup2] has one tree for all controllers and one rule: processes are
in the leaves. The first has one tree per controller. Android 17 uses both, for a historical reason: the groups of the
scheduler existed before the second version.

| Mount point      | Version | Controllers              | Groups created by `init`                            |
|:-----------------|:-------:|:-------------------------|:----------------------------------------------------|
| `/dev/cpuset`    | 1       | which cores              | `top-app`, `foreground`, `background`, `restricted`... |
| `/dev/cpuctl`    | 1       | share of time, [uclamp]{.idx key="uclamp"} | the same, and `rt`, `dex2oat`, `camera-daemon`... |
| `/dev/blkio`     | 1       | disk                     | `background`                                        |
| `/sys/fs/cgroup` | 2       | memory, freezer, BPF     | `system/uid_U/pid_P`, `apps/uid_U/pid_P`            |

: The hierarchies of the running device, described by /system/etc/cgroups.json {#tbl-ksec-cgroups}

The slide 220 of the course of 2014 showed the ancestor of the last line: `/acct`, a tree with one directory per UID that only counted time.
Memory uses version 2 on all the devices that are born with Android 17: the first version of its controller is no longer compiled.

![The groups of two processes of the running device](figures/ch41b-cgroup.pdf){#fig-ksec-cgroup width=95%}

### Who writes what

The programs of the platform do not write these paths directly. The library `libprocessgroup` reads two files: `cgroups.json` says where the controllers are
mounted, `task_profiles.json` gives names to actions [@ksec-cgroup-doc]. A vendor may add its own files in `/vendor/etc`. An *attribute* is a file, a
*[profile]{.idx key="task profiles"}* is a list of actions, and an *aggregate* is a list of profiles:

```json
{ "Name": "ProcessCapacityLow",
  "Actions": [ { "Name": "JoinCgroup",
                 "Params": { "Controller": "cpuset", "Path": "background" } } ] },
{ "Name": "Frozen",
  "Actions": [ { "Name": "SetAttribute",
                 "Params": { "Name": "FreezerState", "Value": "1" } } ] },
{ "Name": "CPUSET_SP_BACKGROUND",
  "Profiles": [ "HighEnergySaving", "ProcessCapacityLow", "LowIoPriority", "TimerSlackHigh" ] }
```

The groups per process are created by `init` for its services and by the zygote for the applications (`createProcessGroup()`). They
also have a use that is not a limit: to kill an application with everything that it has started, `system_server` writes in
`cgroup.kill`, and no child can escape. The life of an application then goes as follows:

```{.seq caption="An application goes to the background, then is frozen" #fig-ksec-freeze}
participants: system_server, libprocessgroup, Binder, cgroups, Application
system_server: the state becomes "cached"
system_server -> libprocessgroup: setProcessGroup(pid, background)
libprocessgroup -> cgroups: pid in cpuset/background and cpuctl/background
system_server: 10 seconds without change
system_server -> Binder: freezeBinder(pid, true)
Binder --> system_server: no transaction is pending
system_server -> libprocessgroup: SetProcessProfiles(uid, pid, "Frozen")
libprocessgroup -> cgroups: 1 in cgroup.freeze
cgroups -> Application: no thread runs any more
== the user comes back ==
system_server -> cgroups: 0 in cgroup.freeze, through libprocessgroup
system_server -> Binder: freezeBinder(pid, false)
system_server -> cgroups: pid in top-app
```

At the time of the measure, 30 of the 52 processes of applications were frozen. The choice of the victims when memory is short belongs to `lmkd`, not to the
kernel ([chapter 31](#sec-am-freezer) for the freezer, [chapter 32](#ch-memory) for the memory).

### BPF programs on the root group {#sec-ksec-cgroup-bpf}

A cgroup also carries [BPF programs]{.idx key="BPF!on cgroups"}. Those of the root apply to every process:

```console
# bpftool cgroup tree        (15 programs, shortened)
/sys/fs/cgroup
    cgroup_inet_ingress      cgroup_inet_egress       cgroup_inet_sock_create
    cgroup_inet4_bind        cgroup_inet6_bind        cgroup_inet4_connect
    cgroup_udp4_sendmsg      cgroup_getsockopt        cgroup_setsockopt        ...
```

They count the traffic per UID, refuse a socket to an application without the permission `INTERNET`, and block ports. `netd`
attaches them (`BpfHandler.cpp`); [chapter 44](#sec-net-bpf) follows a packet through them.

### Limits for a daemon

By default a service of `init` has a group and no limit. These lines give it some; the program leaks on purpose:

```{.txt include="41b-confine/limits.rc" snippet="limits"}
```

::: {.warning title="A service that init refuses to start"}
Copy these lines into a product, and the service never starts: `init` tries again every five seconds, and `getprop init.svc.opal_leak` answers `restarting`.
The kernel log says why. The manual of `init` does not:

```console
[    9.815720] init: starting service 'opal_leak'...
[    9.817854] libprocessgroup: service memory controls are used without per-process memory
               cgroup support
[    9.818052] init: Service 'opal_leak' failed to start due to a fatal error
[    9.818646] init: Could not restart process 'opal_leak':
               createProcessGroup(2950, 1366, 1) failed for service 'opal_leak':
               Invalid argument
```

`createProcessGroup()` rejects every keyword `memcg.*`, except `memcg.swappiness`, unless `ro.config.per_app_memcg` is `true`; by default the property
has the value of `ro.config.low_ram` [@ksec-processgroup]. We removed one line after the other to find it. The property is not free: with it, `lmkd` also
gives a `memory.low` to each application (`register_oom_adj_proc()` in `lmkd.cpp`).
:::

Set the property in the `build.prop` of a partition, or leave it and let `init` write the limit itself, one level higher, in
the group of the UID. The process stays below it, and the rest of the device does not change:

```{.txt include="41b-confine/limits.rc" snippet="uid_trigger"}
```

In a group with the same limit and the same score, the kernel of the running device ends the leak at 64 MB:

```console
# dmesg | grep "Memory cgroup"
Memory cgroup out of memory: Killed process 20924 (tail) ... anon-rss:63024kB, file-rss:4680kB
```

`rlimit nproc` counts *all* the processes of the UID: with `user system`, which has hundreds, the service would not even
start. One more reason to give each daemon its own user. The keywords `memcg.limit_percent` and `memcg.limit_property` give the same limit as a part of the RAM or from a property;
`memcg.soft_limit_in_bytes` writes `memory.low`, a *guarantee* rather than a limit. `memcg.swappiness` has no
effect any more, and `writepid` into a cgroup is replaced by `task_profiles`.

::: {.warning title="A memory limit without a victim"}
`init` gives itself the value -1000 in `/proc/1/oom_score_adj`, "never kill me", and its services inherit it. If you limit the memory of such a
service, the kernel looks for a victim in the group, finds only processes that it may not kill, and the
allocation is retried for ever: one core at 100 %, and a daemon that no longer answers. We met it with the
first version of `confine`: `memory.events` counted 19,728 times `oom` and 0 times `oom_kill`. Every `memcg.limit_*` needs a line
`oom_score_adjust` with a value above -1000.
:::

### Against the exhaustion of resources

An application needs no flaw to make a device unusable: it is enough to take all of something. What limits it?

| Resource       | Limit of an application                                         | Weak point                          |
|:---------------|:----------------------------------------------------------------|:------------------------------------|
| CPU            | `background`: few cores, small share; frozen when cached        | the visible application has all     |
| Memory         | `lmkd`; `memory.high` for some; heap of ART                     | native memory of a visible one      |
| Processes      | 32 children outside of components ("phantom"), then killed      | `pids.max` is not used              |
| Descriptors    | `RLIMIT_NOFILE`: 32,768, raised to 524,288                      | the server that receives them       |
| Disk space     | quota of f2fs or ext4, by UID; cache cleaned                    | logs of a daemon                    |
| Binder         | 1 MB per process; 6,000 proxies per UID in `system_server`      | your own service: count its clients |
| Logs           | fixed size of each buffer of `logd`                             | one noisy program erases the others |

: What bounds an application {#tbl-ksec-dos}

`memory.high` slows a process down instead of killing it; on the running device 5 of the 52 processes of applications have one, 1 or 2 GB. Here is
the state of the whole, as given by `secstate.py`:

```console
== cgroups
system  31 users, 104 groups, 6 frozen, 2151 MB
apps    46 users, 52 groups, 30 frozen, 563 MB
memory.max set in 0 groups, memory.high in 5
```

No service of the platform has a hard limit. For a vendor daemon that parses data from outside, set one: a leak then restarts a daemon, instead of making `lmkd`
kill the applications of the user one after the other.

## A program that confines itself {#sec-ksec-confine}

`confine.c` of `examples/41b-confine` puts all of this together. It applies five steps, and after each one tries thirteen operations. Started as root:

```console
operation / after the step     nothing    cgroup     namespaces privileges landlock   seccomp
read its configuration         yes        yes        yes        yes        yes        yes
write its state                yes        yes        yes        yes        yes        yes
use 64 MB of memory            yes        killed     killed     killed     killed     killed
see an active interface        yes        yes        none       none       none       EPERM
read packages.xml              yes        yes        ENOENT     ENOENT     ENOENT     ENOENT
read /proc/1/maps              yes        yes        yes        ENOENT     ENOENT     ENOENT
chroot()                       yes        yes        yes        EPERM      EPERM      EPERM
signal process 1               yes        yes        yes        EPERM      EPERM      EPERM
connect to an abstract socket  yes        yes        refused    refused    refused    EPERM
read /system/etc/hosts         yes        yes        yes        yes        EACCES     EACCES
execute /system/bin/true       yes        yes        yes        yes        EACCES     EPERM
io_uring_setup()               yes        yes        yes        yes        yes        EPERM
create a user namespace        EINVAL     EINVAL     EINVAL     EINVAL     EINVAL     EPERM
```

Each column adds something that the previous ones did not have, and the answers have different meanings: `ENOENT`, it does not exist here; `EACCES`, a rule on this
object; `EPERM`, never, for anything. The first two steps:

```{.c include="41b-confine/confine.c" snippet="cgroup"}
```

```{.c include="41b-confine/confine.c" snippet="namespaces"}
```

Then the privileges. `no_new_privs` makes `execve()` unable to add any: without it, a process that is not root may install neither a seccomp
filter nor a Landlock domain.

```{.c include="41b-confine/confine.c" snippet="privileges"}
```

*The order matters.* Creating a namespace needs `CAP_SYS_ADMIN`, so the capabilities go after it. The bounding set must be emptied before the change
of UID. Landlock opens the files of its rules, so it goes before the filter that would forbid its system calls. And seccomp
is last, because it refuses the tools of all the other steps.

Without root (`adb shell`), the last three steps work the same way: *any* native code, even in an application, can do them for the
part that reads untrusted data. In a daemon of the platform, `libminijail` does it in a few lines, and `init` does the first ones from the
`.rc` file. SELinux does the rest, from outside, and does not depend on the program being honest.

## Defense in depth for a product {#sec-ksec-depth}

No mechanism is enough, and each one has a known failure. What counts is what remains when one falls:

| Threat                                | Mechanisms, from the outside to the inside                        | How to verify                                 |
|:--------------------------------------|:------------------------------------------------------------------|:----------------------------------------------|
| Hostile application                   | UID, permissions, `untrusted_app`, seccomp                        | `examples/40-sandbox`, CTS                    |
| Flaw in a media parser                | isolated process, minijail, no network                            | `grep Seccomp /proc/PID/status`               |
| Flaw in a vendor daemon               | user, `capabilities`, domain, limits                              | `secstate.py`: root with all capabilities     |
| Root obtained by the attacker         | SELinux on root, read-only partitions, `module_load`              | `neverallow` tests of the CTS                 |
| Flaw in the kernel reached by a program | seccomp, `ioctlcmd` lists of SELinux, fewer drivers             | `sesearch --allowxperm`                       |
| Memory error in the kernel            | table of the [hardening](#tbl-ksec-hardening), Rust               | `kernel-hardening-checker`                    |
| Kernel taken over                     | pKVM, secure element, KeyMint in the TEE                          | `ro.boot.hypervisor.protected_vm.supported`   |
| Modified system                       | verified boot, rollback protection                                | `ro.boot.verifiedbootstate` is `green`        |
| Exhaustion of resources               | cgroups, `lmkd`, limits of the daemon                             | `memory.events`, `test-limits.sh`             |
| Known flaw not corrected              | updates of the GKI, of the modules, of the vendor                 | `uname -r`, `ro.build.version.security_patch` |

: Threats, mechanisms, and checks {#tbl-ksec-depth}

The last line is the first in importance. Most of the real attacks use flaws that are already corrected in the stable branch of the kernel; the GKI
makes the update possible without touching the modules, provided that somebody does it.

**A method**, in this order, for each vendor daemon:

1. List what it needs: files, devices, sockets, capabilities, memory. `strace` and the denials of a permissive domain on the
   *bench* give the list.
2. Give it a user of its own, and the line `capabilities`, even empty.
3. Write its domain, without permissive ([chapter 49](#ch-selinux)).
4. Give it limits: memory with `oom_score_adjust`, processes, descriptors.
5. If it reads data from outside, separate the parser, and confine it with minijail or Landlock.
6. Write a test of what must be *refused*, and run it in each build.

**The checklist** for the kernel of a product:

- the GKI is the one of a recent monthly release, and `uname -r` proves it;
- `/sys/kernel/security/lsm` contains `selinux`, `getenforce` answers `Enforcing`, no domain is permissive (`seinfo --permissive` on the final policy);
- the kernel command line contains no `lsm=`, `security=`, `nokaslr`, `mitigations=off` nor `init_on_alloc=0`;
- `secstate.py --save` before and after each change of the kernel, and a `diff`;
- no process that is not in your list runs as root with all the capabilities;
- each device node of the vendor has a type, an owner, and an `ioctl` list;
- no debugging interface of a driver in `sysfs` or `debugfs` (`debugfs` is not mounted in a `user` build);
- the vendor modules are tested on a build with KASAN, and on hardware with MTE when there is one;
- CTS and VTS pass: `CtsSecurityHostTestCases`, `KernelConfigTest`, `ProcessMustUseSeccompTest`.

::: exercises
1. On Cuttlefish, compare `CONFIG_LSM` with `/sys/kernel/security/lsm`. Then run `lsmlab/lab.sh --boot` with three orders of your choice,
   one with SELinux and Smack together. What does the flag "exclusive" do?
2. Run `secstate.py --save a.txt`, open five applications, save again, and compare the reports. Which numbers changed, and why does
   the number of mount namespaces follow the number of applications?
3. In `confine.c`, put the step `privileges` before `namespaces`, then `seccomp` before `landlock`. Predict the errors, then check.
4. Add to the policies of the laboratory the right to connect to TCP port 9 only. Which modules can say "port 9", and which only "TCP"?
5. Find an application whose `cgroup.freeze` is 1 and send it `SIGQUIT`, which asks for the stacks of its threads. When is the
   trace written? Compare with `SIGKILL`.
6. `kernel.unprivileged_bpf_disabled` is 0 on the device. Find the rule that nevertheless prevents an application from loading a program, and
   the test of the CTS that would notice its disappearance.
7. A supplier asks you to enable `CONFIG_USER_NS` for its container engine. Write the answer: the risk, the effect on certification, and
   two alternatives.
8. A vendor daemon has `memcg.limit_in_bytes` and no `oom_score_adjust`. Describe what the user sees on the day of the leak, and how you
   recognize the problem from `dumpsys cpuinfo` and `memory.events`.
:::
