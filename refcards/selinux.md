---
title: SELinux
subtitle: read a denial, write a rule, test it
version: Android 17, December 2026
number: 9
size: 8.2
---

## See

| Command | Meaning |
|---|---|
| `getenforce` | `Enforcing` or `Permissive` |
| `ls -Z F`, `ps -AZ`, `id -Z` | label of a file, of processes, of the shell |
| `getprop -Z NAME` | type of a property |
| `cat /proc/PID/attr/current` | domain of a process (root) |
| `dmesg \| grep avc:` | denials, before logd and after (root) |
| `logcat -b events -d \| grep avc` | denials of services and properties |
| `logcat -d \| grep avc:` | with the name of the process |

## Read a denial

```
avc:  denied  { read } for  comm="opald" name="level"
  dev="sysfs" ino=4211 scontext=u:r:opald:s0
  tcontext=u:object_r:sysfs:s0 tclass=file permissive=0
```

| Field | Meaning |
|---|---|
| `{ read }` | what was attempted |
| `comm`, `name`, `path`, `dev`, `ino` | who, on what: `find /sys -inum 4211` |
| `scontext` | the domain that asks |
| `tcontext` | the type of the object |
| `tclass` | `file dir chr_file sock_file binder service_manager property_service`... |
| `permissive=1` | allowed all the same |
| `app=` | package of the application |

The rule would be `allow opald sysfs:file read;`. Here it is wrong: a type as wide as `sysfs` gives everything. Give a type of its own to the file.

## Which correction?

| Case | Meaning |
|---|---|
| target is `unlabeled`, `default_prop`, `sysfs`, `device` | a label is missing: `*_contexts`, then `restorecon` or reboot |
| source is `init` | the program has no domain: `init_daemon_domain()` |
| source is `untrusted_app` | the application must use a service, not the file |
| `dac_override` | wrong user or mode of the file, not SELinux |
| a `neverallow` stops the build | the design is not allowed: change it |
| harmless and useless | `dontaudit opald x:file getattr;` |

## Write

```
# opald.te
type opald, domain;
type opald_exec, exec_type, vendor_file_type, file_type;
init_daemon_domain(opald)
hal_server_domain(opald, hal_opal)
allow opald opal_device:chr_file rw_file_perms;
allow opald sysfs_opal:file r_file_perms;
set_prop(opald, vendor_opal_prop)
```

| Element | Meaning |
|---|---|
| `type T, ATTRIBUTE...;` | `domain`, `file_type`, `dev_type`, `sysfs_type fs_type`, `data_file_type` |
| `attribute A;`, `typeattribute T A;` | group of types |
| `allow SOURCE TARGET:CLASS { PERMS };` | `self`, `~`, `{ a b -c }` |
| `neverallow ...` | checked by the build and by CTS |
| `allowxperm S T:chr_file ioctl { 0x4f01 };` | which ioctls |
| `type_transition S T:dir N "name";` | label of what is created |
| `` userdebug_or_eng(`...') `` | only in debug builds |

## Macros

| Macro | Meaning |
|---|---|
| `r_file_perms`, `rw_file_perms`, `create_file_perms` | files; `r_dir_perms`, `rw_dir_perms`, `create_dir_perms` |
| `r_dir_file(D, T)` | read a directory and its files |
| `init_daemon_domain(D)` | init starts it in this domain; needs `D_exec` |
| `domain_auto_trans(A, B_exec, B)` | A starts B |
| `binder_use(D)`, `binder_call(C, S)` | talk to servicemanager; C calls S |
| `add_service(D, T)` | register a name; `allow C T:service_manager find;` |
| `hal_attribute(x)`, `hal_attribute_service(hal_x, T)` | declare a HAL |
| `hal_server_domain(D, hal_x)` | also `hal_client_domain(C, hal_x)` |
| `get_prop(D, T)`, `set_prop(D, T)` | properties |
| `vendor_internal_prop(T)` | also `vendor_restricted_prop`, `system_public_prop`... |
| `unix_socket_connect(C, sock, S)` | connect to `/dev/socket/sock` |
| `app_domain(D)`, `net_domain(D)` | application; Internet sockets |
| `tmpfs_domain(D)`, `wakelock_use(D)` | shared memory; wake locks |

## Labels

| File | Meaning |
|---|---|
| `file_contexts` | `/vendor/bin/opald u:object_r:opald_exec:s0` |
| `genfs_contexts` | `genfscon sysfs /class/opal u:object_r:sysfs_opal:s0` |
| `property_contexts` | `vendor.opal. u:object_r:vendor_opal_prop:s0 prefix string` |
| `service_contexts` | `org.example.opal.IOpal/default u:object_r:hal_opal_service:s0` |
| `seapp_contexts` | `user=_app seinfo=opal name=org.example.opal domain=opal_app type=app_data_file` |
| `mac_permissions.xml` | certificate to `seinfo` |

`genfscon` paths follow the real path of `/sys/devices`, not the links of `/sys/class`: `readlink -f`.

## Where in the tree

| Path | Meaning |
|---|---|
| `system/sepolicy/private`, `public` | platform; `public`: types that the vendor may name |
| `system/sepolicy/vendor` | HALs of AOSP |
| `BOARD_VENDOR_SEPOLICY_DIRS` | your vendor policy; `BOARD_ODM_SEPOLICY_DIRS` |
| `SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS` | also `SYSTEM_EXT_PUBLIC_`, `PRODUCT_PRIVATE_` |
| `/PARTITION/etc/selinux/` | on the device: CIL files and contexts |

## Test (userdebug)

| Command | Meaning |
|---|---|
| `setenforce 0` | everything is permissive until the reboot (root) |
| `permissive opald;` | only this domain; forbidden in `user` |
| `m selinux_policy` | build the policy and check the `neverallow` |
| `restorecon -RFv PATH` | apply `file_contexts`; `-n`: only show |
| `chcon u:object_r:x:s0 F`, `runcon CTX CMD` | try a label; start in a domain |
| `load_policy FILE` | a complete policy, without a reboot (root) |
| `androidboot.selinux=permissive` | bootconfig, debug builds only |

## On the workstation

| Command | Meaning |
|---|---|
| `adb pull /sys/fs/selinux/policy` | binary policy in use (root) |
| `sesearch -A -s opald policy` | rules; `-t TYPE -c CLASS -p PERM` |
| `seinfo policy -t`, `-a domain -x` | types; members of an attribute |
| `audit2allow -p policy < denials` | proposes rules: a draft, never the solution |
| `sepolicy-analyze policy permissive` | also `neverallow`, `typecmp`, `attribute` |
| `checkfc policy file_contexts` | checks labels; `-p` properties, `-s` services |
