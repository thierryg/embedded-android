---
title: adb
subtitle: talk to a device that runs Android or the recovery
version: Android 17, December 2026
number: 1
size: 8.2
---

## Which device

| Command | Meaning |
|---|---|
| `adb devices -l` | serial, state, product, transport_id |
| `adb -s SERIAL cmd` | this device; also a TCP address `host:port` |
| `adb -t ID cmd` | by transport_id, unique even if two serials are equal |
| `adb -d cmd`, `adb -e cmd` | the only USB device; the only TCP one |
| `export ANDROID_SERIAL=x` | default device, for adb and fastboot |
| `adb get-state` | `device`, `offline`, `recovery`, `sideload`... |
| `adb wait-for-device` | adbd answers; the boot may not be finished |
| `adb wait-for-disconnect` | before waiting for the next boot |
| `adb wait-for-usb-recovery` | form: `wait-for[-TRANSPORT]-STATE` |
| `adb reconnect` | also `reconnect device`, `reconnect offline` |

> `unauthorized`: accept the dialog on the screen. `no permissions`: udev rule. `offline`: `adb reconnect offline`, or `disconnect` then `connect`.

## Without a cable

| Command | Meaning |
|---|---|
| `adb pair HOST:PORT CODE` | once, with the port and the code of "Pair device" |
| `adb pair --qr` | the phone scans a code of the terminal (37.0.3) |
| `adb connect HOST[:PORT]` | default port 5555; wireless debugging shows its own |
| `adb disconnect [HOST:PORT]` | one, or all |
| `adb tcpip 5555` | adbd listens on TCP, without encryption |
| `adb usb` | back to USB |
| `adb mdns check`, `mdns services` | is discovery possible; what is visible |
| `adb -L tcp:HOST:5037 cmd` | use the server of another machine; also `-H`, `-P` |

## Files

| Command | Meaning |
|---|---|
| `adb push FILE... DIR/` | the mode is kept |
| `adb push DIR/. TARGET` | contents of a directory, even if TARGET exists |
| `adb push --sync DIR TARGET` | only what changed |
| `adb pull -a PATH [LOCAL]` | -a: keep date and mode |
| `-z lz4`, `-Z`, `-n` | compression (any, none, brotli, lz4, zstd); none; dry run |
| `adb sync [vendor]` | send the outputs of the build; `-l` only lists |
| `adb exec-out "tar -C DIR -cf - ." > x.tar` | a directory with owners and links |
| `adb exec-in "cat > PATH" < file` | write standard input to the device |

## Applications

| Command | Meaning |
|---|---|
| `adb install app.apk` | an update is accepted; -r is the default |
| `adb install -g`, `-t`, `-d` | grant permissions; allow testOnly; older version |
| `adb install --user ID`, `--abi ABI` | one user; force the ABI |
| `adb install-multiple base.apk split.apk` | one application, several files; `-p` partial |
| `adb install-multi-package a.apk b.apex` | several packages, atomic |
| `adb install --no-incremental` | also `--incremental`, `--streaming`, `--no-streaming` |
| `adb uninstall [-k] PACKAGE` | -k: keep the data |
| `adb shell pm path PACKAGE` | its files, for `adb pull` |

## Shell

| Command | Meaning |
|---|---|
| `adb shell` | terminal; `~.` closes it when it hangs |
| `adb shell CMD` | returns the exit status; bytes intact |
| `adb shell -n CMD` | do not read stdin: necessary in a loop |
| `adb shell -t CMD`, `-tt` | with a terminal; ends of line become CR LF |
| `adb shell -x CMD` | old protocol: status always 0, stderr mixed |
| `adb exec-out CMD > file` | raw output; status always 0 |
| `adb shell su root CMD` | one command as root (root) |
| `adb shell run-as PACKAGE CMD` | as a debuggable application |

> The words are joined and parsed again on the device: `adb shell "ls '/sdcard/my file'"`.

## Ports

| Command | Meaning |
|---|---|
| `adb forward tcp:8080 tcp:80` | port of the PC to port of the device |
| `adb forward tcp:0 localabstract:NAME` | a free port; its number is printed |
| `adb reverse tcp:8000 tcp:8000` | port of the device to port of the PC |
| `--list`, `--remove X`, `--remove-all` | after `forward` or `reverse` |
| `--no-rebind` | error if the port is already forwarded |
| `tcp: localabstract: localreserved:` `localfilesystem: vsock: dev: jdwp:` | kinds of addresses |

## Logs, reports, screen

| Command | Meaning |
|---|---|
| `adb logcat [OPTIONS]` | see the card logcat |
| `adb bugreport [DIR]` | complete report, about a minute, 10 MB or more |
| `adb exec-out screencap -p > a.png` | screenshot |
| `adb shell screenrecord /sdcard/a.mp4` | 3 minutes by default; `--time-limit 0`: none |
| `adb jdwp` | processes that accept a Java debugger; never returns |
| `adb forward tcp:8700 jdwp:PID` | then `jdb -attach localhost:8700` |

## Root and system partitions

| Command | Meaning |
|---|---|
| `adb root`, `adb unroot` | restart adbd as root; userdebug and eng only |
| `adb remount [-R]` | overlays on the system partitions; -R reboots if needed (status 255) |
| `adb disable-verity`, `enable-verity` | then reboot; needs an unlocked device |
| `adb shell stop`, `adb shell start` | stop and start the framework (root) |

## Reboot

| Command | Meaning |
|---|---|
| `adb reboot` | restart Android |
| `adb reboot bootloader` | fastboot of the bootloader |
| `adb reboot fastboot` | fastbootd, for logical partitions |
| `adb reboot recovery` | recovery |
| `adb reboot sideload` | then `adb sideload ota.zip`; `sideload-auto-reboot` |
| `adb rescue getprop`, `install F` | in the rescue mode; `wipe userdata` |

## Server

| Command | Meaning |
|---|---|
| `adb start-server`, `kill-server` | port 5037, log `/tmp/adb.UID.log` |
| `adb server nodaemon` | in the foreground |
| `adb server-status`, `features` | backends in use; what the device can do |
| `adb attach SERIAL`, `detach SERIAL` | take or release a USB device |
| `adb track-devices` | list again at each change |
| `adb keygen FILE` | new pair of keys; default `~/.android/adbkey` |
| `adb emu CMD` | console of the emulator |

## Environment

| Variable | Meaning |
|---|---|
| `ADB_TRACE=all` | also `adb,usb,transport,packets,auth,mdns` |
| `ADB_VENDOR_KEYS` | more private keys, or directories of keys |
| `ADB_SERVER_SOCKET` | like `-L` |
| `ADB_INSTALL_DEFAULT_INCREMENTAL=0` | no incremental installation |
| `ADB_LIBUSB`, `ADB_MDNS`, `ADB_USB`, `ADB_EMU` | 0: disable this part |
| `ANDROID_LOG_TAGS` | default filter of logcat |

## In a script

```
p() { adb shell getprop sys.boot_completed </dev/null; }
until [ "$(p 2>/dev/null)" = 1 ]; do sleep 1; done

adb devices | awk '$2 == "device" {print $1}' |
while read -r s; do adb -s "$s" shell id </dev/null; done

adb shell 'set -o pipefail; cat /x | head' || echo failed
```
