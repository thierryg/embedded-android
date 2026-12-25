---
title: device shell
subtitle: am, pm, cmd, dumpsys, wm, settings, svc, input
version: Android 17, December 2026
number: 4
size: 8.2
---

## am: activities, services, processes

| Command | Meaning |
|---|---|
| `am start -n PKG/.Activity` | start; `-W` waits and prints the times; `-S` stops it first |
| `am start -a android.intent.action.VIEW -d URL` | by action and data |
| `am start -D -n COMP` | wait for a debugger |
| `am start --display 1 --user 10 -n COMP` | on another display, for another user |
| `am start-foreground-service -n COMP` | also `start-service`, `stop-service` |
| `am broadcast -a ACTION -p PKG` | also `-n COMP` |
| `am force-stop PKG` | stop; alarms and jobs are cancelled |
| `am stop-app PKG`, `am kill PKG` | softer; `kill`: only if in the background |
| `am crash PKG`, `am hang` | test the handling of a crash, of a frozen system |
| `am instrument -w PKG/RUNNER` | run tests; `-e class PKG.Class#method` |
| `am freeze PROC`, `unfreeze`, `isfrozen` | freezer |
| `am dumpheap PROC FILE` | Java heap; `-n` native, `-g` GC first |
| `am profile start PROC FILE` | method trace; `profile stop PROC` |
| `am set-debug-app -w PKG` | always wait for a debugger; `clear-debug-app` |
| `am set-standby-bucket PKG rare` | `active working_set frequent rare restricted` |
| `am send-trim-memory PROC RUNNING_LOW` | `onTrimMemory()` |
| `am switch-user 10`, `get-current-user` | also `start-user`, `stop-user` |
| `am restart` | restart the framework |
| `am get-config`, `am stack list` | configuration; tasks |
| `am monitor` | wait for crashes and ANR |
| `am package-importance PKG` | foreground, visible, cached... |
| `am get-standby-bucket PKG` | 10 active, 20 working set, 30 frequent, 40 rare, 45 restricted |

Data of an intent: `--es K text`, `--ei K 5`, `--ez K true`, `--el K 7`, `--eu K URI`, `-f FLAGS`, `-c CATEGORY`, `-t MIME`.

## pm: packages, permissions, users

| Command | Meaning |
|---|---|
| `pm list packages -3 -f -U` | `-3` third party, `-s` system, `-d` disabled, `-i` installer, `-f` file, `-U` UID |
| `pm list packages --apex-only` | also `--show-versioncode` |
| `pm path PKG`, `pm dump PKG` | files; everything about it |
| `pm install -r -g FILE` | also `install-create`, `-write`, `-commit` |
| `pm uninstall --user 0 PKG` | remove for one user, keep in the image |
| `pm install-existing PKG` | bring it back |
| `pm clear PKG` | erase the data; `--cache-only` |
| `pm disable-user --user 0 PKG` | also `enable`, `suspend`, `hide` (root) |
| `pm grant PKG PERM`, `revoke` | runtime permission |
| `pm list permissions -g -d -u` | dangerous ones, by group |
| `pm get-privapp-permissions PKG` | list of allowed privileged permissions |
| `pm resolve-activity --brief -a ACT` | who answers an intent; also `query-services` |
| `pm list features`, `libraries` | hardware and software; shared libraries |
| `pm compile -m speed -f PKG` | dex2oat now; `-r bg-dexopt` |
| `pm art dump PKG` | state of the compilation |
| `pm create-user NAME`, `remove-user ID` | also `list users` |
| `pm trim-caches 1G` | free space |

## wm, screen

| Command | Meaning |
|---|---|
| `wm size [WxH\|reset]` | read or force; also `-d DISPLAY` |
| `wm density [DPI\|reset]` | read or force the density |
| `wm user-rotation lock 1` | 0 to 3; `free` |
| `wm dismiss-keyguard` | leave the lock screen |
| `cmd uimode night yes` | dark theme |
| `cmd statusbar expand-notifications` | also `expand-settings`, `collapse` |
| `cmd overlay list`, `enable PKG` | runtime overlays |
| `dumpsys SurfaceFlinger --display-id` | physical displays |
| `screencap -d ID -p FILE.png` | screenshot; `-a`: all displays |
| `uiautomator dump /sdcard/ui.xml` | tree of what is displayed |

