# Virtual Machines: pKVM, AVF, Microdroid {#ch-avf}

SELinux, sandboxes, and seccomp share one assumption: the kernel is honest. Twenty million lines of code run with all the rights, and one error in one driver
is enough to read any process. This chapter describes the answer of Android 13 and later: put a small secret program in its own virtual machine, whose memory the kernel of Android
cannot read. We see who creates these machines, how the small Android inside starts, how to write a program for it, and when a product has a good reason to do so.

::: {.history title="From the 2014 course"}
Virtualization did not exist in the course. It had one competitor to describe on this ground, the "secure world" of the ARM processors, which only the manufacturer of the SoC could program.
:::

## What isolates what {#sec-avf-why}

| Place for a secret | Protected from | Trusts | Who can add code |
|:-------------------------|:---------------------------|:---------------------------|:---------------------------|
| process of an application | other applications | kernel, `system_server`, root | everybody |
| [isolated process](#sec-security-isolated) | the rest of its own application | the same | everybody |
| [virtual machine]{.idx} | nothing outside: it protects *Android* from its program | the host completely | the platform |
| [protected virtual machine]{.idx key="virtual machine!protected (pVM)"} (pVM) | also the kernel of Android | hypervisor, firmware, bootloader | the platform; the payload is an APK |
| TEE ([chapter 51](#sec-keys-keystore)) | everything outside | its own kernel, and all its other programs | the manufacturer, often only the SoC vendor |
| StrongBox | also physical attacks | itself | nobody |

: Places for a secret {#tbl-avf-places}

A pVM protects the *confidentiality* and the *integrity* of the program, not its availability: Android decides when the machine runs, and can stop it at any time. A
payload must accept to die between two instructions.

Why not the TEE? It is one single domain, in which a bug of a video decoder puts the keys of the bank at risk; its memory is reserved at the boot; each vendor has another API.
The secure world remains necessary, because the hardware assumes that it exists. But new programs go elsewhere.

## pKVM: the kernel loses a right {#sec-avf-pkvm}

![pKVM on arm64. An arrow goes to the level that is asked for a service](figures/ch43-pkvm.pdf){#fig-avf-pkvm width=88%}

KVM exists in Linux since 2007, and makes virtual machines that the *host* controls completely. [pKVM]{.idx} (protected KVM) reverses the trust. The bootloader enters the
[GKI kernel](#ch-kernel) at the level EL2, the one of the hypervisors. The kernel installs a small part of itself there, then goes down to EL1, forever. From then on, the part at EL2, about ten
thousand lines [@aosp-avf-security], controls the second stage of the translation of addresses, *also for Android*:

- at the boot, all pages belong to the host;
- when a pVM starts, the host gives pages. The hypervisor removes them from the table of the host: an access causes a fault, whatever the privilege;
- the guest can share chosen pages again, for the buffers of virtio, or give them back;
- a device that does DMA could go around the processor. So each one must be behind an IOMMU that the hypervisor controls. This is the hard part for the SoC vendor, with a module of pKVM to write.

The hypervisor is in the same file as the kernel, and updated with it. The bootloader announces the result in three properties:

```console
[ro.boot.hypervisor.protected_vm.supported]: [0]
[ro.boot.hypervisor.version]: [cf-crosvm]
[ro.boot.hypervisor.vm.supported]: [1]
```

This is our virtual device: an x86 processor, thus ordinary virtual machines only, *for tests*. All the rest of this chapter runs on it, except the protection itself. pKVM exists only on arm64.

## Who creates a machine {#sec-avf-host}

All the host side is one updatable module, `com.android.virt`, the [Android Virtualization Framework]{.idx key="AVF"} (AVF).

| Program | Role |
|:----------------------------|:--------------------------------------------------------------------------|
| [`virtualizationservice`]{.idx} | one daemon: gives the numbers (CID) of the machines, keeps the permissions, the files of the virtual machines, asks for attestations |
| [`virtmgr`]{.idx} | one process *per client*, its child: prepares the disks, starts the monitor. A crash touches one application only |
| [`crosvm`]{.idx} | one process per machine, in Rust: the memory of the guest, and its virtio devices |
| `vm` | command for the tests |
| `early_virtmgr` | the same as `virtmgr` for the machines that start before `/data` |

: The host side of AVF {#tbl-avf-host}

The guest does not see a network. It talks through [vsock]{.idx}: a socket whose address is a CID (which machine) and a port. The Binder of [chapter 24](#ch-binder) also travels on it, as [RPC Binder]{.idx key="Binder!RPC, over vsock"}: the
same AIDL interfaces, without `/dev/binder`. In the machine, `microdroid_manager` itself plays the part of `servicemanager`, on a socket.

`vm-facts.sh` shows what runs on a device. The surprise is that a machine already runs:

```{.bash include="43-vm/vm-facts.sh" snippet="running"}
```

```console
crosvm_isolated pid 3567, 113 MB resident, u:r:priv_app_all_virtmgr_crosvm:s0:c512,c768
  memory of the guest: 111 MB
  client: u:r:priv_app:s0:c512,c768      com.android.appsearch.apk
```

AppSearch, the search index of the system, can keep its data in an [isolated storage service]{.idx}, a second index that lives in a virtual machine. It costs 113 MB of RAM, all the time.
Look for such decisions in your build: on a device with 2 GB they matter.

## Microdroid: an Android without Java {#sec-avf-microdroid}

A machine needs a system. [Microdroid]{.idx} is one: the kernel, `init`, Bionic, `apexd`, `logd`, SELinux with its own policy, and nothing else. No Zygote, no `system_server`, no HAL, no `servicemanager`.

```console
28356608 fs/microdroid.img
8626176 fs/microdroid_kernel
65536 fs/microdroid_vbmeta.img
1202668 microdroid_initrd_normal.img
```

These 38 MB are in the module of the host and are shared by all the machines. `virtmgr` adds two disks for each: the *payload*, made of the APK of the application with its signature tree and of the APEX modules
needed (the ones of the host), and the disk of the *instance*, where the machine keeps what is its own.

```{.seq caption="Start of an application payload" #fig-avf-start}
participants: Application, virtmgr, crosvm, pvmfw, init, microdroid_manager
Application -> virtmgr: createVm(config)
virtmgr: disks: Microdroid, payload, instance
virtmgr -> crosvm: fork, exec
crosvm -> pvmfw: first instruction (protected only)
pvmfw: verifies the kernel, computes the DICE secrets
pvmfw -> init: starts the kernel with a new secret
init -> microdroid_manager: service, after ueventd
microdroid_manager: verifies APK and APEX, compares with the instance
microdroid_manager -> init: apexd ready, configuration of the linker
microdroid_manager: microdroid_launcher: dlopen(payload), AVmPayload_main()
microdroid_manager --> Application: onPayloadReady()
```

`init.rc` of Microdroid is a good exercise after [chapter 19](#ch-initrc): 200 lines instead of thousands, and each one has a reason. For example, `ueventd` stops as soon as the disks are there, `/data` is a `tmpfs` of 128 MB mounted `noexec`, and
the policy of the payload contains `neverallow microdroid_payload self:vsock_socket connect`: the payload answers, it never calls.

The command `vm` starts an empty Microdroid:

```{.bash include="43-vm/microdroid.sh" snippet="empty"}
```

```console
37.60 37.65 found path .../EmptyPayloadApp.apk
37.60 37.67 instance.img path: /data/local/tmp/microdroid/GBKUljAdYbLAg0XrK/instance.img
37.60 37.73 Created debuggable VM from ".../EmptyPayloadApp.apk"!PayloadConfig(...)
37.60 37.74 [... crosvm::sys::linux] creating hypervisor: Kvm { device: Some("/dev/kvm") }
37.60 40.21 payload started
37.60 40.23 payload is ready
```

The first column is the uptime at the call, the second one that of the line. 2.6 seconds after the call, a complete system has verified its images, started `init`, `apexd`, and `microdroid_manager`,
and executes the payload: `init` begins 0.46 second after the kernel of the guest. Meanwhile, on the host:

```console
LABEL                          PID   PPID  RSS     ARGS
u:r:su_virtualizationmanager   4237  4233   12096  virtmgr_vm --rpc-server-fd 7 ...
u:r:su_virtmgr_crosvm          4259  4237  134824  crosvm_VmRunApp ... --disable-sandbox --cid 2049
```

The names of the domains depend on the client (`su`, here): a client cannot touch the machines of another. Note `--disable-sandbox`: on the device, SELinux confines `crosvm`; its own sandbox, one process per virtual
disk, is for the workstation.

## A program that keeps a secret from Android {#sec-avf-vault}

The example `43-vm` is a vault: it stores a code, answers "yes" or "no" to a try, and erases the code after three errors. As a normal service it would be useless, since root can read the file, or put
the counter back to zero. Let us move it into a machine. The payload is a library of the APK, `libopalvault.so`, compiled with the NDK, plus the functions of `libvm_payload.so`:

```{.cpp include="43-vm/jni/vault.cpp" snippet="api"}
```

```{.cpp include="43-vm/jni/vault.cpp" snippet="main"}
```

Nothing is special in this code. The order in the next function is the only point of attention: the counter goes to the disk *before* the answer, because the host may cut the
power when it has seen the answer, or rather when it has *not* seen a "yes" quickly enough.

```{.cpp include="43-vm/jni/vault.cpp" snippet="command"}
```

The application side uses `android.system.virtualmachine`, an API for the system:

```{.java include="43-vm/src/org/example/opal/vault/Main.java" snippet="work"}
```

`getOrCreate()` makes the files of the machine in the directory of the application; `run()` creates the process. The permission `MANAGE_VIRTUAL_MACHINE` has the levels `signature` and `development`: `pm grant` gives it
for our test. The vault is started twice:

```{.bash include="43-vm/microdroid.sh" snippet="vault"}
```

```console
 1409 ms  payload started
 1419 ms  payload ready
 1420 ms  info -> Linux 6.12.77-..., uid 6000, ..., new instance, secret c9b20da7
 1420 ms  try 1 -> empty
 1426 ms  put CODE-7391 -> stored
 1432 ms  try 1111 -> no, wrong tries: 1
 1646 ms  machine stopped, reason 3
        ... second start ...
 1181 ms  payload ready
 1182 ms  info -> Linux 6.12.77-..., uid 6000, ..., known instance, secret c9b20da7
 1188 ms  try 2222 -> no, wrong tries: 2
 1194 ms  try CODE-7391 -> yes
 1201 ms  try 1 -> no, wrong tries: 1
 1207 ms  try 2 -> no, wrong tries: 2
 1215 ms  try 3 -> no, erased
 1215 ms  try CODE-7391 -> empty
```

The start costs 1.2 to 1.4 seconds, a command with a write 6 to 8 ms, and one without less than one. The payload runs with the UID 6000, in the domain `microdroid_app` of the policy of the guest. The second machine has another process, another kernel, and the same secret. If the application deletes
the instance and creates it again, the first characters become `d2084689`: a new machine, with an empty disk.

Our first version did not start: *Address already in use*. Ports 2000 and 5000 of vsock belong to the platform (`IVirtualMachineService.aidl` for the first); choose another one.

### The view of the attacker {#sec-avf-outside}

Now, as root on the host, let us look for the code of the vault:

```{.bash include="43-vm/microdroid.sh" snippet="outside"}
```

```console
-rw------- 1 u0_a383 u0_a383 u:object_r:app_data_file:s0:c127,c257,...       766 config.xml
-rw------- 1 u0_a383 u0_a383 u:object_r:app_data_file:s0:c127,c257,...     24725 idsig
-rw------- 1 u0_a383 u0_a383 u:object_r:app_data_file:s0:c127,c257,...  10485760 instance.img
-rw------- 1 u0_a383 u0_a383 u:object_r:app_data_file:s0:c127,c257,...        64 instance_id
-rw------- 1 u0_a383 u0_a383 u:object_r:app_data_file:s0:c127,c257,...   4194304 storage.img
code in the files: 0
u:r:untrusted_app_all_virtmgr_crosvm:s0:c127,c257,c512,c768 u0_a383 125188
293888 KB: 5 times
640 KB: 0 times
384 KB: 0 times
```

The two lines contain the whole chapter. **In the files, nothing**: the disk is encrypted by the machine (`encryptedstore`, with `dm-crypt`), and the host stores bytes that it cannot read. **In the memory, five copies**: the
code itself, the buffers of vsock, the page cache of the guest. This machine is not *protected*; its memory is an ordinary `memfd` of `crosvm`, and root reads it with `dd`:

```{.bash include="43-vm/guest-memory.sh" snippet="memory"}
```

With pKVM, the same command would give an error: these pages no longer exist for the host. We could not make this last experiment, which needs an arm64 device.

## The identity of a machine {#sec-avf-dice}

![DICE: each stage measures the next one and derives its secret](figures/ch43-dice.pdf){#fig-avf-dice width=98%}

How does a machine have a secret, if Android gives it all its files? By [DICE]{.idx}. Each stage receives a secret, the [CDI]{.idx key="DICE!CDI"} (*compound device identifier*), measures the next stage, computes a new CDI from both, and
forgets its own. Any change in the code, the signer, or the debug mode gives another value: a modified payload obtains *a* secret, but not the one that opens the disk. In parallel, each stage signs a certificate for the next one.
That is the chain that [chapter 51](#sec-keys-rkp) used for the attestation of keys.

The secret that the payload asks for with `AVmPayload_getVmInstanceSecret()`, and the key of its encrypted storage, come from the last CDI and from a random *salt* of the instance.

Three consequences:

- **Updates.** A strict DICE would lose the data at each update of Microdroid. Since Android 15, a protected machine seals its secret in [Secretkeeper]{.idx}, a HAL implemented in the TEE, with a *policy*: "give it to
  the same signer, in the same mode, with a version equal or higher". A newer payload opens the data, an older one does not. The channel between the two is encrypted (AuthGraph), as Android transports the messages.
- **Rollback.** Android can give an old copy of the disk to a machine: in our vault, that restores the counter. `AVmPayload_writeRollbackProtectedSecret()`, 32 bytes in Secretkeeper, solves this. Our vault does not use it,
  and the device answers "Updatable VM is not supported": the only Secretkeeper that it has is called `nonsecure`.
- **Attestation.** `AVmPayload_requestAttestation(challenge)` returns a certificate that says to a server "this payload, in a protected machine, on a genuine device". A small machine, the [RKP VM]{.idx}, verifies the chain of the
  others, since a server should not learn the identity of the device.

## Who uses it {#sec-avf-uses}

| Use | Machine | Why |
|:----------------------------|:---------------------------|:---------------------------------------------------|
| [CompOS]{.idx} | Microdroid, for a few minutes | compiles the boot class path with `dex2oat` before the restart that [activates a module](#ch-apex), and signs the result: the boot does not have to compile again |
| RKP VM | bare metal in Rust, a few seconds | certificates for the other machines |
| Isolated storage | Microdroid, permanent | an index of private data (AppSearch) that the kernel cannot read |
| Trusty security VM | [Trusty]{.idx}, started before `/data` | KeyMint and Gatekeeper outside the TEE of the vendor, the same on each SoC |
| Terminal | Debian, *not protected* | a Linux distribution for the developer, on the phone or tablet |

: Uses of the virtual machines in AOSP {#tbl-avf-uses}

The fourth line shows the direction. An [early VM]{.idx key="virtual machine!early"} is declared in `/system_ext/etc/avf/early_vms*.xml` and started by `init`; an APEX of the vendor chooses between KeyMint in the TEE and KeyMint in the machine. The document `guest/trusty/docs/security_vm/README.md` explains how to port it.

The last one is a complete Linux distribution: the application downloads its image and gives it a network. It is enabled in the developer options.
On our device, the package `com.android.virtualization.terminal` is in the module. For a product, it is a way to run an existing Linux
application beside Android; [chapter 65](#ch-variants) compares it with containers.

## In a product {#sec-avf-product}

On an arm64 device, the work is mostly in the bootloader:

1. Enter the kernel at EL2, with the parameter `kvm-arm.mode=protected`, and give all the DMA devices an IOMMU driver for pKVM.
2. A partition `pvmfw`, verified by AVB, loaded in a region that is described in the device tree. With it, the bootloader gives the DICE chain that begins in the ROM.
3. The three properties `androidboot.hypervisor.*`.
4. In the product: `$(call inherit-product, packages/modules/Virtualization/build/apex/product_packages.mk)`. It adds the modules, the feature `android.software.virtualization_framework`, CompOS, and `PRODUCT_AVF_ENABLED`.
5. In the TEE: Secretkeeper, for data that survive the updates.
6. The VTS tests, and `MicrodroidTests#protectedVmHasValidDiceChain` for the chain.

Then the questions about the application:

- Is there a *secret* that root must not see, or only a program to keep in its place? For the second, a [daemon with a small SELinux domain](#ch-selinux) needs a few megabytes instead of a hundred.
- What does the machine give to the host? Encrypted frames, a "yes", a signature: good. The clear text for the screen: then Android sees it anyway.
- Everything that comes from the host is hostile: sizes, order of the messages, files, time. The payload is a server on the Internet.
- Who measures the memory and the time of start? 130 MB for our small vault, and more than one second, are the normal cost; `setMemoryBytes()` and a permanent machine move it, they do not remove it.
- `DEBUG_LEVEL_FULL` opens the console and `adb` in the machine. DICE includes this mode: a debug machine has other secrets, on purpose. Release with `DEBUG_LEVEL_NONE`.

::: exercises
1. In the [table of places](#tbl-avf-places), where would you put: the key of a TLS client, a model for face recognition that your company sells, the decoder of a paid film, the PIN of an alarm system? Justify each one by an attacker.
2. Read `build/microdroid/init.rc` in `packages/modules/Virtualization`. What are the differences of order with the `init.rc` of the host, and why is there no `class_start main`?
3. The vault counts the wrong tries on its encrypted disk. Describe the attack with an old copy of this disk, then the correction with `AVmPayload_writeRollbackProtectedSecret()`.
4. Add a command `sign TEXT` to the vault that returns an HMAC computed with the secret of the instance. What happens to the signatures if the application is updated? And with another signer?
5. On a virtual device, start the example with `-e hold 60` and kill `crosvm`. What does the callback of the application receive? What must a product do?
6. Two processes `virtmgr` run for two clients. Which attack does this stop, that one daemon for all would allow?
7. Measure the memory of the machine of AppSearch with `showmap` before and after a search. Who pays for it: which cgroup?
:::
