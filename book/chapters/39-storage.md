# Storage {#ch-storage}

A program calls `open()` on `/sdcard/Download/report.pdf`. No partition is mounted there, the mode bits of the file do not decide, and two programs that list the same directory see different files. This chapter explains what stands behind the paths of Android: the directories that a program can use, the daemon `vold` that mounts and encrypts, the file system in user space that applies the rules of the shared storage, and its cost. It then shows the removable disks, with a virtual SD card that you can create, format and adopt from the shell. The flash chips and the file systems themselves are in [chapter 59](#ch-flash).

## Which directory for which data {#sec-storage-where}

All the data that change are in one partition, [`/data`]{.idx key="/data"}. A second one, `/metadata`, holds a few megabytes that are needed before `/data` can be read: the keys that encrypt it, and the state of an update.

| Path seen by the program | Who can use it | Removed with the application |
|---|---|---|
| `/data/data/PACKAGE` (alias of `/data/user/0/PACKAGE`) | the application only | yes |
| `/data/user_de/0/PACKAGE` | the application, before the user unlocks the device | yes |
| `/sdcard/Android/data/PACKAGE` | the application, `adb`, and a PC through MTP | yes |
| `/sdcard/Download`, `Pictures`, ... | everybody, by the rules of `MediaProvider` | no |
| `/data/misc/NAME`, `/data/system` | the daemon or the service that owns it | |
| `/data/vendor/NAME` | the vendor's daemons and HALs | |
| `/data/local/tmp` | the shell, for tests | |

: The places for data {#tbl-storage-places}

Two of these lines are often confused. The first is the *internal* storage of an application, the right place for almost everything: private, quick, encrypted with the key of the user. The third is the *external* storage. The name is historical: on the first phones it was an SD card. Today both are directories of the same partition, on the same chip:

```
# df -h
/dev/block/dm-17                   7.9G 395M  7.6G   5% /data
/dev/fuse                          7.9G 395M  7.6G   5% /mnt/user/0/emulated
/dev/block/vold/public:253,33      1.9G  84K  1.9G   1% /mnt/media_rw/XXXX-XXXX
```

The second line is what [`/sdcard`]{.idx key="/sdcard"} finally points to. It shows the size of `/data`, because its files are in `/data/media/0`. The third line is a real card.

A daemon of a product takes the fifth or the sixth line. The directory is created by `init` with `mkdir` in the `.rc` file, in the phase `post-fs-data` ([chapter 19](#ch-initrc)). With few exceptions, a system daemon has no access to `/data/vendor`, and a vendor process has none to the rest of `/data`: this separation allows the system partition to be replaced alone.

The encryption has two consequences here; [chapter 51](#ch-keys) has the details. Each directory has a key, and names and contents are unreadable without it. The keys of the *credential encrypted* directories (`/data/user/0`) exist only after the user has typed the PIN for the first time after the start; those of the *device encrypted* directories (`/data/user_de/0`) exist from the start. An alarm clock, or a service that must run after a power cut without anybody in front of the device, has to keep its data in the second. The files of the shared storage are of the first kind: before the first unlocking, there is no `/sdcard`.

### Data that survive a factory reset {#sec-storage-persist}

A factory reset formats `/data` and `/metadata`, and `/cache` when it exists (`bootable/recovery/install/wipe_data.cpp`). The calibration of a sensor, the serial number of a radio module, or the identity of a device for its server must not disappear with them. Two places exist:

- A small partition of the vendor, by convention [`persist`]{.idx key="partitions!persist"}, mounted on `/mnt/vendor/persist` by a line of the fstab. The platform policy gives the type `mnt_vendor_file` to all that is under `/mnt/vendor`; define a type for your directory, and mount the partition read only if the factory alone writes it. It belongs to the vendor: a system daemon reads it through a HAL.
- The partition [`frp`]{.idx key="partitions!frp"} (*factory reset protection*), one megabyte on our device, for the service `persistent_data_block`. It remembers the account of the owner, so that a stolen device cannot be used after a reset. Do not put your data there.

Such a partition is written rarely, and never during an update. If your product stores in it something that grows, it is the wrong place.

## vold, the volume daemon {#sec-storage-vold}

[`vold`]{.idx key="vold"} (`system/vold`) is one of the first daemons that `init` starts, because `/data` cannot be mounted without it. It has four tasks: the encryption keys, the user data [checkpoint]{.idx key="storage!checkpoint"} of the updates ([chapter 53](#ch-updates)), the volumes, and the maintenance of the file system. It runs as `root`, serves the interface `IVold`, and has one client, [`StorageManagerService`]{.idx key="StorageManagerService"} in `system_server`. The command `vdc` speaks to it from the `.rc` files, and `sm` speaks to the service from the shell.

Its model has two notions. A *disk* is a device that the kernel announced and that the fstab of the vendor marks with `voldmanaged`. A *volume* is what a user can mount:

```
$ grep voldmanaged /vendor/etc/fstab.cf.f2fs.hctr2
/devices/*/block/vdc auto auto defaults voldmanaged=sdcard1:auto,encryptable=userdata
$ sm list-disks
disk:253,32
$ sm list-volumes all
private mounted null
emulated;0 mounted null
public:253,33 mounted XXXX-XXXX
```

- `private` is `/data`.
- `emulated;0` is the shared storage of the user 0. Each user has one.
- `public:253,33` is a partition of a removable disk. The numbers are those of the block device, and the last column is the identifier of the file system.

On a board with a USB host connector, one line of the fstab makes USB drives work, with the path of the controller in `/sys` [@storage-config-doc]:

```{.default}
/devices/*/xhci-hcd.0.auto/usb* auto auto defaults voldmanaged=usb:auto
```

If nothing happens when you connect a drive, look first at this path: `vold` prints nothing about a disk that no line describes.

```{.seq caption="A card is inserted" #fig-storage-insert}
participants: Kernel, vold, StorageManager, MediaProvider, App
Kernel -> vold: uevent, block device added
vold: sgdisk reads the partitions
vold -> StorageManager: onVolumeCreated(public)
StorageManager -> vold: mount()
vold: blkid, fsck, mount /mnt/media_rw/ID
vold: mounts FUSE on /mnt/user/0/ID
vold --> StorageManager: file descriptor of /dev/fuse
StorageManager -> MediaProvider: onStartSession(descriptor)
MediaProvider: scans the volume
StorageManager -> App: broadcast, MEDIA_MOUNTED
```

All the work with the disks is done by ordinary programs that `vold` starts, in a restricted SELinux domain for the checks of untrusted disks: `sgdisk`, `blkid`, `fsck_msdos` or `fsck.exfat`, `newfs_msdos`. Their command lines and results are in the log:

```
$ adb logcat -s vold
vold    : /system/bin/blkid
vold    :     -c /dev/null -s TYPE -s UUID -s LABEL /dev/block/vold/public:253,33
vold    : /system/bin/fsck_msdos
vold    :     -p -f -y /dev/block/vold/public:253,33
vold    : Filesystem check completed OK
vold    : Mounting public fuse volume
```

Android reads FAT32 and exFAT, and formats in exFAT above 32 GB. It does not read NTFS or ext4 on a removable disk: an ext4 disk contains user and group numbers that have no meaning on another device.

## The shared storage: FUSE and MediaProvider {#sec-storage-fuse}

![The ways to a file](figures/ch39-paths.pdf){#fig-storage-paths width=84%}

[*FUSE*]{.idx key="FUSE"} is a file system whose operations are executed by a process. On Android this process is [`MediaProvider`]{.idx key="MediaProvider!storage"}, an updatable module, with the class `FuseDaemon` in C++ (`packages/providers/MediaProvider/jni`). It receives each `open`, `create` or `readdir` with the UID of the caller, decides, and executes the operation on the true file.

Every process has the same path, but not the same mounts. The zygote prepares them before it changes the identity of the new process ([chapter 29](#ch-zygote)). In the user interface process, and in the one of `MediaProvider`:

```
# grep " /storage" /proc/$(pidof com.android.systemui)/mountinfo
... 0:90 / /storage/emulated ... - fuse /dev/fuse
# grep " /storage" /proc/$(pidof com.android.providers.media.module)/mountinfo
... 254:17 /media /storage/emulated ... - f2fs /dev/block/dm-17
```

`MediaProvider` sees the file system below: a FUSE daemon that opened its own files through FUSE would wait for itself for ever.

### Scoped storage {#sec-storage-scoped}

What does it decide? Until Android 9, one permission opened all the files of all the applications. Since Android 10, and without exception for the applications that target Android 11, the rules are those of [*scoped storage*]{.idx key="scoped storage"} [@storage-scoped-doc]. The example `39-scoped-storage` takes the UID of an application without permissions, and tries:

```{.bash include="39-scoped-storage/scoped.sh" snippet="try"}
```

```
# scoped.sh
ls /sdcard/Download                          ok, no output
cat /sdcard/Download/report.pdf              ...: Permission denied
echo mine > /sdcard/Download/mine.txt        ok, no output
ls /sdcard/Download                          mine.txt
cat /sdcard/Download/mine.txt                mine
echo x > /sdcard/top.txt                     ...: Operation not permitted
echo x > /sdcard/Pictures/a.txt              ...: Operation not permitted
ls /sdcard/Android/data/org.example.other    ...: No such file or directory
```

The file `report.pdf` exists, but the list does not show it. To create needs no permission; the application is then the *owner* of the file, and reads it. The owner is not in the file system. It is a column of the database of `MediaProvider`:

```
# sqlite3 /data/data/com.android.providers.media.module/databases/external.db \
    "select _id,_data,owner_package_name from files where _data like '%/Download/%'"
1256|/storage/emulated/0/Download/shell.txt|com.android.shell
```

An application that needs the files of the others has four ways: the photo picker, where the user chooses and no permission is asked; the system file dialog (`ACTION_OPEN_DOCUMENT`), which works for all types and all volumes; the permissions by type of media (`READ_MEDIA_IMAGES` and others); and, for a file manager or a backup program, [`MANAGE_EXTERNAL_STORAGE`]{.idx key="permissions!MANAGE\_EXTERNAL\_STORAGE"}, that the user grants in a special screen. A system application of a product can have the last one granted in advance.

Two errors are frequent when an old program is moved to a new Android. The program receives `EPERM` although the mode bits say `rw`: the target SDK has changed, and with it the rules. Or a native daemon looks for `/sdcard` and finds nothing: a daemon has neither the mounts nor an owner. It must use its directory in `/data/misc` or `/data/vendor`, and give the result to an application, that publishes it with `MediaStore`.

### What it costs, and how the cost was reduced {#sec-storage-cost}

A request that crosses FUSE wakes a process, and comes back. The example `39-fuse-cost` measures it, on three directories of the same partition:

```
$ fusecost /sdcard/Download /sdcard/Android/data/com.android.shell/files /data/local/tmp
---- MB/s ---- ------------ us per file ------------
 write   read   create   list   stat   open   delete
   109   2377  16514.3  109.9    6.2  480.0  11653.8  /sdcard/Download
   291   2502     69.1    0.9   31.1   25.5     54.0  /sdcard/Android/data/.../files
   243   2959     12.0    0.3    1.2    1.8      9.1  /data/local/tmp
```

The host was busy with other devices during this run; alone, the first value of the creation column falls to 8 ms. The ratios remain. Three observations explain the design:

- **The rates are the same.** At the opening, the daemon gives the descriptor of the true file to the kernel. The reads and writes then go directly to f2fs, without waking anybody. This is [*FUSE passthrough*]{.idx key="FUSE!passthrough"}. A file from which `MediaProvider` must hide something (the GPS position in the metadata of a photo) does not have it.
- **The creation is several hundred times slower** in `Download`, because it adds a row to a database, with its own transaction. A program that extracts an archive of 10,000 files there needs between one and three minutes. In its internal directory it needs less than one second. One big file has no such problem.
- **`Android/data` is in between.** The daemon applies no rule to the directory of the calling application. A [BPF program]{.idx key="eBPF!FUSE"}, `prog_fuseMedia_fuse_media`, tells the kernel to send the requests to the lower file system (*FUSE-BPF*, a feature of the Android kernels).

Two files say what your kernel supports. An old vendor kernel under a new system has neither:

```
$ cat /sys/fs/fuse/features/fuse_passthrough /sys/fs/fuse/features/fuse_bpf
supported
supported
```

::: {.history title="From the 2014 course"}
The slide on `vold` has three lines: it mounts volumes, automatically, and formats them. In the versions of that time, the list of the volumes was in the resource `storage_list.xml`, and `/sdcard` was already a FUSE file system, served by a small daemon named `sdcard` that only invented the owners and the modes. A kernel module, `sdcardfs`, then replaced the daemon for speed. Android 11 abandoned it, because the rules had become too complex for the kernel. FUSE came back, and the later versions work to pay its price.
:::

## Removable disks, tried without hardware {#sec-storage-disks}

`vold` has a [virtual disk]{.idx key="commands!sm"} for tests: a file of 512 MB in `/data/misc/vold`, behind a loop device. All that follows works on any `userdebug` device.

::: {.note title="A command that disturbs"}
`sm set-virtual-disk` resets `vold`: it unmounts the shared storage of all users for a fraction of a second, and mounts it again. A process with an open file there can be killed. Do not run it during another test.
:::

```
$ sm set-virtual-disk true
$ sm list-disks
disk:7,600
disk:253,32
$ sm partition disk:7,600 public
$ sm list-volumes public
public:7,601 mounted XXXX-XXXX
public:253,33 mounted XXXX-XXXX
$ sm unmount public:7,601
$ sm set-virtual-disk false
```

A *public* volume is a disk for exchange. It is in FAT, any PC reads it, and nothing is encrypted. Applications see it under `/storage/XXXX-XXXX`, with the same rules as the shared storage. The name of a volume changes: a program has to ask `StorageManager.getStorageVolumes()`, never to build the path.

The second kind is [*adoptable storage*]{.idx key="adoptable storage"} [@storage-adoptable-doc]. The disk becomes a part of this device:

```
$ sm partition disk:7,600 private
$ sm list-volumes private
private mounted null
private:7,602 mounted d38f39d6-aff9-4718-a6a9-33ffd79aa600
# grep expand /proc/mounts
/dev/block/dm-18 /mnt/expand/d38f39d6-aff9-4718-a6a9-33ffd79aa600 f2fs rw,dirsync,...
# ls /mnt/expand/d38f39d6-aff9-4718-a6a9-33ffd79aa600
app  local  media  misc_ce  misc_de  user  user_de
# dmctl table private:7,602
0-1013720: default-key, aes-xts-plain64 - 0 7:602 0 3 allow_discards sector_size:4096 ...
```

`vold` has created two partitions, a small one for the metadata and one for the data, with a random key that stays in `/data/misc/vold` of this device. The second is formatted in f2fs over an encrypted device mapper table, and has the same tree as `/data`. Applications can move to it:

```
$ pm move-package org.example.ethconf d38f39d6-aff9-4718-a6a9-33ffd79aa600
Success
$ pm path org.example.ethconf
package:/mnt/expand/d38f39d6-aff9-4718-a6a9-33ffd79aa600/app/.../base.apk
$ pm move-package org.example.ethconf internal
```

Removed from the device, the card is unreadable everywhere, and the applications on it are missing until it comes back. The order `sm forget UUID` destroys the key. Unmount the volume (`sm unmount`) before you disable the virtual disk: in our first test we did not, and four mounts below `/data_mirror` kept the deleted disk busy. Is it useful for a product? For a device with 8 GB of soldered memory and an industrial card that nobody removes, yes. Think about the endurance: cards for cameras fail quickly under small random writes. The option `encryptable=userdata` of the fstab allows it for a slot; leave it out for a connector where users put their own cards.

## Space {#sec-storage-space}

A full `/data` is a serious failure: databases cannot write, applications crash one after the other, and sometimes the device does not start any more. Several mechanisms prevent it.

[**Quotas.**]{.idx key="quota"} Who uses how much? A walk through the directories would take minutes. The file system counts for us: f2fs and ext4 keep a counter for each UID, and for each *project*, a number written in the inode and inherited from the directory (options `usrquota,grpquota,prjquota` of the mount). `installd` reads the counters, and the settings screen shows them at once. The project separates what has the same UID: on the shared storage, all the files belong to `MediaProvider`.

```
# lsattr -pd /data/media/0/Download
 1000 ---------E-I----FN-- /data/media/0/Download
```

1000 is the default project of the shared storage; sounds, videos and pictures have 1001 to 1003, and each application has its own numbers for its data and its cache (`android_projectid_config.h`). The letters say that the directory is encrypted (`E`), indexed (`I`), insensitive to case (`F`), and that its project is inherited by new files.

**The alert.** [`DeviceStorageMonitorService`]{.idx key="DeviceStorageMonitorService"} compares the free space with two limits:

```
$ dumpsys devicestoragemonitor
Known volumes:
  Default:
    level=NORMAL lastUsableBytes=8032690176
    lowBytes=429391872 fullBytes=1048576
```

*Low* is 5% of the partition, 500 MB at most. The service then deletes the caches of the applications, and warns the user. The installer keeps this margin: it refuses a package that would use it. At *full* (1 MB) a second alert is sent, and nearly every write of the applications fails. `cmd devicestoragemonitor force-low -f` simulates the alert, with its broadcast, and `reset -f` ends it.

**The reserve.** f2fs keeps some space that only `root` may use: `reserve_root=32768` blocks of 4 KB, 128 MB, in the mount options (`reservedsize=128M` in the fstab). The system can always start and delete files.

**The logs of your product.** A daemon that writes 1 KB per second writes 86 MB per day. Limit every log by its size, not by its age; `logd` and the *tombstones* do it. A cache belongs in `getCacheDir()`, that the system may empty, with a limit by `StorageManager.getCacheQuotaBytes()`.

## Performance and maintenance {#sec-storage-perf}

The options of `/data` in the fstab are a starting point for your measurements. These are the interesting ones of our device:

| Option of f2fs | Effect |
|---|---|
| `fsync_mode=posix` | `fsync()` writes the data and the nodes; `nobarrier` is faster and dangerous without a battery |
| `checkpoint_merge` | concurrent checkpoints are written once: shorter pauses under load |
| `discard`, `discard_unit=block` | tells the chip which blocks are free |
| `background_gc=on` | cleans the segments when the storage is idle |
| `compress_algorithm=lz4`, `compress_mode=fs` | compresses the files that ask for it |
| `inlinecrypt` | gives the encryption to the storage controller, if it can do it |

: f2fs options {#tbl-storage-f2fs}

f2fs never writes in place. The space of an old version of a file must be collected later, and a write that finds no clean segment waits for this work: this is a frequent reason of a tablet that is quick when new and slow after two years. Android does it in advance. The job `MountServiceIdler` runs at three in the morning, if the device is idle and charging; `vold` then sends the discards (*fstrim*), and asks f2fs for an [urgent collection]{.idx key="f2fs!garbage collection"}. A device that is never idle, or is switched off every night, never has this maintenance. Look at the two counters after some weeks of tests, and start the work yourself at a good moment:

```
# cat /sys/fs/f2fs/dm-17/dirty_segments /sys/fs/f2fs/dm-17/free_segments
270
3749
$ sm idle-maint run
$ logcat -d -s vold
vold    : idle maintenance started
vold    : Start GC on /sys/fs/f2fs/dm-17
```

The other half of the problem is in the applications. [`storaged`]{.idx key="storaged"} records the reads and writes for each UID, and `dumpsys storaged` prints them; [chapter 59](#ch-flash) calculates the life of the chip with these numbers. In most products one process is responsible for the largest part, and it is a log or a database without a transaction.

These commands complete the picture:

| Command | Answer |
|---|---|
| `dumpsys mount` | disks, volumes, their states, records of the disks seen before |
| `dumpsys diskstats` | free space, write speed, size of each application (computed once per day) |
| `dumpsys storaged` | bytes read and written by each UID |
| `sm benchmark VOLUME` | times of a fixed test, to compare cards |
| `sm fstrim` | sends the discards now |
| `vdc checkpoint supportsCheckpoint` | exit status 1 if `/data` can return to its state before an update |

: Commands for storage {#tbl-storage-commands}

### What survives a power cut {#sec-storage-powercut}

f2fs returns to its last checkpoint after a [power cut]{.idx key="power cut!files"}, without a complete check. The file system is therefore always consistent. Your files are not, if the program that writes them believes that `close()` writes something. The example `39-power-cut` proves it on a small volume in a loop device: it changes a file, stops the file system with the ioctl `F2FS_IOC_SHUTDOWN`, and mounts it again.

```
# powercut.sh
method       cut         after the restart
truncate     nosync      speed=1, 8 bytes
rename       nosync      speed=1, 8 bytes
rename-sync  nosync      speed=1, 8 bytes
append       nosync      0 records of 100
append-sync  nosync      100 records of 100
truncate     checkpoint  NO CONTENT, 8000 bytes
rename       checkpoint  NO CONTENT, 8000 bytes
rename-sync  checkpoint  speed=2, 8000 bytes
append       checkpoint  0 records of 100
append-sync  checkpoint  100 records of 100
```

In the first half, the cut comes at once: the old configuration is intact, and only the records followed by `fsync()` remain. The second half is the dangerous case. f2fs wrote a checkpoint before the cut, as it does at any moment for another program: the new inode is on the storage, its data are not. The configuration has the right name, the right size, and contains 8000 zeros. A `rename()` alone, the famous "atomic" method, does not prevent it. The correct function has one more call:

```{.c include="39-power-cut/update.c" snippet="rename"}
```

`put()` calls `fsync()` before `close()` when `sync` is set. In Java and Kotlin, [`AtomicFile`]{.idx key="AtomicFile"} does the same work, and SQLite and `SharedPreferences` do it for you. The shell does not: a script that writes `echo ... > file` needs `sync` before `mv`; the command of Android has no argument, and writes all the file systems.

Two remarks for your own tests. With `powercut.sh 100` the defect disappears, because f2fs keeps the data of a very small file in its inode: a test with a file of ten bytes proves nothing. And this method tests the programs and the file system, not the storage chip, which has its own cache and its own defects. Before a production, cut the supply a thousand times during writes, with a script and a relay, and count the starts.

::: exercises
1. Create a file in `/sdcard/Download` with `adb shell`, and one as `root`. Look for both in the database of `MediaProvider`. Explain the difference with the method `InsertFile()` of `MediaProviderWrapper.cpp`.
2. Run `39-fuse-cost` with `/data/media/0/Download` as `root`. Which cost has disappeared, and why is this path not a solution for an application?
3. Create the virtual disk, make it `mixed` (`sm partition disk:7,600 mixed 50`). Which volumes appear? Restore the state.
4. Run `cmd devicestoragemonitor force-low`, then install a package. Does it fail? Explain the difference between this state and a disk that is really full. End with `reset`.
5. Find the process that writes most on your device with `dumpsys storaged`. How much per day?
6. Your product records measures of 200 bytes, 10 times per second, during ten years, on an eMMC of 8 GB. Which directory, which file format, and how often do you call `fsync()`?
7. A customer connects a USB drive in ext4 and sees nothing. Give the reasons, and two solutions.
:::