## settings, flags, properties

| Command | Meaning |
|---|---|
| `settings list global` | `system`, `secure`, `global` |
| `settings get secure KEY`, `put`, `delete` | `--user ID` |
| `device_config list NS` | flags of modules; `put NS KEY VALUE`, `override` |
| `aflags list`, `enable PKG.flag` | aconfig flags (root) |
| `getprop [NAME]`, `setprop NAME VALUE` | `getprop -Z` prints the SELinux types |
| `cmd locale set-app-locales PKG --locales fr` | language of one application |

## svc, input, content

| Command | Meaning |
|---|---|
| `svc power stayon true` | screen on when plugged; `usb`, `ac` |
| `svc power shutdown`, `reboot REASON` | clean stop, by the framework |
| `svc usb setFunctions mtp` | also `rndis`, `midi`, `ncm`; `getFunctions` |
| `svc wifi enable`, `svc data disable` | Wi-Fi; mobile data |
| `svc nfc enable`, `svc bluetooth disable` | other radios |
| `input tap X Y`, `text WORD` | `%s` is a space |
| `input swipe X1 Y1 X2 Y2 300` | duration in ms; also `draganddrop` |
| `input keyevent HOME` | `BACK POWER WAKEUP SLEEP APP_SWITCH MENU` |
| `input keycombination POWER VOLUME_DOWN` | keys held together |
| `getevent -lt`, `sendevent` | raw events (`/dev/input`) |
| `content query --uri content://settings/global` | also `insert update delete call read write` |
| `monkey -p PKG -v 500` | 500 random events |
| `cmd vibrator_manager synced oneshot 200` | vibrate |
| `ime list -s`, `ime set ID` | input methods |

## dumpsys: state of a service

| Command | Meaning |
|---|---|
| `dumpsys -l`, `cmd -l` | names of the services |
| `dumpsys SERVICE -h` | options of its dump |
| `-t 30`, `--proto`, `--pid`, `--thread` | timeout; binary; process; threads |
| `dumpsys activity activities` | also `processes services broadcasts top oom` |
| `dumpsys activity service PKG/.Svc` | `dump()` of a service; `provider` too |
| `dumpsys window displays` | also `windows`, `policy` |
| `dumpsys package PKG` | permissions, versions, signatures, dexopt |
| `dumpsys meminfo PKG`, `gfxinfo PKG` | memory; frames |
| `dumpsys power`, `alarm`, `jobscheduler` | wake locks; alarms; jobs |
| `dumpsys batterystats --reset` | then use, then `dumpsys batterystats` |
| `dumpsys connectivity`, `wifi`, `netpolicy` | networks |
| `dumpsys media.audio_flinger` | also `media_session`, `media.camera` |
| `dumpsys notification`, `user`, `input` | posted notifications; users; input devices |

## cmd: more services with commands

| Command | Meaning |
|---|---|
| `cmd SERVICE help` | the list, different for each |
| `cmd appops get PKG`, `set PKG OP ignore` | `allow ignore deny default` |
| `cmd deviceidle force-idle deep` | Doze now; `unforce`; `whitelist +PKG` |
| `cmd jobscheduler run -f PKG ID` | run a job now |
| `cmd battery unplug`, `set level 5`, `reset` | also `dumpsys battery` |
| `cmd thermalservice override-status 3` | `reset` |
| `cmd wifi connect-network SSID wpa2 PASS` | also `status`, `list-networks` |
| `cmd connectivity airplane-mode enable` | alone: prints the state |
| `cmd notification post TAG TEXT` | `allow_listener COMP` |
| `cmd role add-role-holder ROLE PKG` | default applications |
| `cmd package bg-dexopt-job` | background compilation now |
| `cmd testharness enable` | **erases the device**, ready for tests |
