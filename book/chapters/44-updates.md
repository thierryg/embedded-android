# Updates: Slots, Snapshots, and Rollback {#ch-updates}

A device in the field must replace its operating system without a technician, without a cable, and
without a second chance. This chapter explains the mechanism that makes it safe: two *slots* for the
partitions, a snapshot instead of a second copy, a counter in the bootloader, a checkpoint on the user
data, and the exact moment after which there is no way back. The next chapter, [the workflow of an
OTA](#ch-ota), then follows one package through this machinery, command by command; the updates of the
modules (APEX) have [their own chapter](#ch-apex).

## What an update must guarantee {#sec-updates-needs}

| Guarantee | Mechanism of Android | If it is missing |
|:----------------------|:--------------------------------------------|:-------------------------------|
| The running system is never modified | slots; the updated partitions are only read | a power cut destroys the device |
| Everything changes together | one atomic write of the active slot | a new `system` with an old `vendor` |
| Only our builds are installed | signature of the payload, then Verified Boot | anyone can replace the system |
| Never an older build | date of the build, rollback index | old security holes come back |
| A version that fails is abandoned | counter of tries, checkpoint of `/data` | restart loop, or data of the wrong version |
| Damage is detected | hash of each operation, of each partition, dm-verity | errors that appear weeks later |

: What an update must guarantee {#tbl-updates-needs}

Not everything travels this way. A product is updated on four paths, with four different speeds, and
the first design decision is what goes where:

| Path | Unit | Restart | Rollback | For |
|:------------------|:--------------------|:---------|:---------------------|:------------------------------|
| Platform OTA | all partitions | yes | slot | kernel, HALs, framework |
| Module (APEX) | one module | yes | previous version kept | runtime, media, network stack |
| Application (APK) | one application | no | optional (RollbackManager) | your own applications |
| Configuration | files, flags | no | the server decides | behavior that changes often |

: The four paths of an update {#tbl-updates-paths}

The rule of experience: put what changes every week in an application, and keep the platform OTA for
the monthly security patches. An OTA restarts the device; an application does not.

## From recovery to slots {#sec-updates-history}

![Where the new version is written, in the three generations of updates](figures/ch44-space.pdf){#fig-updates-space width=100%}

**Recovery** (until Android 6). The device downloads the package to `/cache` or `/data`, writes a
command in the partition `misc`, and restarts into [recovery]{.idx key="recovery!non-A/B updates"}, a
second small system. Recovery modifies the only copy of `system`, block by block, while the user watches a
progress bar. A power cut is survivable,
because each step is recorded and can be repeated; a new version that does not start is not: nothing is
left of the old one. The documentation of AOSP calls this scheme deprecated since Android 15; the code
that generates its packages still exists, and [a section](#sec-ota-nonab) of the next chapter describes it.

**A/B** (Android 7). Each partition exists twice. The daemon
[`update_engine`]{.idx key="update_engine"} writes the unused *slot* while the user works; the restart
takes the time of a normal restart; the old slot stays intact. The price is flash: in the example of
the documentation, `super` grows from 4.5 to 9 GB [@aosp-virtual-ab].

**Virtual A/B** (Android 11, and mandatory for devices with the Google services). The two copies differ by a few percent after a monthly update: why store
both? Only the partitions that the bootloader reads (`boot`, `vendor_boot`, `vbmeta`...) keep two
copies. The big ones live once in `super`, and the new version is stored as a *difference*, a
[snapshot]{.idx key="Virtual A/B!snapshot"}, that is merged into the original after a successful start.

Its implementation changed with almost every version, which explains the many `ro.virtual_ab.*`
properties and the contradictory descriptions that you find:

| Version | Snapshot | Who reads it | Who merges |
|:--------|:------------------------------|:------------------------------|:--------------------|
| 11 | format of the kernel, not compressed | dm-snapshot | dm-snapshot |
| 12 | format of Android, compressed (gz) | `snapuserd` through dm-user | dm-snapshot, after translation |
| 13 | + XOR of similar blocks | `snapuserd` | `snapuserd` |
| this device | format v3, lz4, groups of 64 KB | `snapuserd` through ublk | `snapuserd`, io_uring |

: The evolution of Virtual A/B {#tbl-updates-vab}

ublk is the driver of the upstream kernel (6.0) for block devices served by a process. It replaces
dm-user, an addition of Android that is not in the upstream kernel. `snapuserd` still knows both, and
chooses when it starts.

::: {.history title="From the 2014 course"}
The course knew one mechanism, recovery, and compared it with what embedded Linux teams did at that
time: `rsync`, packages, or writing the flash under a running system. Everything that made these
methods fragile has been removed since: the running partitions cannot be written (dm-verity), the unit
of update is the image, not the file, and the partitions `recovery` and `cache` have disappeared.
:::

## Slots, and the memory of the bootloader {#sec-updates-slots}

A [slot]{.idx key="A/B!slot"} is a suffix, `_a` or `_b`, and four small values that the bootloader reads
before anything else: a priority, a number of tries left, a flag *successful*, and a flag *verity
corrupted*. The reference implementation stores them in 32 bytes of the partition `misc`; [chapter
11](#sec-boot-misc) decodes them. Android modifies them through the [boot control
HAL]{.idx key="HAL!boot control"} (`android.hardware.boot.IBootControl`), because each bootloader may
have its own place for them: `misc`, the GPT attributes of the partitions, or a register.

![The life of the slot that receives an update](figures/ch44-slots.pdf){#fig-updates-slots width=66%}

The figure shows the only five transitions. Three details deserve attention:

- **The target slot is made unbootable first**, before one byte is written. A slot that is half new
  can never be started, even by an error of the bootloader.
- **"Active" is not "successful".** The new slot has the highest priority, but a limited number of
  tries: 3 bits, therefore 7 at most. The bootloader decrements the counter *before* it starts the
  kernel. A kernel that hangs, a panic in `init`, a loop of `system_server` all end the same way.
- **Who says "successful"?** Not the user and not `update_engine`: `vold`, when it commits the user
  data ([below](#sec-updates-checkpoint)), after `sys.boot_completed`. If your definition of "works" is
  stricter (the modem registers, the measuring board answers), this is the place to add your test:
  [the section on fleets](#sec-updates-fleet) shows how.

The tool [`bootctl`]{.idx key="commands!bootctl"} calls the HAL. After an update that waits for its
restart, on the second device of this book:

```console
$ ./ota.sh state
running slot        _a
slot for next boot  _b
slot _a             bootable, successful
slot _b             bootable, not successful
merge status        none
Update state: unverified
Boot indicator: booting from source slot
```

### An experiment: a version that does not start

The script `examples/44-ota/whole-cycle.sh` installs an update, then destroys the image
`vendor_boot` of the new slot before the restart:

```{.bash include="44-ota/whole-cycle.sh" snippet="fallback"}
```

```console
ok   the package is installed
ok   the next start uses slot a
ok   damage the start image of slot a
ok   after the restart, the bootloader came back to slot b
running slot        _b
slot for next boot  _a
slot _a             unbootable, not successful
slot _b             bootable, successful
Boot indicator: booting from source slot
```

The bootloader found no valid header in `vendor_boot_a`, declared the slot unbootable, and started slot `b`, without any action of the user.
The line "slot for next boot" still says `_a`: the Boot Control HAL returns the last slot that somebody *asked* for, and the bootloader ignores it because it is unbootable. Read
these two lines together, and make your fleet report them: from the outside, this device simply did not update.

## Virtual A/B: one copy and a difference {#sec-updates-virtual}

The metadata of `super` (the table of logical partitions, [chapter 13](#ch-images)) exists in two
versions, one per slot. This is all that Virtual A/B needs to describe two systems on one copy. Here
are both tables after our small update of `system_dlkm`; the numbers are sectors of `super`:

```console
# lpdump --slot 0                               # lpdump --slot 1
   2048 ..  574280: product_a                      2048 ..  574280: product_b
                                                 574280 ..  575488: system_dlkm_b-cow
 575488 .. 2910512: system_a                     575488 .. 2910512: system_b
                                                2910512 .. 2917752: system_dlkm_b-cow
2922496 .. 3392688: system_ext_a                2922496 .. 3392688: system_ext_b
3393536 .. 3412256: system_dlkm_a               3393536 .. 3412256: system_dlkm_b
3416064 .. 3969440: vendor_a                    3416064 .. 3969440: vendor_b
```

`product_b` *is* `product_a`: the same sectors under another name. So is `system_dlkm_b`, although its
content changes. The difference is in a partition of a new kind, `system_dlkm_b-cow`, placed by
`libsnapshot` in the holes of `super`. When the holes are too small, the rest goes to a file in
`/data/gsi/ota`, which `init` can map before `/data` is mounted because the list of its extents is
copied to `/metadata`. This is why an update may answer *not enough space* on a full telephone: see
[the allocation](#sec-ota-space).

After the restart, a read goes down through this stack:

![Who answers a read of the new system before the merge](figures/ch44-read.pdf){#fig-updates-read width=62%}

After the update of `system`, the root file system itself is served by a process, [`snapuserd`]{.idx key="snapuserd"}.
It must run before `init` can mount `/system`, and `/system` contains it. The first stage of `init`
solves this with a copy in the ramdisk. But this copy was started before the SELinux policy existed,
in the domain of the kernel. The log of the first start shows the exchange:

```console
17:15:15.608  init     : Using generic ramdisk copy of snapuserd /system/bin/snapuserd_ramdisk
17:15:15.657  init     : using snapuserd in UBLK mode
17:15:15.660  snapuserd: Starting daemon for user-space snapshots.....
17:15:15.760  init     : Relaunched snapuserd with pid: 87
17:15:15.785  snapuserd: system_dlkm_b-init: Merged-ops: 0 Total-data-ops: 45 Unmerged-ops: 45
                         Copy-ops: 0 Zero-ops: 24 Replace-ops: 6 Xor-ops: 15
17:15:16.246  init     : Performing transition for snapuserd. 0
17:15:16.319  init     : Relaunched snapuserd with pid: 123
17:15:16.411  snapuserd: Replaced old ublk device with new one.
17:15:16.422  init     : Sent signal 9 to snapuserd process 87
17:15:16.434  snapuserd: system_dlkm_b: Partition verification success: system_dlkm
                         Block-device: /dev/block/dm-18 Size: 9318400 Duration : 76 ms
```

`init` loads the policy, starts a second daemon with the right domain, and swaps the devices under
the mounted file system. During this exchange, a read of a page of `/system` that is not in memory
would wait for ever, because the process that must answer is not there. This is why `init` first locks
with `mlock()` every page that it maps from `/system` (`system/core/init/snapuserd_transition.cpp`).

### The COW format

The snapshot is a file in a format of Android, *copy-on-write* or [COW]{.idx key="Virtual A/B!COW format"}
(`system/fs/fs_mgr/libsnapshot/include/libsnapshot/cow_format.h`):

```{.stack caption="A COW device, version 3" #fig-updates-cow}
Header [blue]: magic, version, block size | number of operations merged *2 | resume points
Scratch space, 2 MB [gray]: read-ahead area of the merge: makes copies safe against a power cut
Operations, 16 bytes each [green]: COPY | REPLACE | ZERO | XOR | sequence of the merge
Data [yellow]: compressed blocks: lz4, zstd, gz, or none *2
```

| Operation | Meaning for one block of the new version | Data |
|:----------|:-------------------------------------------------------|:-----------------------------|
| COPY | another block of the old version | none |
| REPLACE | new content | compressed, up to 256 KB at once |
| ZERO | zeros | none |
| XOR | an old block (at any byte offset) XOR this data | compresses very well |
| SEQUENCE | the order in which the merge must work | list of block numbers |

: Operations of the COW format {#tbl-updates-cow}

A block without any operation is unchanged. Version 3 of the format, the default for products launched
with API level 35, puts all the operations in one array of fixed size at the beginning, which is why
the generator must announce the number of operations in advance; version 2 spread them between the data.

[XOR]{.idx key="Virtual A/B!XOR"} deserves a word. When a binary changes, its blocks move by a few
bytes and some addresses change. A block compared with the *old bytes it came from*, wherever they
were, gives mostly zeros. Our example has 15 such blocks. The format stores the result of XOR, not a
real binary patch: reading must stay fast, since every page fault of the first start goes through it.

## The merge {#sec-updates-merge}

The snapshot costs time at each read and space in `super` or `/data`. After a successful start, the
blocks of the snapshot are written over the old ones: the [merge]{.idx key="Virtual A/B!merge"}. The
old version disappears. Measured on the second device, for our update of one 9 MB partition:

```{.gantt caption="First start after an update, seconds since the start of the kernel" end="34" step="2" #fig-updates-first}
start of Android: 0-26.2
snapuserd: 2.5-31.4
/data, checkpoint: 6.5-26.3
merge and clean-up: 28.1-31.5c
```

1. At 26.2 s, `sys.boot_completed`: `vold` commits `/data` and marks the slot successful.
2. `update_engine` starts its action [`CleanupPreviousUpdateAction`]{.idx key="update_engine!CleanupPreviousUpdateAction"}
   at every start of the device. It waits for the successful slot, then, if you ask for it, for
   `ro.virtual_ab.merge_delay_seconds` more seconds (600 at most).
3. It writes *merging* in `/metadata/ota/state` and in `misc`, and asks `snapuserd` to start.
4. When all blocks are in place, the dm-verity device is attached directly to the partition, the
   daemon stops, and the COW areas are freed.
5. The old slot is marked **unbootable**: its partitions now contain the new version.

The merge of the complete package of the build, in which every block is new, writes 1.65 GB. It lasted 21 seconds, from second 13
to second 34 of the first start, while the user already had the home screen; `snapuserd` used between a quarter and two thirds of one processor, and 15 to 57 MB of memory.
On the flash of a real device, count minutes.


Three properties make this safe:

- **A power cut is harmless.** Each group of operations is recorded in the header of the COW before the
  next one begins. An interrupted merge continues at the next start, and until it ends the snapshot
  answers correctly for the blocks already merged and for the others.
- **Order matters.** If block 7 is a copy of block 9, and block 9 also changes, 7 must be written
  first. The generator computed this order when it made the package: this is the *sequence*
  operation. Cycles between copies are broken by storing one of the blocks as data.
- **`misc` protects against you.** The state *merging* is in `misc`, where the bootloader and fastbootd
  read it. While it lasts, `fastboot set_active` is refused, and so is flashing or erasing `userdata`,
  `metadata`, and `misc`, which contain the rest of the work. `fastboot snapshot-update merge` finishes the merge first.
  `fastboot snapshot-update cancel` declares it cancelled: after that, only a complete flashing gives
  a working system.

The point of no return is therefore the *beginning* of the merge, about two seconds after the end of
the first start. A fault that appears after an hour (a leak, a crash of the modem) can no longer be solved by the old
slot. The delay property buys at most ten minutes; for more, you need a new package.

## User data: the checkpoint {#sec-updates-checkpoint}

Two slots protect the system. They do not protect `/data`, which both versions share. A new version
upgrades databases on its first start; if it then fails, the old version finds formats that it does
not know. The [checkpoint]{.idx key="storage!checkpoint"} of `/data` (Android 10) solves this: nothing
that the new version writes is final until it has started completely.

```{.seq caption="The first start with a checkpoint" #fig-updates-checkpoint}
participants: Bootloader, init, vold, f2fs, update_engine
Bootloader -> init: slot _b, not successful
init -> vold: vdc checkpoint needsCheckpoint
vold --> init: yes: the slot is not successful
init -> f2fs: mount /data with checkpoint=disable
f2fs: writes go to free blocks, no block is reused
== the framework starts and upgrades its databases ==
init: system_server ends the start, calls commitChanges()
vold -> Bootloader: boot control HAL: markBootSuccessful()
vold -> f2fs: remount with checkpoint=enable
update_engine: the slot is successful: begins the merge
```

f2fs writes changed blocks to new places, and regularly stores a consistent state, its own *checkpoint*. The option `checkpoint=disable` stops this: a restart before the commit returns to the
last stored state, the one before the update. On the device:

```console
init   : Calling: /system/bin/vdc checkpoint needsCheckpoint
F2FS-fs: f2fs_disable_checkpoint: run f2fs_gc() to migrate blocks
F2FS-fs: Start checkpoint disabled!
...
Checkpoint: cp_commitChanges called
F2FS-fs: f2fs_enable_checkpoint() finishes, writeback:22, sync:22
init   : processing action (vold.checkpoint_committed=1)
```

On another file system, the flag `checkpoint=block` uses `dm-bow`, a device-mapper target of Android
that saves the old blocks in the free space.

Consequences for a product:

- **Space.** Nothing is reused during the first start. When less than 100 MB remain
  (`ro.sys.cp_min_free_bytes`), `vold` commits early: the start goes on without its
  protection. With `ro.sys.cp_commit_on_full=false` it restarts the device instead, with the reason
  `checkpoint,low_space`, and the update fails. The post-install program `checkpoint_gc` prepares room before the
  restart.
- **Keys.** KeyMint binds keys to the version of the system, and a new version must upgrade them, which an old
  version cannot undo. During a checkpoint, `vold` writes an upgraded storage key next to the old
  one, and replaces the old one only at the commit.
- **Your files outside `/data`** are not protected: a calibration partition, `persist`, a
  microcontroller. Do not migrate them on the first start. Wait for the property
  `vold.checkpoint_committed=1`, or for `sys.boot_completed`.

## `update_engine` on one page {#sec-updates-engine}

| Actor | Where | Role |
|:----------------------|:----------------------|:------------------------------------------------|
| Updater application | privileged application | when, from where, on which network, tells the user |
| `update_engine` | daemon, root | downloads, verifies, writes, changes the slot |
| `libsnapshot` | library | tables of `super`, COW devices, state in `/metadata/ota` |
| `snapuserd` | ramdisk, then daemon | reads and merges the snapshots |
| Boot control HAL | vendor service | slots, state of the merge in `misc` |
| `update_verifier` | one-shot program | read the updated blocks once; `snapuserd` does it now |
| `otapreopt_script` | post-install program | compiles the applications for the new system |
| `vold` | daemon | checkpoint of `/data`, marks the slot successful |
| Recovery | ramdisk | the same package by cable or SD card; wipes `/data` |

: The actors of an update {#tbl-updates-actors}

The updater does not have the right to write a partition; `update_engine` does not know what a version
is, or when the user sleeps. [Chapter 39](#ch-system-apps) contains a complete updater, and [the next
chapter](#sec-ota-install) follows `update_engine` action by action.

## Rollback, and why it is limited {#sec-updates-rollback}

"Rollback" means four things. They have different owners and different limits:

| Kind | Trigger | Limit |
|:------------------------------|:---------------------------|:----------------------------------|
| Automatic, during the start | tries exhausted | until the slot is successful |
| Requested (`cancel`, `snapshotctl revert-snapshots`) | updater, `fastboot` | until the restart, or the merge |
| Installation of an older build | a package made with `--downgrade` | wipes `/data` |
| Module or application | RollbackManager | [the chapter on APEX](#sec-apex-rollback) |

: Four kinds of rollback {#tbl-updates-rollback}

Against them stands *anti-rollback*, which protects the user from an attacker who installs an old,
correctly signed version in order to use one of its holes. Four locks, from the network to the silicon:

1. `update_engine` refuses a payload whose `max_timestamp` is older than the running build:
   `kPayloadTimestampError (51)`; recovery does the same with `post-timestamp`.
2. Recovery refuses a security patch level (SPL) lower than the current one.
3. [KeyMint](#ch-keys) binds each key to the version and to the SPL: an older system cannot use the keys
   of the user, and therefore not decrypt the data. This is why a downgrade always wipes.
4. Verified Boot compares the *rollback index* of `vbmeta` with a counter in tamper-evident storage
   ([chapter 51](#ch-keys)). The bootloader raises the counter only when the slot is successful;
   otherwise the return to the old slot would be impossible.

Raise the rollback index only for a real security reason. Once a device has accepted the new index, no factory image with a
lower one starts any more, also not the one of your own repair center.

## Three ways to install a build {#sec-updates-compare}

| | Flashing | Full OTA | Incremental OTA |
|:--------------------|:-----------------------|:----------------------|:-----------------------------|
| Installs over | anything | any older build | exactly one build |
| Bootloader | unlocked (or signed tool) | locked | locked |
| Size, whole system | 2.2 GB of images | 1,191,034,223 bytes | 129,002 bytes (one file changed) |
| Size, `system_dlkm` | 9,584,640 bytes | 7,515,590 bytes | 36,115 bytes |
| User data | usually erased | kept | kept |
| Interruption | start again | resumes | resumes |
| Creates | nothing to create | minutes, once per build | minutes, once per pair of builds |
| Use | factory, laboratory, repair | fallback, old devices | the monthly update |

: Flashing, full, and incremental, with the sizes of the build of this book {#tbl-updates-three}

The incremental of the table is an ideal case, one text file added to one partition. [A
section](#sec-ota-sizes) of the next chapter gives sizes between real releases of a kernel: 16 to 82%
of the full package, depending on the age and on the compression.

### Other systems

Embedded Linux has good tools for the same problem, and a product that chooses Linux instead of Android
([chapter 67](#ch-choosing)) will meet them:

| | Android | RAUC | SWUpdate | Mender | OSTree |
|:-------------|:--------------|:---------------|:---------------|:---------------|:---------------|
| Unit | partition | partition (slot) or file | image, file, script | partition or module | tree of files |
| Two versions by | slots, snapshots | slots | slots, or a rescue system | slots | hard links in one file system |
| Bootloader | HAL | GRUB, Barebox, U-Boot, EFI | GRUB, U-Boot, EFI Boot Guard | GRUB, U-Boot | an entry per version |
| Smaller download | incremental package per pair of builds | adaptive (block hash index), casync | delta handler (zchunk) | binary delta (commercial) | only missing objects, static deltas |
| Server | yours | any HTTP server, hawkBit | own, hawkBit, any HTTP | Mender server | any HTTP server |
| Data rollback | f2fs checkpoint | hooks | scripts | scripts | `/var` is not touched |

: Android and the update systems of embedded Linux [@rauc-doc; @swupdate-doc; @mender-doc; @ostree-doc] {#tbl-updates-others}

Two differences are fundamental. Android computes a difference for a *pair* of builds on the server;
RAUC and OSTree let the device find out which blocks or objects it lacks, so that one published file
serves every old version. That costs more download but no combinatorics: a good choice for a fleet
with many versions in the field. In the other direction, only Android protects user data from a failed
migration, and only Android stores a single copy of the system.

## Decisions for a fleet {#sec-updates-fleet}

The mechanism is given. These decisions are yours, and they are difficult to change after the first
thousand devices:

1. **Who may say "it works"?** AOSP has no hook for the test of a product, but the checkpoint gives
   a simple way: a service of your `init.rc` that runs the test while the framework starts and, when it fails, calls
   `vdc checkpoint abortChanges MESSAGE 1`. The device restarts, `/data` goes back to its state before the update,
   and the slot loses one try. Keep the test short and independent of the network: a failure of your server must
   not roll back a fleet.
2. **What happens to a device that was off for two years?** Either full packages remain on the server,
   or a chain of incrementals. A certificate that expired is a common trap: the package
   verification of Android ignores the dates of `otacerts.zip`, but TLS does not, and the clock of the device
   may be wrong.
3. **How do you stop?** A campaign needs a switch that acts in minutes. The device should ask "is
   there something for me?", and the server should be able to answer "no" to everybody.
4. **What do you measure?** At least: version, result code of `update_engine`, number of tries,
   duration, and the version one day later. The devices that never answer again are the ones that matter.
5. **Which key signs?** One key for the packages, another one for Verified Boot, a plan for the
   loss of each. [Chapter 51](#sec-keys-release) covers both.
6. **How big is `super`?** With Virtual A/B, it needs one copy of the images, plus the growth of the
   system during the life of the product, plus some space for snapshots. The example of the documentation
   reserves 700 MB for 3.8 GB of images. No update can change it later.

::: exercises
1. Run `./ota-audit.sh device` in `examples/44-ota`. Which items are missing or produce a warning, and are
   they problems of the device or of the product?
2. Install the incremental package on the second device with `whole-cycle.sh`. Print `lpdump --slot 0`
   and `lpdump --slot 1` before the restart. Where is the COW partition, and why there?
3. After the restart, `bootctl is-slot-bootable 0` answers no. At which moment did it change? What
   would `fastboot set_active a` do now?
4. A colleague proposes to call `markBootSuccessful()` at the beginning of the start "to be safe". What
   exactly becomes unsafe?
5. Your product stores the calibration of a sensor in a partition of its own, and version 2 changes its format.
   Write the sequence of events in which this makes a device useless, then the correct design.
6. In the table of `super`, `system_b` of a full A/B device from 2017 and of this device have the same
   name. What does the device need, in each case, to install a version of `system` that is 200 MB bigger?
7. Why does the bootloader decrement the number of tries before it starts the kernel, and not when the
   start fails?
:::
