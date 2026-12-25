---
title: logcat and logs
subtitle: read, filter, and write the logs of the system
version: Android 17, December 2026
number: 3
size: 8.2
---

## Read

| Command | Meaning |
|---|---|
| `adb logcat` | follow main, system, crash, kernel |
| `adb logcat -d` | print and stop |
| `adb logcat -b all` | `main system radio events crash kernel security` |
| `adb logcat -b crash -d` | only the crashes |
| `adb logcat -t 500` | last 500 lines, then stop |
| `adb logcat -T 500` | last 500 lines, then follow |
| `adb logcat -t '12-24 17:15:00.000'` | since a date; also with a year, or epoch seconds |
| `adb logcat -L` | log of before the last reboot, from pstore |
| `adb logcat -c` | erase; with `-b` |
| `adb logcat -m 1 -e REGEX` | wait for one line, then stop |

## Filter

| Option | Meaning |
|---|---|
| `TAG:P ...` | priority P and above for this tag |
| `-s TAG` | only this tag; the same as `'*:S' TAG` |
| `'*:W'` | warnings and errors of everybody |
| `--pid=PID` | one process: `--pid=$(adb shell pidof -s NAME)` |
| `--uid=UID[,UID]` | one application: `pm list packages -U NAME` |
| `-e REGEX` | text of the message |
| `ANDROID_LOG_TAGS` | default filter |

Priorities: `V` verbose, `D` debug, `I` info, `W` warning, `E` error, `F` fatal, `S` silent.

## Format

| Option | Meaning |
|---|---|
| `-v threadtime` | date, PID, TID, priority, tag: the default |
| `-v brief`, `long`, `process`, `raw`, `tag`, `thread`, `time` | other forms; `raw`: the message only |
| `-v color` | added to a form: `-v threadtime,color` |
| `-v uid`, `usec`, `year`, `zone` | more fields |
| `-v epoch`, `-v monotonic` | other clocks; `monotonic` compares with dmesg |
| `-v descriptive` | names of the fields of the buffer `events` |
| `-D` | lines between buffers |
| `-B`, `--proto` | binary forms |

## Buffers

| Command | Meaning |
|---|---|
| `logcat -g` | sizes and use |
| `logcat -G 16M [-b main]` | change the size until the reboot |
| `setprop persist.logd.size 16M` | keep it; also `persist.logd.size.main` (root) |
| `logcat -S` | who writes the most, by UID, PID, tag |
| `logcat -p`, `-P '~1000/!'` | rules of what is removed first |
| `logcat -f FILE -r 1024 -n 8` | on the device, 8 files of 1 MB in turn |

## Level of a tag

| Property | Meaning |
|---|---|
| `setprop log.tag.TAG D` | level of `Log.isLoggable()` for this tag |
| `setprop persist.log.tag.TAG D` | the same, after a reboot too |
| `setprop log.tag W` | default level of all tags |
| `getprop \| grep log.tag` | what is set |

> logcat shows nothing for a tag? Look at `log.tag.TAG`, the level compiled in the program, and the buffer.

## Write

| How | Meaning |
|---|---|
| `log -p i -t opal "text"` | from the shell; `-b system` |
| `ALOGI("x=%d", x)` | platform C and C++, with `#define LOG_TAG`, `liblog` |
| `LOG(INFO) << x;` | `libbase` |
| `__android_log_print(ANDROID_LOG_INFO, TAG, "x")` | NDK, `-llog` |
| `Log.i(TAG, "x")`, `Slog.i(TAG, "x")` | applications; `system_server`, buffer `system` |
| `log::info!("x={x}")` | Rust, with `android_logger` or `logger` |
| `stdio_to_kmsg`, `logwrapper CMD` | output of an init service, or of any command |
| `printk`, `/dev/kmsg` | kernel; read `dmesg` |

## Other logs of the device

| Place | Meaning |
|---|---|
| `dmesg -w`, `dmesg -T` | kernel (root) |
| `/sys/fs/pstore/console-ramoops-0` | kernel log before the crash (root) |
| `/data/tombstones/` | native crashes; text and `.pb` (root) |
| `/data/anr/` | stacks of applications that do not answer (root) |
| `dumpsys dropbox [--print] [TAG]` | crashes, ANR, WTF kept over reboots |
| `dumpsys activity exit-info [PACKAGE]` | why the processes died |
| `/data/misc/bootstat/`, `sys.boot.reason` | reasons and times of the boots |
| `/data/misc/recovery/last_log` | last run of the recovery (root) |
| `/data/misc/update_engine_log/` | updates (root) |
| `/metadata/ota/`, `snapshotctl dump` | state of Virtual A/B (root) |

## bugreport

| Command | Meaning |
|---|---|
| `adb bugreport [DIR]` | zip with dumpstate, logs, traces, tombstones |
| `am bug-report --progress` | ask from the device, as the user does |
| `bugreportz -p` | progress; prints the path at the end |
| `unzip -p bugreport*.zip 'bugreport-*.txt'` | main text: search `------ ` for the sections |

> A bug report contains accounts, networks, and serial numbers: treat it as private data.

## Words to search

| Text | Meaning |
|---|---|
| `FATAL EXCEPTION`, `AndroidRuntime` | Java crash, with its stack |
| `F DEBUG`, `Fatal signal`, `*** ***` | native crash |
| `ANR in` | application blocked; load and cause follow |
| `avc:` | denial of SELinux; also in dmesg |
| `am_proc_died`, `am_kill`, `lowmemorykiller` | who was killed, and why (buffer events) |
| `Watchdog`, `*** WATCHDOG KILLING` | `system_server` blocked |
| `boot_progress_` | steps of the boot (events) |
| `init: Service ... exited`, `Received sys.powerctl` | init |
| `binder: ... transaction failed` | kernel, Binder |
