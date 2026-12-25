# Running and Talking to Android {#ch-running}

An image is of no use until a device runs it and a workstation can talk to it. This chapter begins with the device that
everybody has, a virtual one. It then opens the two protocols that connect a workstation to Android: adb, when the system
runs, and fastboot, when it does not. The example `10-adb-protocol` speaks both of them, in Python and in bash, without
the tools `adb` and `fastboot`. The last part describes every way to install a complete system on a device, from the
first image on an empty board to the repair of one that does not start.

The commands of the tools, with their options, traps, and recipes, are in [the next chapter](#ch-adb).

## Cuttlefish, the reference device {#sec-running-cuttlefish}

[Cuttlefish]{.idx key="Cuttlefish"} is the virtual device of AOSP. It is not a simulator of the framework: it starts the same kind of images as a
phone, with a bootloader (U-Boot), a GKI kernel, `super`, slots, and Verified Boot, in a virtual machine under
KVM [@aosp-cuttlefish]. Only the HALs are different, and they are written for virtual hardware. A program that works on it
without touching hardware works on a board.

![A virtual device is a virtual machine and a dozen processes around it](figures/ch10-cuttlefish.pdf){#fig-running-cuttlefish width=88%}

The virtual machine monitor is [crosvm]{.idx key="crosvm"}, written in Rust for ChromeOS. The other processes of the
[figure](#fig-running-cuttlefish) play the role of the chips: a modem, a Bluetooth and Wi-Fi radio with an
access point (a second small virtual machine with OpenWrt), a secure element. This explains the size of the list of processes, and also why
the virtual device can test telephony and Wi-Fi.

You need Linux on x86_64 or Arm64, `/dev/kvm`, 8 GB of free memory, and 10 GB of disk. The images come from the
[continuous integration]{.idx key="continuous integration (ci.android.com)"} of AOSP, <https://ci.android.com>, or from your own tree (`lunch aosp_cf_x86_64_only_phone-...`,
`m`, `launch_cvd`). The official installation puts Debian packages on the workstation. The examples of this book use a script
that puts everything in a container instead, and leaves nothing behind:

```console
$ cd examples/cuttlefish
$ ./cvd.sh fetch                       # 2.2 GB: images and host tools of one build
$ ./cvd.sh start                       # 40 seconds on the machine of this book
Android 17, CP4A.261205.010, is ready
$ ./cvd.sh adb shell getprop ro.product.model
Cuttlefish x86_64 phone 64-bit only
$ ./cvd.sh stop
```

[`cvd.sh`]{.idx key="cvd.sh"} is short, and its steps are those of any installation:

1. `fetch` takes two files of the *same* build: `aosp_cf_x86_64_only_phone-img-BUILD.zip` (the images) and
   `cvd-host_package.tar.gz` (`avbtool`, `mkbootimg`, `aapt2`, and other tools). Mixing builds is the first cause of
   failures. `launch_cvd`, `crosvm`, and `adb` are links to the Debian package `cuttlefish-base`, which the container has.
2. `start` gives the container four device nodes (`/dev/kvm`, `/dev/vhost-vsock`, `/dev/vhost-net`,
   `/dev/net/tun`) and the capability `NET_ADMIN` in its own network name space. The init script of the package creates the bridges
   and tap interfaces there, not on the workstation.
3. `launch_cvd --daemon` starts the processes, and returns when Android has started.
4. `adb connect 127.0.0.1:6520` reaches the device. The number is 6519 plus the number of the instance.

Options after `start` go to `launch_cvd`. The useful ones for platform work are:

| Option | Effect |
|---|---|
| `--cpus=4 --memory_mb=4096` | size of the virtual machine |
| `--display0=width=1280,height=800,dpi=160` | another screen |
| `--boot_image=FILE`, `--super_image=FILE`, `--system_image_dir=DIR` | replace one image, or the directory of all images |
| `--kernel_path=FILE --initramfs_path=FILE` | your kernel and its modules ([chapter 56](#ch-kernel)) |
| `--extra_kernel_cmdline=TEXT`, `--extra_bootconfig_args=TEXT` | parameters of the kernel; `androidboot.*` parameters |
| `--noresume` | forget all that the device wrote, and start from the images |
| `--console=true`, `--kgdb=true`, `--pause_in_bootloader=true` | serial console; kernel debugger; stop in U-Boot |
| `--gpu_mode=guest_swiftshader` | software rendering, for a machine without GPU, or for reproducible tests |
| `--start_webrtc=true` | the screen in a browser: `https://localhost:8443` |
| `--num_instances=2`, `--base_instance_num=2` | several devices |

: Options of `launch_cvd` {#tbl-running-options}

The images are never modified. What the device writes goes to an overlay file, which explains why two devices can share
4 GB of images. The logs are more complete than on real hardware: `cvd.sh log kernel` begins with the messages of U-Boot, and `logcat` is
written on the disk of the workstation from the first line, even if adb never answers.

### The Android emulator {#sec-running-emulator}

The [emulator]{.idx key="emulator"} of the SDK has another purpose: application development. It is a modified QEMU, and its virtual board
is called *goldfish*. It runs on Windows and macOS, has a friendly window with buttons for the
position or the battery, and Google provides images with its services. A platform developer can use it too:
`lunch` with `sdk_phone64_x86_64`, `m`, then `emulator`.

| | Cuttlefish | Emulator |
|---|---|---|
| Purpose | platform, HALs, continuous integration | applications |
| Host | Linux | Linux, macOS, Windows |
| Boot | bootloader, slots, Verified Boot | kernel started directly |
| Updates (OTA), fastboot, recovery | yes | no |
| Images of Google with Play services | no | yes |
| Kernel | GKI, easy to replace | GKI, `-kernel FILE` |
| Several devices, without a screen | designed for it | possible, `-no-window` |

: The two virtual devices of AOSP {#tbl-running-virtual}

::: {.history title="From the 2014 course"}
The course ended a build with `emulator &`, and an Arm image translated instruction by instruction took several minutes to
start. Virtual machines with the processor of the workstation changed that. Cuttlefish then replaced both
the emulator and the development boards as the reference for the platform.
:::

## adb: three programs and one protocol {#sec-running-adb}

The [Android Debug Bridge]{.idx key="adb!architecture"} has three parts. The *client* is the command that you type. The *server* is the same program, started
in the background by the first client; it listens on `localhost:5037`, watches USB and the network, and owns all the connections to the devices. *adbd* is the daemon on
the device. A client never talks to a device: it asks the server, and the server multiplexes.

There are therefore two protocols: one between the client and the server, and one between the server and adbd. Both
are documented in `packages/modules/adb/docs/dev`.

```{.seq caption="adb shell: the server connects the client to a service of adbd, then only copies bytes" #fig-running-seq}
participants: Client, Server, adbd
Client -> Server: 0015 host:transport:SERIAL
Server -> Client: OKAY
Client -> Server: 0012 shell,v2,raw:uname
Server -> adbd: OPEN 1 0 "shell,v2,raw:uname"
adbd: starts the command, with a pipe
adbd -> Server: OKAY 7 1 (stream 7 here is 1 for you)
Server -> Client: OKAY
adbd -> Server: WRTE 7 1 "Linux"
Server -> Client: 01 05000000 "Linux"
Server -> adbd: OKAY 1 7 (ready for more)
adbd -> Server: CLSE 7 1
```

### Client and server

The first protocol is text. A [request]{.idx key="adb!protocol of the server"} is a length on four hexadecimal digits, then the text; the answer is `OKAY` or
`FAIL`. You can type it by hand:

```console
$ printf '000chost:version' | nc -q 1 localhost 5037
OKAY00040029
```

`0029` is 41, the internal version that a client compares with its own. Requests that begin with `host:` are for the
server. `host:transport:SERIAL` attaches the connection to a device, and the next request is then a service
of adbd. That is enough to write a client:

```{.python include="10-adb-protocol/adbproto.py" snippet="server"}
```

The [service `shell,v2`]{.idx key="shell protocol (adb)"} puts the output in packets, so that standard output, standard error, and the exit status are separate. Older
versions of adb had none of this: the status was lost, and both outputs were mixed.

```{.python include="10-adb-protocol/adbproto.py" snippet="shell"}
```

The bash version is as short, because bash opens TCP connections by itself with `/dev/tcp`:

```{.bash include="10-adb-protocol/adbproto.sh" snippet="shell"}
```

The [service `sync`]{.idx key="adb!sync service"} transfers files. It is a small binary protocol: `RECV` and `SEND` with a path, then blocks `DATA` of 64 KB at most, then `DONE`.
`adb push`, `pull`, and `sync` are made of it. `adb sync` adds a comparison: for each file of `$ANDROID_PRODUCT_OUT/system`, `vendor`, and so on, it asks for
the size and the date of the file on the device, and sends those that differ. So a file with the same size and
date but another content is *not* sent.

| Service | Answers | Used by |
|---|---|---|
| `shell,v2,raw:CMD`, `exec:CMD` | output of a command, in packets or as it is | `shell`, `exec-out`, `install` |
| `abb_exec:SERVICE` | a call to a system service without a process | `install`, faster |
| `sync:` | files | `push`, `pull`, `sync` |
| `tcp:PORT`, `localabstract:NAME`, `vsock:CID:PORT` | a socket of the device | `forward` |
| `reverse:forward:...` | opens a port on the device | `reverse` |
| `jdwp:PID`, `track-jdwp` | the debugger of a Java process | Android Studio |
| `root:`, `remount:`, `reboot:MODE` | one line of text | commands of the same name |

: Services of adbd {#tbl-running-services}

### Server and device

The second protocol is binary, and works over anything that carries bytes. Each message has a header of six
words of 32 bits, little-endian: a command of four letters, two arguments, the length of the data, a checksum that is
no longer used, and the command inverted.

```{.python include="10-adb-protocol/adbproto.py" snippet="direct"}
```

The command `direct` of our program connects to adbd without any server, and prints the messages:

```console
$ ./run.sh adbproto.py direct 127.0.0.1:6520 "exec:uname -r"
-> CNXN 1000001 100000    27 host::features=shell_v2,cmd
<- CNXN 1000001 100000   430 device::ro.product.name=aosp_cf_x86_64_o
-> OPEN 1 0    14 exec:uname -r.
<- OKAY ea4 1     0
<- WRTE ea4 1    45 6.18.32-android17-5-g7db742ad9d16-ab1604
6.18.32-android17-5-g7db742ad9d16-ab16041044
-> OKAY 1 ea4     0
<- CLSE ea4 1     0
```

One connection carries many streams at the same time, each with a number on both sides. A stream sends one `WRTE` and waits for its
`OKAY`. This is simple, but over Wi-Fi each round trip costs milliseconds: recent versions can
negotiate the right to send several messages in advance (`delayed_ack`).

Two things are left to the [transport]{.idx key="adb!transports"}:

- **USB**: adbd implements a USB function with two bulk endpoints in user space, through FunctionFS (`/dev/usb-ffs/adb`), and the kernel combines it with MTP
  or others in one gadget. `init` starts adbd when the property `sys.usb.config` contains `adb`.
- **TCP and vsock**: adbd listens on the port of `persist.adb.tcp.port`. Cuttlefish uses vsock, a socket between a
  virtual machine and its host, and a proxy that offers it as a TCP port.
- **TLS over TCP**: wireless debugging, on a random port, announced with mDNS.

### Who may connect {#sec-running-auth}

A shell on the device is a large power, so adbd must know its client. There are two methods.

**With RSA keys**, over USB and plain TCP. After `CNXN`, adbd sends `AUTH` with 20 random bytes. The server signs them with
`~/.android/adbkey`, and adbd checks the signature against the public keys of `/data/misc/adb/adb_keys`, where the user
accepted them, and of `/adb_keys`, where a development product can put its own. If no key fits, the server sends its public key, and `system_server` shows
the well-known dialog. Our program signs with `openssl`; on a device where we required the authentication, the exchange becomes:

```console
$ ./run.sh adbproto.py direct 127.0.0.1:6521 "exec:echo hello"
-> CNXN 1000001 100000    27 host::features=shell_v2,cmd
<- AUTH 1 0    20 ...
adbd refuses: AUTH
$ ./run.sh adbproto.py direct 127.0.0.1:6521 "exec:echo hello" key
-> CNXN 1000001 100000    27 host::features=shell_v2,cmd
<- AUTH 1 0    20 ...
-> AUTH 2 0   256 ...
<- CNXN 1000001 100000   430 device::ro.product.name=aosp_cf_x86_64_o
-> OPEN 1 0    16 exec:echo hello.
```

`AUTH 1` carries the random bytes, `AUTH 2` the signature. We had put our public key in `adb_keys` ourselves, and learned who owns this
file: each time that an accepted key connects, `system_server` writes the file again from its own list. A key added behind its back
disappears. For a test bench, put the keys in `/adb_keys`.

**With TLS**, for [wireless debugging]{.idx key="adb!pairing"}. The keys are exchanged first, by pairing: the screen shows six digits, and
both sides derive a key from them with SPAKE2, a protocol made for short secrets: an attacker on the network can try one code per connection, and cannot
guess offline. The public keys then travel under this key. Later connections begin with `STLS` instead of `AUTH`, and both sides prove their keys
in a TLS 1.3 handshake [@adb-wifi].

A `userdebug` build, or any build whose bootloader is unlocked, asks for nothing when `ro.adb.secure` is absent. This is the case of
Cuttlefish. It is convenient, and it must not leave the laboratory: with `persist.adb.tcp.port` set as well, anybody on the network has a shell. For a product, `user` builds set `ro.adb.secure=1`.

## fastboot: two programs, one simpler protocol {#sec-running-fastboot}

[fastboot]{.idx key="fastboot!protocol"} is the protocol of the bootloader. It was made to be implemented in a few hundred lines without an operating
system, and it has no multiplexing, no security, and no notion of files. The workstation sends a command as text. The
device answers with four letters: `OKAY`, `FAIL`, `INFO` (a message; more will come), or `DATA` with a size (send this number of
bytes).

```{.python include="10-adb-protocol/fbproto.py" snippet="fastboot"}
```

To write a partition takes two commands, `download:SIZE` then `flash:NAME`. The image must therefore fit in the memory of the device: this is
the variable `max-download-size`, and the reason for the sparse images of [chapter 13](#sec-images-sparse). Over TCP, each packet has a length of
eight bytes in front of it; over USB, the end of the transfer marks the end of the packet.

On Cuttlefish, `adb reboot fastboot` starts the fastboot of the next section, on the port that adb had before:

```console
$ ./run.sh fbproto.py 127.0.0.1:6521 getvar version product current-slot is-logical:system_a \
      partition-size:init_boot_a max-download-size
version: 0.4
product: vsoc_x86_64_only
current-slot: a
is-logical:system_a: yes
partition-size:init_boot_a: 0x800000
max-download-size: 0x10000000
$ ./run.sh fbproto.py 127.0.0.1:6521 flash init_boot_a init_boot.img
init_boot_a: 8388608 bytes written
```

The flash takes less than a second. After the restart, `sha256sum` of the partition gives the digest of our file.

### Why there are two

Dynamic partitions created a problem. `system_a` is a table entry inside `super` ([chapter 13](#sec-images-super)). To write it, a program must read and change the liblp
metadata, resize partitions, and cancel a pending snapshot. No vendor wanted this code in a bootloader. So Android 10
moved it to a program of the recovery ramdisk, [fastbootd]{.idx key="fastbootd"}, which speaks the same protocol from Linux, with the
kernel, its drivers, and the C++ libraries of AOSP.

The bootloader keeps what must work when Linux does not: `boot`, `vendor_boot`, `vbmeta`, the bootloader itself, and the lock.
`fastboot reboot fastboot` goes from the first to the second. `fastboot` decides by itself, as the file `fastboot-info.txt` of the
build says. This is the file of Cuttlefish, and a good summary of a flash:

```text
version 1
flash boot
flash init_boot
flash vendor_boot
flash --apply-vbmeta vbmeta
flash vbmeta_system
flash vbmeta_vendor_dlkm
flash vbmeta_system_dlkm
reboot fastboot
update-super
flash super
if-wipe erase userdata
if-wipe erase metadata
```

## Workflows to flash a complete system {#sec-flash-workflows}

The question "how do I flash AOSP?" has a dozen answers, because it depends on what the device still runs, on who holds its keys, and on what must
survive. The [figure](#fig-flash-choose) leads to a method, the [table](#tbl-flash-methods) compares them, and the sections that follow
give the complete sequence of each.

![Which method, from what still works](figures/ch10-choose.pdf){#fig-flash-choose width=94%}

| Method | Needs | Writes | Keeps the data | Verified by |
|---|---|---|---|---|
| `adb sync` | Android `userdebug`, root | files, in an overlay | yes | nothing |
| `fastboot flashall`, `update` | unlocked bootloader | all, or chosen partitions | yes, if compatible | board name, then the boot |
| Android Flash Tool | the same, a browser with WebUSB | the same | option | the same |
| DSU | Android 10 or later, a key that the device accepts | a file on `/data` | yes, separate | signature of the image |
| `adb sideload` | recovery | full OTA, other slot | yes | signature of the package |
| `update_engine` | Android | the other slot | yes | signature of the package |
| Tool of the SoC vendor | mask ROM mode | everything, also the bootloader | no | fuses of the SoC, if burnt |
| Programmer | access to the chip | the whole storage | no | nothing |

: Methods to install a system {#tbl-flash-methods}

### The complete sequence with fastboot {#sec-flash-full}

```{.seq caption="fastboot flashall -w on a device with dynamic partitions" #fig-flash-seq}
participants: Workstation, Bootloader, Storage, fastbootd
Workstation -> Bootloader: getvar product, compared with android-info.txt
Workstation -> Bootloader: set_active a; snapshot-update cancel
Workstation -> Bootloader: download, flash boot_a, init_boot_a, vendor_boot_a
Workstation -> Bootloader: flash vbmeta_a, vbmeta_system_a
Bootloader -> Storage: writes
Workstation -> Bootloader: reboot fastboot
Bootloader -> fastbootd: starts Linux with the recovery ramdisk
Workstation -> fastbootd: update-super (the empty table of the build)
Workstation -> fastbootd: resize and flash system_a, vendor_a, product_a...
fastbootd -> Storage: metadata of super, then the blocks
Workstation -> fastbootd: erase userdata, erase metadata, reboot
```

The order is not arbitrary. The new boot images are written first, because the fastbootd that writes the rest is inside them. The snapshots are
cancelled before `super` changes. The data goes last: if something fails before, it is still there.

Recent versions of `fastboot` shorten the sequence. If they find all the images of the logical partitions, they
compute the content of `super` on the workstation and send it to the bootloader as one sparse image. There is no restart into
fastbootd, and a complete flash is much faster.

Our virtual device shows the border between the two programs. This is `flashall` without `super`, sent to fastbootd alone:

```console
$ fastboot -s tcp:127.0.0.1:6521 flashall --force --exclude-dynamic-partitions --skip-reboot
Setting current slot to 'a'                        OKAY [  0.020s]
Sending 'boot_a' (65536 KB)                        OKAY [  0.462s]
Writing 'boot_a'                                   OKAY [  0.143s]
Sending 'init_boot_a' (8192 KB)                    OKAY [  0.060s]
Writing 'init_boot_a'                              OKAY [  0.009s]
Sending 'vendor_boot_a' (65536 KB)                 OKAY [  0.427s]
Writing 'vendor_boot_a'                            OKAY [  0.481s]
Sending 'vbmeta' (64 KB)                           OKAY [  0.001s]
Writing 'vbmeta'                                   FAILED (remote: 'No such file or directory')
```

The message is misleading: the partition exists. The kernel log gives the reason, which is [SELinux](#ch-selinux):

```text
avc: denied { write } for comm="fastbootd" name="vda12" scontext=u:r:fastbootd:s0
     tcontext=u:object_r:ab_block_device:s0 tclass=blk_file permissive=0
```

The policy of fastbootd opens `boot`, `metadata`, `misc`, `userdata`, and `super`, but not `vbmeta_a`. So fastbootd answers `has-slot:vbmeta: no`, and
then finds no partition with this name. In the normal sequence the bootloader has already written it. A script that flashes everything from
fastbootd "because it can" stops here.

### From your tree, an archive, or a browser {#sec-flash-sources}

**From your tree.** `lunch` sets `ANDROID_PRODUCT_OUT`, where the command finds its images:

```bash
adb reboot bootloader
fastboot flashall -w                       # the first time, or after a change of keys or of product
fastboot flashall                          # afterwards: the data stays
```

**From the archive of a build.** `m updatepackage` or `m dist` produce `opal-img.zip`, for a colleague or a test bench without a tree.
`fastboot update` does the same as `flashall` with it. The archives of <https://ci.android.com> have this form, but only for the targets that AOSP builds:
virtual devices, GSI, and a few boards.

**From a vendor archive.** A [factory image]{.idx key="factory image"} is one more level: an archive with the bootloader and the radio, the `-img.zip`, and a
script. The script of the Pixel archives, `flash-all.sh`, is a model for your own product. It writes the firmware first, and restarts into the new boot
loader before it sends the rest:

```bash
fastboot flash bootloader bootloader-opal-1.4.img
fastboot reboot-bootloader && sleep 5          # the new bootloader may have a new table
fastboot flash radio radio-opal-2.1.img
fastboot reboot-bootloader && sleep 5
fastboot -w update image-opal-cp4a.261205.010.zip
```

**From a browser.** The [Android Flash Tool]{.idx key="Android Flash Tool"}, <https://flash.android.com>, implements adb and
fastboot in JavaScript over WebUSB. It installs CI builds on the supported Pixel phones and boards without any
tool on the workstation [@android-flash-tool]. Run `adb kill-server` before: only one program can open a USB interface.

::: tip
Archive the whole set for each release that you ship: `-img.zip`, bootloader, radio, script, and the version of `fastboot` that you tested. An old
`fastboot` with new images is a classic failure ([chapter 15](#sec-adb-install)).
:::

### Only some partitions {#sec-flash-partial}

| I changed | Command | Program |
|---|---|---|
| kernel | `fastboot flash boot`, and `vendor_boot`, `vendor_dlkm`, `system_dlkm` if the modules changed | both |
| first stage of `init` | `fastboot flash init_boot` | bootloader |
| `/system` alone | `flash vbmeta_system`; `reboot fastboot`; `flash system` | both |
| `/vendor` alone | `flash vbmeta`; `reboot fastboot`; `flash vendor` | both |
| the sizes or groups of `super` | `fastboot wipe-super super_empty.img`, then all | fastbootd |

: Flashing a part of a system {#tbl-flash-partial}

The rule that people forget is in the third and fourth lines. The hash tree of a partition has its root in a vbmeta structure ([chapter 13](#sec-images-avb)).
If you flash `system` without `vbmeta_system`, dm-verity compares new blocks with old hashes, and the device does not start.
During development, one command removes the problem. It changes two flags in the image while it sends it:

```bash
fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img
```

`--disable-verity` (flag 1) stops the use of hash trees; `--disable-verification` (flag 2) stops everything, so the descriptors are not read at
all. An unlocked bootloader accepts both. A locked one refuses the image, whose signature is no longer right.

A mix of partitions also has compatibility rules. `system` and `vendor` of different builds work together if the interface is respected ([chapter 26](#ch-hal)); the
kernel modules must match the kernel; and the security patch level of `system` or `boot` must not decrease, or the keys of the user are lost.

### Slots {#sec-flash-slots}

On a device with [slots]{.idx key="slots!flashing"}, `flashall` writes one slot, the current one, and a small part of the other (`system_b` with precompiled
files). The other slot keeps the old system, or nothing.

```bash
fastboot getvar current-slot
fastboot --set-active=b                    # start from the other slot next time
fastboot --slot=all flash init_boot init_boot.img
fastboot --slot=all flash bootloader bootloader-opal-1.4.img
```

With Virtual A/B there is room for one system in `super`, so `--slot=all` makes sense for physical partitions only.
Think of the slot that you do not use when you update a bootloader with an anti-rollback counter. If the new system fails, the
device tries the other slot, whose bootloader is now too old to be accepted, and it is bricked. Google published such a warning
for the Pixel phones, with the remedy: install the update twice, so that both slots have it [@pixel-factory-images].

### When the data must be erased {#sec-flash-wipe}

`-w` erases `userdata` and `metadata`. You lose the settings, but you also remove a whole class of false failures.

| Situation | Erase? | Reason |
|---|---|---|
| Same product, newer build, same keys | no | this is what an update does |
| Older build | yes | databases of the framework do not go back; the keys of Keystore refuse an older patch level |
| Other platform signing key | yes | `/data` remembers the signature of each system package |
| `user` to `userdebug`, or the reverse | usually no; yes with other keys | |
| Other product, or first flash | yes | |
| Change of encryption, of the format or size of `userdata` | yes | `fstab` describes another file system |
| Lock or unlock | always | the bootloader does it itself |
| GSI | yes | other keys, usually another version |

: When a flash must erase the data {#tbl-flash-wipe}

If you forgot, the symptoms are a loop during the boot animation, or a restart into the recovery with the message "Can't load Android system. Your
data may be corrupt". `fastboot -w` is then enough; the images are good.

### Locking with your own keys {#sec-flash-lock}

An unlocked device starts anything, and says so on its screen (state *orange*). To test a product as its users will have it, sign it with your keys, give the public key
to the bootloader, and lock. Pixel phones, and boards that follow the same convention, accept a user key in a virtual partition:

```bash
avbtool extract_public_key --key opal_avb.pem --output opal_avb.bin
fastboot flash avb_custom_key opal_avb.bin
fastboot -w update opal-signed-img.zip     # signed with opal_avb.pem
fastboot reboot                            # it must start twice while unlocked
adb reboot bootloader
fastboot flashing lock                     # erases the data; the state is now yellow
```

In your own product the key is in the bootloader, the state is *green*, and nothing is shown. [Chapter 51](#ch-keys) explains the states and the
rollback indexes, and [the next chapter](#sec-fb-lock) what can be lost.

::: warning
Lock only when the installed system is signed with a key that the bootloader knows. Otherwise the device refuses to start, and to unlock it again you may need the
switch "OEM unlocking" of a system that no longer starts.
:::

### GSI: another system on the same vendor {#sec-flash-gsi}

A [generic system image]{.idx key="GSI (generic system image)"} (GSI) is an AOSP `system.img` that must start on any device with a conforming vendor partition. It answers a
question that comes at each step of a port: is the fault in my `system` or in my `vendor`? If the GSI has the same fault, look at the vendor side [@aosp-gsi].

```bash
fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img
fastboot reboot fastboot
fastboot delete-logical-partition product_a       # only if there is not enough space
fastboot flash system system.img                  # the GSI, of the architecture of the device
fastboot -w reboot
```

[Dynamic System Updates]{.idx key="DSU (Dynamic System Updates)"} (DSU) try a GSI without writing any partition and without unlocking. The image goes into a file of `/data`, with its own empty
`userdata`; the first stage of `init` maps this file as `system_a`. The next restart returns to the normal system. The image must be signed by a key that the device
trusts: that of Google's GSI, or yours. The tools are the "DSU Loader" of the developer options, and `gsi_tool`
on the device [@aosp-dsu].

### Without unlocking: the full OTA {#sec-flash-sideload}

A device of a user is locked, and must stay so. Its recovery accepts a complete package with the right signature: `adb reboot sideload`, then
`adb sideload opal-ota.zip`. The system goes to the other slot, the data stays, and nothing can be bricked by a cut cable. For Pixel phones, Google recommends this method
instead of factory images [@pixel-factory-images]. [A section of chapter 44](#sec-ota-recovery) describes it.

### Below fastboot: the ROM of the SoC {#sec-flash-rom}

A new board has nothing in its storage, not even a bootloader. The [mask ROM]{.idx key="mask ROM loader"} of the SoC is then the only program. When it finds nothing to start, or when a test point or
a button asks for it, it waits on USB with a protocol of its vendor: EDL at Qualcomm, BROM at MediaTek, maskrom at Rockchip, serial download at NXP,
FEL at Allwinner. The names of the tools are in [a table of the next chapter](#tbl-tools-soc). The sequence is always the same:

1. The tool sends a small program to the internal memory of the SoC. If the fuses of secure boot are burnt, it must be signed.
2. This program initializes the DRAM, which the ROM cannot do, and the storage.
3. It receives the images: partition table (GPT), bootloaders at their fixed offsets, and sometimes everything.

With NXP's `uuu`, for example, one line starts U-Boot in memory and the rest continues with fastboot, whose commands are in the same script. This is a
good model: use the ROM for the smallest possible part, then a protocol that is the same for all boards.

### In production {#sec-flash-factory}

A factory does not type commands. It has a few seconds per device, and two needs that a developer does not have: to write data that is *unique* to each unit, and to leave
the device closed.

- **The common image** is written on the memory chip before it is soldered, by a programmer that does several at a time, or by USB on the assembled board. Prepare one file for the
  whole storage, with the GPT, and measure the time: on USB 2, 4 GB take two minutes.
- **A test system** often comes first: a small image that checks the memory, the screen, the radios, and records the calibration.
- **The unique data** goes to partitions that no update ever touches (`persist` or `factory`): serial number, MAC addresses, calibration, and the
  attestation keys, unless the SoC uses remote provisioning ([chapter 51](#ch-keys)).
- **The end** closes the device: fuses of secure boot, key of the replay protected memory (RPMB), bootloader locked, test system erased. These operations are not reversible, so they come after the last test.

Record for each serial number the version of each image and the result of each test. The day when a series fails in the field, this file is worth more than the
images.

### A device that does not start any more {#sec-flash-brick}

Do not begin with the most violent method. Find the lowest layer that still works, and repair from there.

| What you observe | What still works | Try, in this order |
|---|---|---|
| Boot animation without end | kernel, `init`, adb often | `adb logcat`; [safe mode](#ch-boottime); `fastboot -w` |
| Restarts, then the recovery appears | bootloader, kernel | read `/sys/fs/pstore`; `fastboot --set-active` other slot; sideload; `-w` |
| "Your device is corrupt" | bootloader | `flashall` with the `vbmeta` images; disable verification if unlocked |
| Only the bootloader menu | bootloader | `flashall -w`; check the slot with `getvar all` |
| Black screen, a USB device appears | mask ROM | tool of the SoC vendor |
| Black screen, nothing on USB | perhaps nothing | serial console; power supply; test point for the ROM mode; reprogram the chip |

: From the symptom to the repair {#tbl-flash-brick}

A serial console is worth all the others: it shows the messages of each stage, from the ROM to `init`. If you design the board, bring out its three wires, and the
test point of the ROM mode. [Chapter 60](#ch-porting) comes back to it.

## Modify a running system: overlayfs {#sec-running-overlay}

After a change of a library or of `services.jar`, a flash costs minutes, and a copy costs seconds. But the partitions are read-only file systems without
a free byte, verified by dm-verity. `adb remount` works around both, on `userdebug` and `eng` builds with an unlocked bootloader. It sets the flag
of the hash trees in `vbmeta`, and mounts an [overlayfs]{.idx key="overlayfs (adb remount)"} on each partition. The kernel file system overlayfs shows two directories as one: reads come from the lower
one, unless the upper one has the file; writes create a copy in the upper one.

```{.stack caption="What a process sees in /system after adb remount" #fig-running-overlay}
/system [yellow]: build.prop | bin/logd (new) | etc/opal.txt (new) | lib64/libbinder.so
upper, /mnt/scratch [red]: - | bin/logd | etc/opal.txt | -
lower, system_a, EROFS [blue]: build.prop | bin/logd | - | lib64/libbinder.so
```

After `adb remount`, a restart, and `adb remount` again, the device shows where a new file goes:

```console
# echo opal > /system/etc/opal.txt
# find /mnt/scratch -name opal.txt
/mnt/scratch/overlay/system/upper/etc/opal.txt
# grep "/system overlay" /proc/mounts
overlay /system overlay rw,seclabel,noatime,lowerdir=/system,
    upperdir=/mnt/scratch/overlay/system/upper,workdir=/mnt/scratch/overlay/system/work, ...
# df -h /mnt/scratch
Filesystem      Size Used Avail Use% Mounted on
/dev/block/dm-9 6.5G 187M  6.3G   3% /mnt/scratch
# dmctl table scratch
Targets in the device-mapper table for scratch:
0-172032: linear, 253:11 434176
172032-13703480: linear, 253:11 610304
```

`253:11` is `/dev/block/vda11`, the partition `userdata`. The scratch space is a file on `/data`, and the map gives its blocks: `init` can use it before `/data` is mounted.

`init` mounts the overlays in its first stage, before it reads the SELinux policy and its own `.rc` files, so even these can be replaced. The ramdisk itself cannot, nor the boot images. Four consequences:

- the changes survive a restart, and `adb enable-verity` followed by a restart removes them;
- `update_engine` refuses to work while an overlay exists (`kOverlayfsenabledError`);
- a flash of `system` from the bootloader does not remove the upper files, which then hide the new ones; `flashall` with fastbootd clears them;
- the space comes from a file on `/data`, or from the free space of `super` if the file system of `/data` does not allow it.

`adb remount`, then `adb sync` and `adb shell stop; adb shell start`, is the daily loop of a framework developer. [Chapter 10](#sec-build-full-incremental)
says when it is enough, and [the next chapter](#sec-adb-root) shows the commands with their output.

::: exercises
1. With `nc` or `printf`, ask the adb server for the list of features of the device (`host-serial:SERIAL:features`). Find `shell_v2`, `sendrecv_v2_zstd`, and `delayed_ack`.
   What would `adb` do without each of them?
2. Add a command `ls` to `adbproto.py`, with the request `LIST` of the service `sync`. The format of the reply is in `docs/dev/sync.md`.
3. `adb push` of a directory of 5000 small files is slow over Wi-Fi, but `adb shell tar` with a pipe is fast. Explain it with the messages of the protocol.
4. On the device, `adb sync` did not send a library that you had just built. Give two possible reasons, and the command that finds them.
5. Your product has 3 GB of images and `max-download-size` is 256 MB. How many `download` commands are necessary for `system.img`, of 1.1 GB? What does fastboot do if the
   image is not sparse?
6. A colleague flashed only `vendor.img` with a corrected HAL, and the device now shows "Your device is corrupt". Explain, and give two repairs.
7. Write the factory procedure of the device `opal`: list of images, order, unique data, tests, and the moment of each irreversible operation. What must be possible after the
   device has left the factory?
8. Start the second virtual device (`CVD_NUM=2`), flash an `init_boot` that you modified with `repack.sh` ([chapter 13](#sec-images-boot)), and return to the original one. Which
   command proves that your image is in use?
:::
