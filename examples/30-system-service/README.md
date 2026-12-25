# 30-system-service: `opal`, a new service in system_server

A complete service, from the interface to an application, that runs inside `system_server` of a real
Android 17 without a build of the system. The device is imaginary: a level from 0 to 100.

| Directory | Content | Result |
|:--|:--|:--|
| `aidl/` | `IOpalManager`, `IOpalListener` | in the two libraries |
| `framework/` | `OpalManager`, the API of the applications | `org.example.opal.jar` |
| `service/src/` | `OpalService` (life cycle), `OpalServiceImpl` (Binder object), `OpalMain` (process of its own) | `opal-service.jar` |
| `service/jni/` | the native half, with a simulated device | `libopal_service_jni.so` |
| `service/stubs/` | hidden classes, to compile outside the tree; not installed | |
| `resources/` | declares the permission `org.example.opal.permission.CONTROL` | `OpalResources.apk` |
| `overlay/` | names the class in `config_deviceSpecificSystemServices` | `OpalOverlay.apk` |
| `demo/` | an application that uses `<uses-library>` | `OpalDemo.apk` |
| `etc/` | shared library and permission allowlist (XML), policy (CIL) | |
| `aosp/` | the same service as modules of a product, and as patches of the framework | not built here |

    make                build everything (NDK, aidl, aapt2, D8)
    make check          about 20 s: the service in a process of its own, on the first virtual device
    make check-system   about 3 min: the service in system_server, on the second virtual device
    ./check-aosp.sh [T]   the patches of aosp/ against T, a checkout of AOSP (default: $AA_WORK/aosp)

`make check` runs the service with `app_process`, as root, under the name `opal`: enough to test the
interface, the permission, the listeners and the shell command, without a reboot.

`make check-system` does by hand what the makefiles of a product do: it remounts the partitions
(overlayfs), copies the files, extends the class path of `system_server`, adds the policy, and
reboots. It then checks that the service lives in `system_server` with SELinux enforcing, that the
application can use it, that another one is refused, and that the level survives a reboot.

`classpath.py` and `classpath.sh` (same options, same output) print or extend the files
`/system/etc/classpaths/*.pb`, which `derive_classpath` reads at boot:

    ./classpath.sh systemserverclasspath.pb
    ./classpath.sh systemserverclasspath.pb 2 /system_ext/framework/opal-service.jar > new.pb
