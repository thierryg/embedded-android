# Using adb, fastboot, and the Android Tools of Linux {#ch-adb}

Everything that you do to a device from a workstation goes through two programs: `adb` while Android or the
recovery runs, `fastboot` while the bootloader or fastbootd runs. This chapter is their complete practical manual:
installation and permissions, every command by theme, what is dangerous, how to write scripts that report
failures, and what to do when a command does not work. It ends with the other tools of a Linux workstation.
The protocols and the daemons behind the commands are in [chapter 14](#ch-running); a one-page summary of each tool is
in the reference cards of the directory `refcards/`.

The outputs come from the Android 17 of this book, with adb 36.0.0 of the Cuttlefish package. Options that need a
newer adb are marked with its version.

## Installing the tools {#sec-adb-install}

### Packages, platform-tools, or your tree

There are three sources, and it is better to know which one a machine uses. The packages of the distribution
come with permissions and updates, but some are years old. Google publishes `platform-tools`, which holds
`adb`, `fastboot`, `etc1tool`, `hprof-conv`, `mke2fs`, `make_f2fs`, and `sqlite3`, several times a year
[@adb-platform-tools]. A tree of Android builds its own: `m adb fastboot` puts them in `out/host/linux-x86/bin`,
which `lunch` adds to `PATH`.

| System | Command | Version, December 2026 | USB access |
|---|---|---|---|
| Debian 13, Ubuntu 26.04 | `apt install adb fastboot` | 34.0.5 | the package `android-udev-rules` comes with it |
| Ubuntu 24.04, Mint 22 | `apt install adb fastboot` | 34.0.4 | add `android-sdk-platform-tools-common` |
| Fedora 44 and 45 | `dnf install android-tools` | 37.0.1 | rule of systemd |
| Red Hat 9 and rebuilds | the same, from EPEL 9 | 33.0.3 | write a rule |
| Gentoo | `emerge dev-util/android-tools` | 35.0.2, 36.0.1 in testing | `USE=udev` |
| Any | `platform-tools` of the SDK | 37.0.3 | as above |

: Where adb and fastboot come from {#tbl-adb-packages}

Two rules avoid most troubles. First, **one adb per machine**. The client starts a [server]{.idx key="adb!server"}
that all clients share. When a client meets a server of another version it kills it, starts its own, and all
the sessions in progress are cut:

```text
adb server version (41) doesn't match this client (39); killing...
* daemon started successfully
```

The IDE, the emulator, `scrcpy`, the tree, and the distribution may each bring an adb. Remove all but one, or put
the same first in `PATH` everywhere. Second, **fastboot must be as recent as the images**: an old one
does not know `fastboot-info.txt`, new partitions, or the optimized way to write `super`. The version in the
[table](#tbl-adb-packages) is enough for tests, not always for the flash of an Android 17.

### Permission to open the USB device {#sec-adb-udev}

[udev]{.idx key="udev!rules for adb"} creates the nodes `/dev/bus/usb/BUS/DEVICE` for root only. adb then shows `no permissions`, and
fastboot shows nothing at all, or waits forever with `< waiting for any device >`. Running adb as root is the
wrong answer: the server and its keys then belong to root.

Three mechanisms give access. Since version 258, systemd recognizes the interfaces of adb and fastboot by
their class, whatever the vendor, and gives them to the user of the active session (`ID_DEBUG_APPLIANCE`). Fedora 44 and Ubuntu
26.04 have it, Debian 13 (257) does not. The package `android-udev-rules` recognizes the numbers of some hundreds of
products, and gives them to the active session and to the group `plugdev`. For a board of your own, a rule of two lines is enough:

```text
# /etc/udev/rules.d/51-opal.rules
SUBSYSTEM=="usb", ATTR{idVendor}=="18d1", MODE="0660", GROUP="plugdev", TAG+="uaccess"
```

`uaccess` gives the right to whoever sits at the machine; it does nothing for a build server, where the user of the
tests must be in the group. Then:

```bash
sudo usermod -aG plugdev $USER            # valid after the next login
sudo udevadm control --reload-rules && sudo udevadm trigger
lsusb                                     # the number: 18d1:4ee7
adb kill-server; adb devices              # the server must open the device again
```

## Selecting and connecting a device {#sec-adb-select}

![From a command to the device: everything goes through one server](figures/ch10b-ways.pdf){#fig-adb-ways width=92%}

`adb devices -l` lists what the server sees:

```text
$ adb devices -l
List of devices attached
127.0.0.1:6520         device product:aosp_cf_x86_64_only_phone
    model:Cuttlefish_x86_64_phone_only device:vsoc_x86_64_only transport_id:1
```

The second column is the [state]{.idx key="adb!device states"}, and it is the first thing to read when a command fails.

| State | Meaning | What to do |
|---|---|---|
| `device` | adbd answers and accepts commands. Android may still be booting | nothing |
| `unauthorized` | the key of this machine is not accepted | accept the dialog on the screen; `adb reconnect` shows it again |
| `authorizing`, `connecting` | the exchange is in progress | wait |
| `offline` | the connection exists, adbd does not answer | `adb reconnect offline`; for a TCP device, `disconnect`, then `connect` |
| `no permissions` | the USB node cannot be opened | [udev](#sec-adb-udev) |
| `recovery`, `sideload`, `rescue` | the device runs the recovery image | [modes](#sec-adb-root) |
| absent | no USB debugging, charge-only cable, bootloader mode, server that belongs to another user | `lsusb`, then [the errors](#sec-adb-errors) |

: States of a device in `adb devices` {#tbl-adb-states}

With several devices, a command must name one, otherwise it fails with `more than one device/emulator`. In order of
priority: `-t ID` (the `transport_id`, unique even when two devices have the same serial number, which
happens with prototypes), `-s SERIAL`, then the variable `ANDROID_SERIAL`. `-d` takes the only USB device, `-e` the only
one over TCP. The authorization is a pair of RSA keys: the private key is `~/.android/adbkey`, and the
device keeps the public keys that the user accepted in `/data/misc/adb/adb_keys`. A key that is not used for
seven days is forgotten (`adb_allowed_connection_time`, in milliseconds in the global settings; 0 means never). For a farm, put
the same key on each machine and name it in `ADB_VENDOR_KEYS`, or build it in the product with `PRODUCT_ADB_KEYS`,
which the build ignores for the variant `user`.

### Without a cable

| Method | Commands | Encryption | Use |
|---|---|---|---|
| Wireless debugging | `adb pair HOST:PORT CODE`, then automatic, or `adb connect HOST:PORT2` | TLS | any device since Android 11 |
| The same, from the terminal | `adb pair --qr` (37.0.3) | TLS | the device scans the code in the terminal |
| Port 5555 | by USB: `adb tcpip 5555`; then `adb connect HOST` | none | laboratory network, boards with Ethernet |
| Port 5555 at each boot | property `persist.adb.tcp.port=5555` in the product | none | development builds only |
| Remote server | `adb -L tcp:HOST:5037 devices`, or `ssh -L 5037:localhost:5037 HOST` | with ssh | devices connected to another machine |

: Devices that are not on the USB bus of the workstation {#tbl-adb-wireless}

[Wireless debugging]{.idx key="adb!wireless debugging"} uses two ports, both chosen at random: the dialog "Pair device with pairing code" shows
the first, the main screen of the option shows the second. Pairing is done once. Afterwards the server finds the
device with mDNS and connects by itself; `adb mdns check` says whether discovery works, `adb mdns services` what it sees. A
network that filters multicast, a VPN, or a container stops the discovery, not the connection: `adb connect` with
the second port still works. `adb usb` returns to the cable, and `adb disconnect` closes the TCP connections.

::: {.history title="From the 2014 course"}
The course set `ADBHOST=192.168.2.1` to reach a device from a virtual machine. In the present source the variable
is only read for the emulator. Use `adb connect` for a device, `adb -L` or `-H` and `-P` for a server on another machine.
`adb tcpip 5555` still works, and is still unencrypted: whoever reaches the port and is accepted once has a
shell. This is why wireless debugging with TLS replaced it for users.
:::

## Files and applications {#sec-adb-files}

### push, pull, sync

```bash
adb push build/opald /data/local/tmp/              # the mode of the file is kept
adb push --sync assets/ /data/local/tmp/assets     # only what changed
adb pull -a /sdcard/Download/log.txt .             # -a: keep date and mode
adb pull /data/anr ./anr                           # a whole directory; needs adb root
adb sync vendor                                    # $ANDROID_PRODUCT_OUT/vendor to /vendor
```

`push` and `pull` accept several sources, compress by themselves when the device can (`-z zstd` chooses, `-Z` stops it, which is faster on USB
3 for data that is already compressed), and `-n` sends everything without writing: a test of the
link. `sync` compares the outputs of your build with the device and sends the differences, after a `remount`.

What `push` can write is decided by the user that adbd runs as. As `shell`: `/data/local/tmp` and `/sdcard`. As root:
almost all of `/data`; the system partitions only after `adb remount`. Two behaviors surprise:

- *A directory pushed twice.* `adb push conf /data/local/tmp/c` creates `c` with the contents of `conf`. The second
  time `c` exists, and the result is `c/conf`, as with `cp -r`. Write `adb push conf/. /data/local/tmp/c`.
- *Owners and labels.* The new file belongs to the user of adbd and takes the SELinux label of the directory. For a file of the system, check
  with `ls -lZ` and correct with `restorecon`.

`pull` has no option for owners, links, or files that only root can read on a `user` build. On `userdebug` a
stream of `tar` does it, see [below](#sec-adb-shell).

### Installing applications

| Command | Effect |
|---|---|
| `adb install app.apk` | install; an update with the same signature is accepted (`-r` is the default today) |
| `adb install -g app.apk` | grant all the runtime permissions |
| `adb install -t`, `-d` | accept a package marked `testOnly`; accept an older version (debuggable packages) |
| `adb install --user 10`, `--instant`, `--abi arm64-v8a` | for one user; instant application; force the ABI |
| `adb install-multiple base.apk split_fr.apk` | one application in several APK files; `-p` replaces one split |
| `adb install-multi-package a.apk b.apex` | several packages in one atomic session |
| `adb uninstall [-k] PACKAGE` | remove; `-k` keeps the data |
| `adb shell pm path PACKAGE` | the files of an application, to give to `adb pull` |

: Installation from the workstation {#tbl-adb-install}

The options after `install` go to the package manager; `adb shell pm help` has the complete list. adb itself chooses how the bytes
travel. By default it tries the *incremental* installation: with a signature v4 next to the APK
(`app.apk.idsig`), the device installs at once and asks for the blocks when it reads them, which matters for games
of several gigabytes. Otherwise it streams the file into the package manager (`--streaming`), and for old devices copies it first
to `/data/local/tmp` (`--no-streaming`). `--no-incremental`, or `ADB_INSTALL_DEFAULT_INCREMENTAL=0`, makes
measurements repeatable. The option `--fastdeploy` of earlier versions is deprecated since 37.0.3.

The messages of a refused installation begin with `INSTALL_FAILED_` or `INSTALL_PARSE_FAILED_`; [chapter 33](#ch-packages)
explains the checks behind them.

## The shell, and scripts that report failures {#sec-adb-shell}

`adb shell` alone opens a terminal; the sequence `~.` at the beginning of a line closes it when the device hangs,
as with ssh. `adb shell COMMAND` runs one command, and here the details matter as soon as a script uses the result.

| Form | Terminal | Bytes | Exit status | stderr |
|---|---|---|---|---|
| `adb shell CMD` | no, when a command is given | intact | that of the command | separate |
| `adb shell -t CMD`, `-tt` | yes; `-tt` even without a local terminal | LF becomes CR LF | that of the command | mixed with stdout |
| `adb shell -x CMD` | | intact | always 0 | mixed |
| `adb exec-out CMD` | no | intact | **always 0** | mixed |
| `adb exec-in CMD` | no | intact, from stdin | always 0 | |

: Ways to run a command, as measured on Android 17 {#tbl-adb-shell}

`exec-out` was the only safe way to get binary data from old devices. With the present protocol `adb shell` is
also safe, and it returns the status: prefer it, except for a device older than Android 7.

### Four traps {#sec-adb-traps}

The example `10b-adb` proves each of them on the device.

**adb reads your standard input.** `adb shell` sends it to the device, even when the command does not read it. In a
loop, the first call eats the list:

```{.bash include="10b-adb/test.sh" snippet="stdin"}
```

`eaten` contains `one` only. Give `</dev/null` to every adb in a script, or `adb shell -n`.

**The arguments are pasted, then parsed again.** adb joins its arguments with spaces and gives the text to
the shell of the device. `adb shell echo 'a   b'` prints `a b`, and an unprotected `*`, `$`, `;`, or `>` acts on the
device, or on the workstation, depending on the quotes. For a command typed by hand, put
everything between double quotes and use single quotes inside. For a script, protect each word:

```{.bash include="10b-adb/adbkit.sh" snippet="quote"}
```

**A pipe hides failures.** `adb shell 'logcat -d | grep x'` has the status of `grep`. The shell of Android is `mksh`,
which knows `set -o pipefail`. On the side of the workstation, use bash with `set -o pipefail`.

**"Connected" is not "ready".** `adb wait-for-device` returns when adbd answers, but the services do not exist yet: on
the virtual device the boot ends fourteen seconds later. Wait for the property that Android sets at the end of the boot:

```{.bash include="10b-adb/adbkit.sh" snippet="boot"}
```

Before a reboot, wait first for the disconnection, or the loop sees the old system: `adb reboot; adb
wait-for-disconnect; adb wait-for-device`. The general form is `adb wait-for[-TRANSPORT]-STATE`, for example
`adb wait-for-usb-recovery`.

### All devices at once

A server handles many devices in parallel; only the client works one at a time. One process for each device gives
the whole result in the time of the slowest:

```{.bash include="10b-adb/adbkit.sh" snippet="each"}
```

```text
$ ./adbkit.sh each shell getprop ro.build.version.sdk
127.0.0.1:6520: 37
```

The same script contains the other pieces that most projects write again: a screenshot that is checked, the log of one application, and the copy
of a directory with its owners through `tar`. For tests on many devices, Tradefed does all this and
more ([chapter 64](#ch-testing)).

## Ports, logs, reports, and the screen {#sec-adb-observe}

### Forwarding

`adb forward LOCAL REMOTE` listens on the workstation and connects on the device; `adb reverse REMOTE LOCAL` does the
opposite. Both work over USB, without any network on the device.

```bash
adb forward tcp:8080 tcp:80                        # open http://localhost:8080 on the workstation
adb forward tcp:0 localabstract:opal               # a free port; adb prints its number
adb forward tcp:5039 localfilesystem:/data/local/tmp/debug.sock
adb reverse tcp:8000 tcp:8000                      # the device sees your server on its localhost:8000
adb forward --list; adb reverse --list; adb forward --remove-all
```

An address is `tcp:PORT`, `localabstract:NAME`, `localreserved:NAME`, `localfilesystem:PATH`, `dev:PATH`,
`vsock:CID:PORT`, or `jdwp:PID`, the last one for the Java debugger. The
forwarding belongs to the connection and disappears with it: set it again after a reboot. An existing one is replaced silently,
unless you give `--no-rebind`.

### Logs, reports, images

```bash
adb logcat -b all -v threadtime,color              # follow; all buffers
adb logcat -d -t 500 -s ActivityManager:I '*:F'    # last 500 lines, one tag, and all fatal ones
adb logcat -T '12-24 17:15:00.000'                 # follow from a date
adb bugreport reports/                             # dumpstate: 46 s and 9.7 MB on this device
adb exec-out screencap -p > home.png
adb shell screenrecord --time-limit 20 /sdcard/demo.mp4 && adb pull /sdcard/demo.mp4
adb jdwp                                           # PIDs that accept a Java debugger; never returns
```

`adb logcat` takes its options from the `logcat` of the device, and [`ANDROID_LOG_TAGS`]{.idx key="logcat!filter in the environment"} of the
workstation is its default filter. Chapter [61](#ch-debugging) explains the buffers and the content of a bug report. When you publish
a report, remember what it contains: accounts, SSIDs, locations, serial numbers.

`adb backup` and `adb restore` still exist and print a warning: they are deprecated, and
applications can refuse them. For a development device, save `/data/media` with `adb pull /sdcard`, and the data of your own
debuggable application with `adb exec-out run-as PACKAGE tar -c .`.

### Environment

| Variable | Effect |
|---|---|
| `ANDROID_SERIAL` | default device, for adb and fastboot |
| `ANDROID_PRODUCT_OUT` | images for `fastboot flashall`, files for `adb sync`; set by `lunch` |
| `ADB_VENDOR_KEYS` | more private keys, or directories of keys, separated by `:` |
| `ADB_SERVER_SOCKET`; `ANDROID_ADB_SERVER_ADDRESS`, `ANDROID_ADB_SERVER_PORT` | address of the server, like `-L`; like `-H`, `-P` |
| `ADB_TRACE` | trace the client or the server: `all`, `adb`, `usb`, `transport`, `packets`, `auth`, `mdns`... |
| `ANDROID_ADB_LOG_PATH` | log of the server; default `/tmp/adb.UID.log` |
| `ADB_LIBUSB`, `ADB_MDNS`, `ADB_USB`, `ADB_EMU` | 0 disables this part of the server |
| `ADB_COMPRESSION` | 0 stops the compression of `push` and `pull` |
| `ADB_LOCAL_TRANSPORT_MAX_PORT` | last port where emulators are searched (default 5585) |
| `ADB_REJECT_KILL_SERVER` | 1: the server ignores `kill-server`, useful on a farm |

: Environment variables that adb reads {#tbl-adb-env}

The remaining commands are rare in daily work, but scripts and tools use them.

| Command | Role |
|---|---|
| `get-state`, `get-serialno`, `get-devpath` | one word for a script; an error and the status 1 when there is no device |
| `track-devices [-l]`, `track-app`, `track-jdwp` | the same lists as `devices` and `jdwp`, written again at each change |
| `reconnect`, `reconnect device`, `reconnect offline` | close the connection and open it again, without touching the cable |
| `attach SERIAL`, `detach SERIAL` | give the USB device to another program, such as a virtual machine, and take it back |
| `emu COMMAND` | console of the emulator: `emu geo fix 2.35 48.85`, `emu kill` |
| `keygen FILE`, `pubkey FILE` | create a pair of keys; print the public key of a private one |
| `start-server`, `kill-server`, `server nodaemon` | life of the server |
| `host-features`, `features`, `server-status`, `version` | what each side can do |
| `abb PACKAGE_MANAGER_ARGS...` | like `shell cmd`, without starting a process |

: Less frequent commands of adb {#tbl-adb-rare}

To debug adb itself, run the server in the foreground: `adb kill-server`, then `ADB_TRACE=all adb server nodaemon`.
`adb server-status` prints the USB and mDNS backends that it uses, `adb features` what the device
can do (`shell_v2`, `cmd`, `abb_exec`, `sendrecv_v2_zstd`...).

## Root, remount, and the modes of the device {#sec-adb-root}

On a `userdebug` or `eng` build, [`adb root`]{.idx key="adb!root"} sets the property `service.adb.root` and restarts adbd, which then keeps
its root identity; `adb unroot` returns. On a `user` build the answer is `adbd cannot run as root in production
builds`, and no option changes it. For one command, `adb shell su root COMMAND` does not restart
anything and leaves the other sessions alone.

To modify a system partition for a test, dm-verity must stop checking it and something must accept the writes: the images are
read-only by construction (`erofs`). `adb remount` does both. It keeps the original partition and adds an `overlayfs` whose
upper layer is in a partition named `scratch`:

```text
$ adb root
restarting adbd as root
$ adb remount
Successfully disabled verity
Using overlayfs for /system
...
Verity disabled; overlayfs enabled.
Now reboot your device for settings to take effect
$ adb reboot; adb wait-for-disconnect; adb wait-for-device; adb root; adb remount
Verity is already disabled
Remounted /system as RW
...
Remount succeeded
```

`adb remount -R` reboots by itself, and returns the status 255 because the connection is cut: a script must not take it for a failure. Remember three things. `adb root` is needed again after each reboot, and so is `adb remount`. The
changes survive reboots, until `adb enable-verity` followed by a reboot, or a flash. And the device is no longer the build that its
fingerprint names: never report a bug from a device in this state. The bootloader must be unlocked, because
`vbmeta` is modified ([chapter 51](#ch-keys)).

![The modes of a device and the commands that change them](figures/ch10b-modes.pdf){#fig-adb-modes width=100%}

`adb reboot sideload` starts the recovery, ready to receive a complete signed OTA package with `adb sideload ota.zip`: the way to
repair or update a device without opening its bootloader. The package is streamed, block by
block, at the request of the recovery, so the percentage does not move regularly. The adbd of the recovery (`minadbd`) knows only USB: there is no sideload over the network. `sideload-auto-reboot` leaves
the recovery at the end. The menu of the recovery has a variant, *Enter rescue*, in which the workstation can read properties,
install a package, and erase the data: `adb rescue getprop`, `adb rescue install ota.zip`, `adb rescue wipe
userdata`.

## fastboot {#sec-fb-use}

`fastboot` writes images. It needs a bootloader that speaks its protocol, or *fastbootd*, a program of the
recovery image that speaks it from user space. Both answer to the same command, but they are two different
programs with different abilities.

| | Bootloader | fastbootd |
|---|---|---|
| Runs | before Linux, code of the SoC or board vendor | on Linux, in the recovery image; code of AOSP |
| `getvar is-userspace` | `no`, or an error | `yes` |
| Physical partitions: `boot`, `vbmeta`, `misc` | yes | those that SELinux lets it write: `boot` yes, `vbmeta` no on Cuttlefish |
| Logical partitions: `system_a`, `vendor_a`... | no; can write `super` as a whole | yes: create, resize, flash, delete |
| The bootloader itself, `radio` | yes | depends on the partition table |
| `boot`, `flashing unlock`, `oem` | yes, `oem` depends on the vendor | refused; `oem` goes to the HAL of the vendor |
| `fetch`, `gsi`, `snapshot-update` | rare | yes |
| Network | rare | yes, port 5554, when the kernel has a driver |

: The two programs that answer to fastboot {#tbl-fb-two}

So the first command in a script asks which one is there. `fastboot reboot fastboot` and `fastboot reboot bootloader`
go from one to the other; `flashall` and `update` do it alone, as `fastboot-info.txt` orders.

`fastboot devices` lists the USB devices. A device on the network is never listed; name it: `fastboot -s
tcp:HOST getvar product`. `fastboot` reads the same `ANDROID_SERIAL` as adb, with priority to `FASTBOOT_DEVICE`. It has no
server, no wait command, and no state: when no device is there, it waits forever. In a script, always put it under `timeout`.

The bootloader of the virtual device, U-Boot, shows how incomplete an implementation can be. It has two slots, but no variable
`slot-count`, so `set_active` and `--slot` stop with `Device does not support slots`; the full name `init_boot_b` works, and fastbootd can
change the slot. It refuses `create-logical-partition`, `fetch`, and `gsi`, as in the table. And it reports a success for a partition that does not exist:

```text
$ fastboot flash nosuch init_boot.img
Warning: skip copying nosuch image avb footer (nosuch partition size: 0, ...).
Sending 'nosuch' (8192 KB)                         OKAY [  0.169s]
Writing 'nosuch'                                   OKAY [  0.046s]
```

On a new board, test this once. If the bootloader does the same, ask for `partition-size:NAME` before you write.

### Reading variables

`fastboot getvar NAME` prints one variable, `getvar all` all of them, on **stderr**. The useful ones, from the
fastbootd of the virtual device:

| Variable | Value here | Use |
|---|---|---|
| `product`, `hw-revision`, `variant` | `vsoc_x86_64_only`, `0`, `NA` | check that the images are for this board |
| `is-userspace` | `yes` | fastbootd or bootloader |
| `unlocked`, `secure` | `yes`, `yes` | may partitions be written; are signatures required |
| `current-slot`, `slot-count` | `a`, `2` | A/B |
| `has-slot:boot`, `slot-successful:a`, `slot-unbootable:a` | `yes`... | state of the slots |
| `partition-size:system_a`, `is-logical:system_a` | `0x47426000`, `yes` | does the image fit, where is it |
| `max-download-size` | `0x10000000` | larger images are sent in pieces |
| `max-fetch-size` | `0x10000000` | `fetch` exists |
| `super-partition-name`, `dynamic-partition` | `super`, `true` | logical partitions |
| `snapshot-update-status` | `none` | `snapshotted` or `merging`: an update is not finished |
| `security-patch-level`, `first-api-level` | `2026-12-05`, `37` | what the device runs |

: Variables of fastbootd, Android 17 {#tbl-fb-vars}

::: warning
A `getvar` that fails returns the status 0: `getvar:nosuch FAILED (remote: 'Unknown variable')` is a success for
the shell. Test the text, not the status:
`[ "$(fastboot getvar product 2>&1 | sed -n 's/^product: //p')" = opal ] || exit 1`
:::

### Writing images {#sec-fb-flash}

`flash PARTITION [FILE]` sends a file and writes it. Without a file, it takes the image of this name in
`$ANDROID_PRODUCT_OUT`. `flashall` writes all the images of that directory, `update FILE.zip` those of a package. The complete sequence for a device is
in [chapter 14](#sec-flash-workflows); these are the options that change it.

| Option | Effect |
|---|---|
| `-w` | erase `userdata` and `metadata`: the device starts as new |
| `--slot b`, `all`, `other` | slot to write; default: the current one |
| `--set-active[=b]`, `set_active b` | slot to start; the command also resets its state |
| `--skip-reboot`, `--skip-secondary` | stay in fastboot at the end; do not write the other slot |
| `-S 256M` | cut into sparse pieces of this size, for a bootloader with little memory or a bad cable |
| `--disable-verity`, `--disable-verification` | with `flash vbmeta`: change the flags of the image while it is sent |
| `--force` | continue despite a check: for instance, a name of slot that does not match |
| `--exclude-dynamic-partitions` | leave `super` alone |
| `--disable-super-optimization`, `--disable-fastboot-info` | write logical partitions one by one in fastbootd; ignore the list of tasks of the build |

: Options of the commands that write {#tbl-fb-options}

An image is refused if the board does not match. The archive of `update` contains `android-info.txt`, whose lines such as
`require board=opal` are compared with the variables. This protects you only if your build fills it in
(`TARGET_BOARD_INFO_FILE`), so do it for each new board.

**Logical partitions** exist only in fastbootd. The virtual device accepts this session; the third line shows that a
partition is resized to the image when it is flashed:

```text
$ fastboot create-logical-partition opal_a 4194304
Creating 'opal_a'                                  OKAY [  0.049s]
$ fastboot flash opal_a opal-test.img
Resizing 'opal_a'                                  OKAY [  0.013s]
Sending 'opal_a' (1024 KB)                         OKAY [  0.011s]
Writing 'opal_a'                                   OKAY [  0.107s]
$ fastboot delete-logical-partition opal_a
Deleting 'opal_a'                                  OKAY [  0.011s]
```

"Not enough space to resize partition" means that `super` is full, usually because the other slot, or a snapshot of an
update, uses it. Remedies, from soft to hard: `fastboot snapshot-update cancel`, delete the `_cow` partitions and those
of the other slot, or `fastboot wipe-super super_empty.img`, after which all the logical partitions must be written again.

**Try a kernel without writing it.** `fastboot boot boot.img` sends an image to memory and starts it; the next reboot forgets it. It
is the best tool of kernel development, when the bootloader allows it (fastbootd answers `Unrecognized command
boot`). The ramdisk of a GKI device comes from `init_boot` and `vendor_boot`, which stay those of the flash.

**Change one ramdisk.** `fastboot flash vendor_boot:dlkm ramdisk.img` reads the partition (`fetch`), replaces the fragment `dlkm`, and
writes the result. **Read a partition.** `fastboot fetch vendor_boot_a out.img` took 0.4 s for 64 MB. fastbootd
only gives `vendor_boot` and `super`; for the others, use `dd` as root from Android.

### Unlocking, and what is dangerous {#sec-fb-lock}

A locked bootloader writes nothing. The documented way to open it has three locks, and all are intentional
[@fb-locking]: the user enables "OEM unlocking" in the developer options, which sets `get_unlock_ability` to 1; then `fastboot flashing
unlock`; then a physical confirmation with the buttons. **All user data is erased**, so that a thief gains nothing.
`flashing unlock_critical` opens the partitions of the bootloader itself, and no product may be shipped in this state. Some vendors ask for a
code first (`oem unlock CODE`), others do not allow it at all.

The virtual device asks nothing: `flashing unlock` answers `OKAY`, restarts at once, and the data is gone:
`sys.boot.reason` says `reboot,factory_reset`.

| Command | Risk | Recovery |
|---|---|---|
| `getvar`, `devices`, `fetch`, `boot` | none | |
| `reboot`, `set_active` | the other slot may be empty | `set_active` back |
| `flash` of `system`, `vendor`, `boot` | Android does not start | flash again; the bootloader is intact |
| `-w`, `erase userdata`, `flashing unlock`, `flashing lock` | all data is lost | none |
| `erase metadata`, `erase misc` | snapshots, encryption, and bootloader messages are lost | flash all and `-w` |
| `wipe-super`, `flash super` | all the logical partitions are lost | flash all |
| `snapshot-update cancel` | the system may be unbootable | flash all |
| **`flashing lock` with your own images** | verified boot refuses the system, and unlocking may need the system | often none: check `get_unlock_ability` first |
| `flash bootloader`, `radio`, `erase` of `persist`, `efs`, or similar names | wrong image, or calibration and identities of the radio lost | mask ROM tools of the SoC; sometimes none |

: Danger of the commands of fastboot {#tbl-fb-danger}

Two habits save boards. Before anything else on a new board, copy the partitions that no build creates (calibration,
`persist`, keys): `adb exec-out su root dd if=/dev/block/by-name/persist bs=1M status=none > persist.img`. And never lock a
bootloader before the device has started twice with images signed by the key that it knows.

## Recipes {#sec-adb-recipes}

```bash
# Reflash the build of the tree, keep the data (see "When the data must be erased")
adb reboot bootloader && timeout 600 fastboot flashall

# One partition after a small change: sepolicy, a daemon of /vendor
m vendorimage && adb reboot fastboot && timeout 120 fastboot flash vendor && fastboot reboot

# Disable the checks for the development of a board (unlocked bootloader)
fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img

# Replace a library of the system without flashing
adb root && adb remount && adb push libopal.so /system/lib64/ && adb shell stop && adb shell start

# Save a partition
adb exec-out su root dd if=/dev/block/by-name/boot_a bs=1M status=none > boot_a.img

# Watch the boot from its first second
adb wait-for-device && adb logcat -b all -v monotonic | tee boot.log

# What did I install on this device?
adb shell pm list packages -3 -f -i

# Unlock the screen of a test device without a code, and keep it on while charging
adb shell 'wm dismiss-keyguard; svc power stayon true'
```

## When it does not work {#sec-adb-errors}

Look for the lowest layer that fails: cable and port (`lsusb`, `dmesg -w` while you plug), permission (`no permissions`), key
(`unauthorized`), adbd (`offline`), then the command.

| Message or symptom | Cause | Remedy |
|---|---|---|
| nothing in `lsusb` | charge-only cable, hub, port of the board in host mode | another cable, a port of the machine itself; the USB role in the device tree |
| in `lsusb`, not in `adb devices` | USB debugging off; the gadget has no adb function | developer options; on the board, `getprop sys.usb.state` must contain `adb` |
| `no permissions (user in plugdev group; are your udev rules wrong?)` | [udev](#sec-adb-udev) | correct the rule, plug again, `adb kill-server` |
| `device unauthorized` | new key, or expired after seven days | accept the dialog; without a screen, put the key in the build |
| `device offline` after a reboot, over TCP | the server keeps the old connection | `adb disconnect`, then `adb connect` |
| `more than one device/emulator` | | `-s`, or `ANDROID_SERIAL` |
| `server version doesn't match this client` | two versions of adb on the machine | keep one |
| `cannot connect to daemon`, `Address already in use` | port 5037 is taken, server of another user | `ss -ltnp sport = :5037` |
| `Read-only file system` | `push` to a system partition | `adb root`, `adb remount` |
| `Permission denied` although root | SELinux | look for `avc:` in `adb logcat -b all -d`; [chapter 49](#ch-selinux) |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | installed with another signature | `adb uninstall`: the data is lost |
| `error: closed` | adbd refuses the service, or has no shell to start | recovery without a shell; `adb features` |
| fastboot: `< waiting for any device >` | not in fastboot mode, or USB permission | `lsusb`; class `ff/42/03` |
| `FAILED (remote: 'Flashing is not allowed on locked devices')` | locked bootloader | [unlock](#sec-fb-lock) |
| `Invalid sparse file format at header magic` | a raw image is cut in pieces; only a remark | none |
| `No such file or directory` for a logical partition | you are in the bootloader, or the name has no slot | `fastboot reboot fastboot` |
| `No initialization message received` | nothing speaks fastboot at this address yet | wait; check the port 5554 |

: Errors and remedies {#tbl-adb-errors}

For the connection of Cuttlefish itself, and for its mode fastboot, see the README of `examples/cuttlefish`.

## The other tools of the workstation {#sec-adb-tools}

The [first table](#tbl-tools-aosp) contains the tools that AOSP provides. Most need neither a device nor the tree, and
several are in the packages of the distributions. The host package of Cuttlefish contains many of them ready to run:
`cvd.sh host TOOL` runs one of them on files, in a container without access to the device.

| Tool | Role | Where to get it |
|---|---|---|
| `aapt2` | compile and link resources, `aapt2 dump badging app.apk` | build-tools, Maven, Debian |
| `apksigner` | sign and verify APK files: `apksigner verify --print-certs -v` | build-tools, Debian |
| `zipalign` | align the files of an APK; `-c -P 16 -v 4` checks 16 KB pages | build-tools, Debian |
| `d8`, `r8` | from class files to DEX, with shrinking | build-tools, Maven |
| `dexdump` | print a DEX file: `dexdump -d -l plain` | build-tools |
| `apkanalyzer` | sizes, DEX references, comparison of two APK files | command-line tools |
| `sdkmanager`, `avdmanager`, `android` | packages of the SDK, virtual devices | command-line tools, see [chapter 16](#ch-sdk) |
| `emulator` | the emulator of the SDK | SDK repository |
| `ndk-stack`, `llvm-symbolizer`, `simpleperf` | symbols of a native crash, profiles | NDK |
| `lldb`, `lldbclient.py` | native debugger; the script starts everything for you | NDK; the tree |
| `avbtool` | create and verify `vbmeta`, footers, hash trees | tree; a single Python file |
| `mkbootimg`, `unpack_bootimg` | create and open `boot`, `vendor_boot`, `init_boot` | tree, Debian `mkbootimg` |
| `simg2img`, `img2simg` | sparse to raw images and back | tree, Debian `android-sdk-libsparse-utils` |
| `lpdump`, `lpmake`, `lpunpack` | read, create, open `super` | tree |
| `deapexer` | list and extract an APEX | tree |
| `perfetto`, `trace_processor` | capture and query traces | perfetto.dev, tree |

: Tools of AOSP for a workstation, all under open-source licenses in source form {#tbl-tools-aosp}

The next ones come from other projects. "Official" means maintained by Google.

| Tool | Role | License | Official |
|---|---|---|---|
| scrcpy | screen, sound, and control of the device in a window, by adb; nothing to install on the device | Apache 2.0 | no |
| bundletool | APK files from an Android App Bundle, and their installation | Apache 2.0 | yes |
| jadx | DEX to readable Java | Apache 2.0 | no |
| smali, baksmali | assembler and disassembler of DEX | BSD | moved out of AOSP; Google keeps a copy |
| Apktool | decode and rebuild the resources of an APK | Apache 2.0 | no |
| pidcat | `logcat` of one package in color | Apache 2.0 | no |
| payload-dumper-go | extract the images from the `payload.bin` of an OTA | Apache 2.0 | no |
| gnirehtet | give the network of the workstation to the device through adb | Apache 2.0 | no |
| Cuttlefish host packages | virtual devices ([chapter 14](#ch-running)) | Apache 2.0 | yes |

: Tools of other projects {#tbl-tools-others}

`scrcpy` deserves a line of its own: `scrcpy --max-size 1024 --record demo.mp4` replaces the
pair `screenrecord` and `pull`, and records the sound, and `scrcpy --otg` makes the workstation a USB keyboard and mouse for a
device whose adb is off.

When nothing answers any more, neither adb nor fastboot, the ROM of the SoC still has a loader. Each
vendor has its own protocol and tool.

| SoC or brand | Mode | Tool on Linux | Origin |
|---|---|---|---|
| Qualcomm | EDL, "9008" | `edl` (bkerler), needs a signed programmer file | community, GPL 3 |
| MediaTek | BROM, preloader | `mtkclient` (bkerler); SP Flash Tool | community, GPL 3; vendor, closed |
| Rockchip | maskrom, loader | `rkdeveloptool`; `upgrade_tool` | vendor, GPL 2; vendor, closed |
| NXP i.MX | serial download | `uuu` (mfgtools) | vendor, BSD |
| Allwinner | FEL | `sunxi-fel` (package `sunxi-tools`) | community, GPL 2 |
| Samsung phones | download mode | Heimdall; Odin is for Windows | community, MIT; vendor, not published officially |
| TI Sitara, ST, others | DFU | `dfu-util` | community, GPL 2 |

: Tools for the lowest level, below fastboot {#tbl-tools-soc}

They write without any check of what they write. Read the manual of the board before, and use them only on
devices that you own or are paid to repair.

::: exercises
1. Run `make check` in `examples/10b-adb`. Then remove `</dev/null` from the functions `devices` and `each` of `adbkit.sh`, and call `adbkit.sh each` inside a `while read` loop. What
   happens, and why?
2. Print the exit status of `false` on the device through `adb shell`, `adb shell -x`, and `adb exec-out`. Which function
   of `packages/modules/adb/client/commandline.cpp` receives the status in the first case?
3. Copy `/system/etc` of the device with `adb pull` and with `adbkit.sh save`. Compare dates, modes, owners, and links.
4. Write `flash-safe.sh PRODUCT IMAGE_DIR`, which refuses to continue unless `product`, `unlocked`, and the size of each
   partition are right. Test it on the output of `getvar all` saved in a file.
5. Forward a local port to `tcp:7000`, start `toybox nc -p 7000 -L cat` on the device, and measure the time of 1000 exchanges
   of one byte. Compare with a file sent by `adb push`.
6. Start the server with `ADB_TRACE=packets adb server nodaemon` and run `adb shell true`. Identify the messages of [chapter 14](#ch-running).
7. On the second virtual device (`CVD_NUM=2`), run `adb remount`, modify a file of `/system/etc`, reboot, and find where the modification is stored. Return to the
   original state.
8. For your own product, write the page "what to do when it does not start": the mode reached by each combination of buttons, the command that
   repairs it, and what the user loses.
:::
