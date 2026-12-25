---
title: init.rc and properties
subtitle: scripts of init, services, system properties
version: Android 17, December 2026
number: 8
size: 8.2
---

## Where

| Path | Meaning |
|---|---|
| `/system/etc/init/hw/init.rc` | first; imports `init.$(zygote).rc`, `/vendor/etc/init/hw/init.HARDWARE.rc` |
| `/PARTITION/etc/init/*.rc` | then `system`, `system_ext`, `vendor`, `odm`, `product` |
| `/apex/*/etc/*.rc` | when the modules are mounted |
| `init_rc: ["opald.rc"]` | in `Android.bp`: installed with the program |

> Commands of vendor scripts run in the domain `vendor_init`: they cannot touch the files of the platform.

## Actions

```
on early-init | init | early-fs | fs | post-fs | late-fs
on post-fs-data            # /data is mounted
on zygote-start
on boot                    # classes hal and core
on property:sys.boot_completed=1
on property:a.b=*          # each time a.b is set
on boot && property:ro.debuggable=1
    mkdir /data/vendor/opal 0770 opal opal
    write /sys/class/opal/level 3
    setprop vendor.opal.ready 1
```

| Trigger | Meaning |
|---|---|
| event | executed once, in the order of the files |
| property | tested at the end of `boot`, then at each write |
| `trigger NAME` | adds an event to the queue |
| `shutdown`, `charger` | before a stop; started by the charger |

## Commands

| Command | Meaning |
|---|---|
| `mkdir PATH [MODE] [USER] [GROUP]` | also `encryption=Require`, `key=ref`, in `/data` |
| `write PATH TEXT`, `copy SRC DST` | `write` creates the file |
| `chmod MODE F`, `chown USER GROUP F` | `symlink TARGET LINK`, `rm`, `rmdir` |
| `restorecon PATH`, `restorecon_recursive` | labels |
| `mount TYPE DEV DIR [FLAGS]` | `mount_all [FSTAB] [--early\|--late]`, `umount` |
| `swapon_all [FSTAB]`, `insmod PATH` | swap (zram); a kernel module |
| `start S`, `stop S`, `restart S`, `enable S` | services |
| `class_start C`, `class_stop`, `class_restart` | groups of services |
| `interface_start aidl/NAME` | the service that offers this interface |
| `exec [LABEL [USER [GROUP...]]] -- CMD` | runs and waits; `exec_background` does not |
| `exec_start SERVICE` | starts a oneshot service and waits |
| `setprop NAME VALUE`, `export NAME VALUE` | property; environment of the services |
| `wait PATH [SECONDS]` | default 5 s; `wait_for_prop NAME VALUE` |
| `setrlimit nofile 32768 32768` | also an option of a service, `rlimit` |
| `loglevel 7`, `bootchart start` | debugging |

> No shell: no `*`, no `|`, no `>`. For more, write a program or `exec -- /system/bin/sh -c "..."`. The expansion is `${ro.hardware}` or `${a.b:-default}`.

## Services

```
service vendor.opald /vendor/bin/opald --bus spi
    class hal
    user opal
    group opal input
    capabilities SYS_NICE
    interface aidl org.example.opal.IOpal/default
    socket opald stream 0660 system opal
    task_profiles ServiceCapacityLow
    shutdown critical
```

| Option | Meaning |
|---|---|
| `class NAME...` | `early_hal hal core main late_start`; `default` if absent |
| `user`, `group`, `capabilities` | without them: root, with everything |
| `seclabel u:r:opald:s0` | if the label of the file does not give the domain |
| `oneshot` | not started again when it exits |
| `disabled` | started only by name |
| `critical [window=MIN] [target=T]` | 4 crashes in 4 minutes: restart in `bootloader` |
| `reboot_on_failure REASON` | restart if it exits with an error |
| `restart_period 5`, `timeout_period 60` | seconds between two starts; maximum duration |
| `onrestart restart OTHER` | command at each restart |
| `socket NAME TYPE MODE [USER GROUP]` | `/dev/socket/NAME`, read with `android_get_control_socket()` |
| `file PATH r\|w\|rw` | opened by init, passed to the program |
| `oom_score_adjust -500`, `priority -4` | memory and CPU; `ioprio rt 4` |
| `namespace mnt`, `enter_namespace net P` | isolation |
| `memcg.limit_percent`, `rlimit` | limits |
| `override` | replaces a service of the same name |
| `updatable` | may be replaced by an APEX |
| `stdio_to_kmsg`, `sigstop` | output to `dmesg`; stop before `exec()` for a debugger |

## Control

| Command | Meaning |
|---|---|
| `start S`, `stop S` | root; without a name: the framework |
| `setprop ctl.restart S` | also `ctl.start`, `ctl.stop`, `ctl.interface_start` |
| `getprop init.svc.S` | `running stopped stopping restarting` |
| `init.svc_debug_pid.S` | PID, on debug builds |
| `ro.boottime.S` | date of the first start, in ns |
| `dmesg \| grep "init: "` | errors of the scripts, exits of the services |
| `host_init_verifier -p PASSWD FILE` | checks a script; the build does it |

## Properties

| Command | Meaning |
|---|---|
| `getprop [NAME [DEFAULT]]` | `-Z` SELinux types, `-T` kinds of values |
| `setprop NAME VALUE` | at most 91 bytes, except `ro.` |
| `GetProperty("a.b", "")` | C++, `<android-base/properties.h>` |
| `WaitForProperty("a.b", "1", 5s)` | without a polling loop |
| `SystemProperties.get("a.b")` | Java, platform only |
| `sysprop_library` | typed access, generated from `.sysprop` |

| Prefix | Meaning |
|---|---|
| `ro.` | written once |
| `persist.` | kept in `/data/property` |
| `next_boot.` | the value takes effect at the next boot |
| `ro.boot.` | from the bootloader: bootconfig or command line |
| `ctl.`, `sys.powerctl` | orders to init: service; `reboot,recovery`, `shutdown` |
| `vendor.`, `ro.vendor.`, `persist.vendor.` | names of the vendor |
| `debug.`, `log.tag.` | the shell may write them |

| File | Meaning |
|---|---|
| `/PARTITION/etc/build.prop` | `PRODUCT_SYSTEM_PROPERTIES`, `PRODUCT_VENDOR_PROPERTIES`... |
| `property_contexts` | `vendor.opal. u:object_r:vendor_opal_prop:s0 prefix string` |

## fstab

```
system /system erofs ro wait,slotselect,avb=vbmeta_system,
       logical,first_stage_mount
/dev/block/by-name/userdata /data f2fs noatime,nosuid,nodev
       latemount,wait,check,fileencryption=...,checkpoint=fs
```

`fstab.HARDWARE` in the vendor ramdisk and in `/vendor/etc`. Fields: device, directory, type, mount options, flags (each entry is one line).

## ueventd.rc

| Line | Meaning |
|---|---|
| `/dev/opal* 0660 opal opal` | mode, user, group of a file of `/dev` |
| `/sys/class/leds/* brightness 0664 system system` | of an attribute of `/sys` |
| `firmware_directories /vendor/firmware/` | where the kernel finds firmware |
