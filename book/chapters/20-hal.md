# Hardware Abstraction Layers {#ch-hal}

The framework of Android knows what a light, a camera, or a vibrator is. It does not know the chip that
drives them. The *hardware abstraction layer*, or [HAL]{.idx key="HAL"}, is the program between the two: the manufacturer of the device writes it, and
the framework calls it through an interface that Android defines. This chapter explains what this program
is today, how it is found, declared, started, and tested, and it builds a complete one for a new
device. If you port Android to a board ([chapter 60](#ch-porting)), most of your work is here.

## From a library to a service {#sec-hal-history}

Why does Android need this layer, when Linux already hides the hardware behind drivers? There are three reasons. A driver gives registers and
buffers, not the notion of "notification light". The code that knows a chip is often under a license that the kernel does not
permit. And the framework must be replaced without recompiling the code of the vendor, which a stable interface makes possible.

![Three generations. The box in red runs with the rights and the memory of the framework](figures/ch20-generations.pdf){#fig-hal-generations width=95%}

**The library.** The first HALs were shared libraries with a symbol named `HAL_MODULE_INFO_SYM`, a structure
[`hw_module_t`]{.idx}. `hw_get_module("lights")` searched `/vendor/lib64/hw` for `lights.<variant>.so`, with the
values of `ro.hardware`, `ro.product.board`, `ro.board.platform`, and `ro.arch`, then `default` (`hardware/libhardware/hardware.c`). The code ran *inside* `system_server` or `mediaserver`:
a bug in the code of a sensor stopped the framework, and the structures of C changed with each release, so a new Android required a new vendor image.

**HIDL.** Android 8 separated the system from the vendor: this is Project [Treble]{.idx}. Each HAL became a process, with an interface in a new
language, [HIDL]{.idx}, and a separate Binder device, `/dev/hwbinder`, with its own `hwservicemanager`. The framework could finally be
updated alone. Old libraries were *wrapped*: a small process loads the `.so`, and translates.

**AIDL.** Two languages for the same work were one too many. Android 11 gave AIDL what it lacked, versions and the attribute
`@VintfStability` ([chapter 25](#ch-aidl)), and accepted it for HALs. HIDL is deprecated since Android 13 [@aosp-hal].

The files of compatibility that each release contains show the transition. This is the number of HALs that a device
*may* have, by the language of the interface:

```{.plot caption="HALs in the compatibility matrix of each Android version" #fig-hal-count x="9 17 1 Android version" y="0 100 20 Number of HALs"}
HIDL: 9,53 10,58 11,57 12,52 13,42 14,10 15,0 16,0 17,0
AIDL: 9,0 10,0 11,6 12,20 13,51 14,72 15,80 16,85 17,89
```

What remains of HIDL in 2026? The programs, for devices that were launched with Android 13 or 14 and received an update. On our device,
`hwservicemanager` is installed and stopped (`hwservicemanager.disabled` is true), and `lshal`, the tool of
HIDL, prints empty tables:

```console
$ adb shell su root lshal
| All HIDL binderized services (registered with hwservicemanager)
VINTF R Interface Thread Use Server Clients
...
X     ? android.hardware.sensors@2.1::I*/* (/vendor/lib64/hw/) (.cuttlefish) N/A    N/A    644
```

The last line is a passthrough library of the previous generation, which the multi-HAL service of the sensors still loads. New code
uses AIDL, without exception. The rest of the chapter speaks only of AIDL.

::: {.history title="From the 2014 course"}
In 2014, a HAL *was* a library: the course listed the headers of `hardware/libhardware/include/hardware` (`gps.h`, `lights.h`, `sensors.h`), and `libgps.so`,
`liblights.so`, `libaudio.so`. A student could write one by filling a structure of function pointers. The headers still exist, for wrapped HALs. The radio was the
exception, a daemon `rild` with a socket; it is now an AIDL HAL like the others ([chapter 45](#ch-telephony)).
:::

## The HALs of a device {#sec-hal-device}

The script `hals.sh` of the example asks `servicemanager` for the names and the driver for the processes:

```console
$ ./hals.sh 'light|vibrator|keymint|motioncontext'
/apex/com.android.hardware.keymint/bin/hw/android.hardware.security.keymint-service.nonsecure
        (pid 465, nobody, hal_keymint_default)
    android.hardware.security.keymint.IKeyMintDevice/default
    android.hardware.security.keymint.IRemotelyProvisionedComponent/default
    android.hardware.security.secureclock.ISecureClock/default
    android.hardware.security.sharedsecret.ISharedSecret/default
...
```

The complete list has 71 instances in 51 processes. A name has three parts: the package and interface,
`android.hardware.vibrator.IVibrator`, and after the slash the *instance*. Most have one instance, `default`; the audio HAL has one for each module, and
the telephony one for each SIM slot. Two facts are visible here:

- **46 of the 51 processes are in [vendor APEXes]{.idx key="APEX!vendor"}**, mounted under `/apex`, and only 5 in `/vendor/bin/hw`. An APEX puts in one signed file
  the program, its `.rc` file, its fragment of the manifest, and its libraries. One vendor image can contain
  several variants for several boards: the bootloader chooses, with a property such as `ro.boot.vendor.apex.com.android.hardware.keymint`.
- **Each process has its own domain** and often the user `nobody`. The HAL that reads a fingerprint cannot
  open the camera. This isolation has a price: here, 53 programs in `bin/hw` use together 151 MB of memory (sum of the PSS), about 3 MB each.
  A small product groups several interfaces in one process, or removes the HALs that it does not need.

| Family | Interfaces | Client | Chapter |
|:---------------|:-----------------------------------------|:------------------------|:------------------------|
| Display | `graphics.composer3`, `graphics.allocator`, `mapper` | SurfaceFlinger | [40](#ch-graphics) |
| Sound | `audio.core`, `audio.effect` | `audioserver` | [41](#ch-audio) |
| Video | `media.c2`, `drm` | the codec and DRM libraries | [42](#ch-media) |
| Camera | `camera.provider` | `cameraserver` | [43](#ch-camera) |
| Radios | `wifi`, `bluetooth`, `radio.*`, `nfc`, `uwb` | their services | [44](#ch-connectivity), [45](#ch-telephony) |
| Sensors | `sensors`, `gnss`, `contexthub` | `system_server` | [46](#ch-sensors) |
| Keys | `security.keymint`, `gatekeeper`, `weaver` | `keystore2`, `gatekeeperd` | [51](#ch-keys) |
| Energy | `power`, `power.stats`, `thermal`, `health` | `system_server` | [35](#ch-power) |
| Boot | `boot`, `fastboot`, `health.storage` | `update_engine`, `vold` | [53](#ch-updates) |
| Others | `light`, `vibrator`, `usb`, `ir`, `memtrack` | `system_server` | this one |

: The families of HALs {#tbl-hal-families}

The interfaces are in `hardware/interfaces`. Most have a directory `default` with a service that works without
hardware, and `vts` with the tests: start from these for a new board.

### The HALs that remain libraries {#sec-hal-passthrough}

A call between processes is too slow for some functions, and useless if the result must be a pointer in the memory of the caller. The rendering libraries (EGL, Vulkan) and the
[*mapper*]{.idx key="HAL!mapper"}, which gives to a process the address of a graphic buffer, are therefore loaded in the *client*. They are the
[same-process HALs]{.idx key="HAL!same-process"}, and only Google may add one. The mapper has a C interface, called *stable C*, declared like a HAL of format `native`. The Binder library
finds it:

```{.cpp include="20-opal-hal/passthrough.cpp" snippet="passthrough"}
```

```console
# ./passthrough
mapper/minigbm: loaded in this process
  version 5
```

The library comes from the vendor and runs in applications: it is linked in a separate namespace of the dynamic linker, `sphal`, so that its dependencies do not mix with the ones of
the system ([chapter 22](#ch-bionic)).

## The contract: VINTF {#sec-hal-vintf}

System and vendor are updated separately. How do we know, before the reboot, that they will understand each other? Each side carries two
files. A *[manifest]{.idx key="VINTF!manifest"}* says what it offers, and a *[compatibility matrix]{.idx key="VINTF!compatibility matrix"}* says what it needs from the
other. The library `libvintf` compares them [@aosp-vintf].

![The four objects of VINTF. Green: offers; yellow: requirements](figures/ch20-vintf.pdf){#fig-hal-vintf width=85%}

The manifest of the device declares its *target level*, and a list of HALs, which is usually split in fragments, one per
service:

```console
$ adb shell cat /vendor/etc/vintf/manifest.xml
<manifest version="9.0" type="device" target-level="202604">
$ adb shell cat /apex/com.google.cf.light/etc/vintf/lights-cuttlefish.xml
<manifest version="9.0" type="device">
    <hal format="aidl">
        <name>android.hardware.light</name>
        <version>3</version>
        <fqname>ILights/default</fqname>
    </hal>
</manifest>
```

The [level]{.idx key="VINTF!FCM level"} says for which generation of the interfaces the vendor image was written: 202604 is Android 17, 202504 Android 16, 8 Android 14, 7 Android 13. The system
contains one matrix per level that it still supports. Our Android 17 has five:

```console
$ adb shell ls /system/etc/vintf
compatibility_matrix.202404.xml  compatibility_matrix.7.xml       manifest
compatibility_matrix.202504.xml  compatibility_matrix.8.xml       manifest.xml
compatibility_matrix.202604.xml  compatibility_matrix.device.xml
```

It compares the device with the matrix of *its* level. This is the promise of Treble: a vendor image of 2022 finds in the system of 2026 the file that describes it. When Google
wants to remove an old HAL, it does not write it in the matrix of the new level; devices that already exist keep it. An AIDL version in the matrix is a range, `<version>1-3</version>`: the
device may have any of them, and the client must accept all.

The command `vintf` shows the comparison, one line for each interface, with the files that contain it:

```console
$ adb shell su root vintf
        FM               android.frameworks.sensorservice.ISensorManager/default (@1)
             FCM         android.hardware.audio.core.IConfig/default (@3)
   DM        FCM         android.hardware.audio.core.IConfig/default (@4)
...
Device HAL Manifest <==> Framework Compatibility Matrix? GOOD
Runtime info <==> Framework Compatibility Matrix?        GOOD
VintfObject::checkCompatibility?                         GOOD
```

The verification happens at four moments: at the build (`check_vintf`), when an update package is made, at boot, and in the VTS tests [@aosp-vintf-rules]. The matrix also contains
the version and options that the kernel must have ([chapter 56](#ch-kernel)).

`servicemanager` reads the same files. It refuses to register an interface marked `@VintfStability` that no manifest declares:

```
Could not find org.example.hardware.opal.IOpal/default in the VINTF manifest.
```

The declaration is therefore not documentation. Without it the HAL does not start, and the function `isDeclared()` of `ServiceManager` returns false: this is how the framework knows if a device has a vibrator.

## How a HAL starts {#sec-hal-start}

A HAL is a service of `init` like the others. The file `.rc` is beside the program:

```{.sh include="20-opal-hal/aosp/vendor/example/opal/hal/default/opal-default.rc"}
```

`init` starts the class `early_hal` before the user data are unlocked (keys, storage, boot control), and the class `hal` later, at the trigger `boot`. The line `capabilities` without a value removes all of them. The option
`interface aidl` permits `servicemanager` to ask for a start if a client arrives first:

```{.seq caption="From the declaration to the first call" #fig-hal-start}
participants: init, HAL, servicemanager, Framework
init -> HAL: class_start hal
HAL -> servicemanager: addService(IOpal/default)
servicemanager: SELinux: add allowed?
servicemanager: VINTF: declared?
servicemanager --> HAL: ok
Framework -> servicemanager: waitForDeclaredService()
servicemanager: SELinux: find allowed?
servicemanager --> Framework: proxy
Framework -> HAL: getInfo()
```

On the side of the framework, the code is short. This is how `VintfHalVibrator` in `system_server` gets its HAL (simplified):

```java
String name = IVibrator.DESCRIPTOR + "/default";
if (!ServiceManager.isDeclared(name)) return null;  // this device has no vibrator
IVibrator hal = IVibrator.Stub.asInterface(
        Binder.allowBlocking(ServiceManager.waitForDeclaredService(name)));
```

`waitForDeclaredService()` returns null if the manifest has no such HAL, and otherwise waits as long as necessary. `allowBlocking()` states that
a synchronous call is wanted: `system_server` logs a warning for synchronous calls to processes that it does not trust. Every client must also handle the death of the HAL: `init`
starts it again, and the client asks for the new object and restores its state.

## A HAL for a new device {#sec-hal-opal}

The board has a temperature sensor, `opal`, whose driver gives a value in `/sys/class/opal/opal0/temperature`
([chapter 56](#ch-kernel) writes such a driver). `examples/20-opal-hal/aosp` contains all the files for the source tree:

| File, in `vendor/example/opal` | Role | Image |
|:-------------------------------------|:------------------------------------------|:------------------------|
| `hal/aidl/.../IOpal.aidl` | the interface | both |
| `hal/aidl/aidl_api/.../1` | the frozen version 1 | |
| `hal/default/service.cpp` or `hal/rust/main.rs` | the service | vendor |
| `hal/default/opal-default.rc` | its start | vendor |
| `vintf/opal-default.xml` | the declaration in the manifest | vendor |
| `vintf/framework_matrix.xml` | the permission in the matrix | system_ext |
| `sepolicy/public`, `private` | types, clients | system_ext |
| `sepolicy/vendor` | domain of the process, access to the driver | vendor |
| `hal/vts/VtsHalOpalTargetTest.cpp` | the tests | tests |

: The files of a HAL {#tbl-hal-files}

### The interface {#sec-hal-interface}

```{.java include="20-opal-hal/aosp/vendor/example/opal/hal/aidl/org/example/hardware/opal/IOpal.aidl"}
```

This interface will outlive the product, so its form follows some rules that the interfaces of Android share:

- The comments are a specification. They say which error each method returns, in which state. The tests verify these sentences.
- Capabilities are asked (`getInfo()`), never supposed. A mode that is not supported is a documented error, not a silence.
- Units and types: an `int` in thousandths of a degree, not a string.
- Nothing speaks of the chip: no register, no path, no model that a client must know.
- An enumeration may grow. Each side accepts a value that it does not know.
- One interface per function, few methods, and complete objects as arguments, to which fields can be added.

### The service {#sec-hal-service}

```{.cpp include="20-opal-hal/aosp/vendor/example/opal/hal/default/service.cpp" snippet="class"}
```

```{.cpp include="20-opal-hal/aosp/vendor/example/opal/hal/default/service.cpp" snippet="main"}
```

The same service in Rust:

```{.rust include="20-opal-hal/aosp/vendor/example/opal/hal/rust/main.rs" snippet="service"}
```

The light HAL of `hardware/interfaces/light/aidl/default` is written in this language, and Rust is a good choice for
new HALs: they parse data from outside, with several threads, in a process with access to the hardware.

### The build {#sec-hal-build}

```{.sh include="20-opal-hal/aosp/vendor/example/opal/hal/Android.bp"}
```

`stability: "vintf"` goes with `@VintfStability`. The service uses `org.example.hardware.opal-V2-ndk`: the version is in the name of the library, so an old
service continues to compile with `V1` when version 2 exists. The C++ backend is disabled because `libbinder` has no
place in the vendor image. The module `vintf_fragment` checks the XML file at the build.

The matrix of the framework comes in `system_ext`. Without this entry, the HAL is unknown to the system: it can be declared and registered, but `check_vintf` and the VTS test
`vts_treble_vintf_vendor_test` report a HAL that nobody uses.

### The security policy {#sec-hal-sepolicy}

A HAL has three names in SELinux. The attribute `hal_opal_server` designates every implementation, `hal_opal_client` every client, and a type is the domain of
*this* implementation. The rules between client and server are common; the access to the driver belongs to the implementation.

```{.sh include="20-opal-hal/aosp/vendor/example/opal/sepolicy/private/hal_opal.te"}
```

```{.sh include="20-opal-hal/aosp/vendor/example/opal/sepolicy/vendor/hal_opal_default.te"}
```

The macro `hal_attribute_service()` contains `neverallow` rules: no other domain may find or register the service. The example verifies
them without the source tree: `sepolicy.sh` compiles the policy of Android 17 with our files with `checkpolicy`, as the build does. If we try to open the HAL to applications:

```console
$ ./sepolicy.sh
policy OK: 12633 allow rules, 908943 bytes
$ ./sepolicy.sh -q 'allow untrusted_app hal_opal_service:service_manager find;'
libsepol.report_failure: neverallow on line 6 of .../sepolicy/private/hal_opal.te ...
    violated by allow untrusted_app hal_opal_service:service_manager { find };
libsepol.check_assertions: 2 neverallow failures occurred
policy REFUSED
```

An application must pass by a service of the framework, which checks permissions: it is the subject of [chapter 37](#ch-new-service).

### The tests {#sec-hal-vts}

[VTS]{.idx key="VTS"} (Vendor Test Suite) verifies that a vendor image respects the interfaces. Its tests are ordinary
GoogleTest programs that run on the device and know only the interface. One run is made for each instance that the
manifest declares:

```{.cpp include="20-opal-hal/aosp/vendor/example/opal/hal/vts/VtsHalOpalTargetTest.cpp" snippet="fixture"}
```

The tests must accept the older versions, since the devices of last year will run them too:

```{.cpp include="20-opal-hal/aosp/vendor/example/opal/hal/vts/VtsHalOpalTargetTest.cpp" snippet="version"}
```

### Without a new image {#sec-hal-world}

A complete build takes hours, and our device has partitions that we cannot write. The C++ service and the tests are compiled with the NDK, and run in the
private Binder world of [chapter 24](#ch-binder): a new instance of binderfs, a second `servicemanager`, and bind mounts that show it our manifest and our matrix.

```{.sh include="20-opal-hal/test.sh" snippet="world"}
```

```console
opal: org.example.hardware.opal.IOpal/default: addService: exception -3
== service compiled with version 1 of the interface
[  PASSED  ] 4 tests.
[  SKIPPED ] 1 test
opal: mode OFF, 1 measurements
== service compiled with version 2 of the interface
[  PASSED  ] 5 tests.
== the device manifest (DM) and the framework matrix (FCM)
   DM        FCM         org.example.hardware.opal.IOpal/default (@2)
```

The first line is the start without a manifest: `EX_ILLEGAL_ARGUMENT`. The `.rc` file, the `Android.bp` files, and the Rust service need the source tree and were not compiled for this book. The laboratory
also has limits: in this world, SELinux sees the permissive domain `su`, not `hal_opal_default`.

## When the interface changes {#sec-hal-evolution}

The table gives the solution for each need. The first line is the normal way.

| Need | Solution |
|:----------------------------------------------|:-----------------------------------------------------|
| a new method, a new field | freeze, then add at the end: version N+1 |
| a change that is not compatible | new package, both offered for some years |
| a function of one manufacturer, on a standard HAL | an [extension]{.idx key="HAL!extension"}: `AIBinder_setExtension()` |
| private data in a standard parcelable | a field `ParcelableHolder` |
| a function used only inside the vendor image | an interface without `@VintfStability` |

: How to change a HAL {#tbl-hal-evolution}

Never add a method to an interface of Android itself. The next version will use the same transaction number for another method, and the generic system image
([GSI]{.idx}) used by VTS will not work any more with your device. The extension is an object attached to the binder of the standard HAL; a client that knows it calls
`getExtension()`, the others see nothing.

### Migrating an old HAL {#sec-hal-migration}

Old products still have HIDL HALs or wrapped libraries. The order that causes the least trouble is:

1. Write the AIDL interface. For HIDL, the tool `hidl2aidl` (`system/tools/hidl/hidl2aidl`) translates the files, and also generates the
   functions that convert the types. Read the result: methods `foo_2_1()` become `foo()`, and results with several values become a parcelable.
2. Write the tests from the comments, before the service.
3. Keep the code of the implementation, and change only the layer that receives the calls. For a library, call its functions from
   the new service.
4. Let the client try the AIDL service first, then the old one, as long as devices with the old HAL receive updates.
   The framework removes the old branch later: `LightsService` of Android 17 knows only `ILights` in AIDL.
5. Remove the old entry of the manifest at the same time as the old service, and increase the target level only when nothing deprecated remains: `vintf` checks it (`CheckDeprecation`).

::: warning
An update of the system image alone does not replace the HALs. If a device keeps an old vendor image, its level remains old as well, and the new system must continue to speak
the old versions: test the new system with the old vendor image, not only with the new one.
:::

::: exercises
1. Run `hals.sh` on your device. Which HALs run as `root`, and why does each of them need it?
2. Add a `readHumidity()` method to `IOpal`, with its test. Which files change, and what does `aidl --checkapi` say if you put it first?
3. Delete the line `hal_attribute_service()` from the policy. Does `sepolicy.sh` accept it? What would happen on a device?
4. Start the service of version 1 and run the tests of version 2. Then remove the test of the version in `ReadTemperatures`. What do the tests report?
5. Find in `/system/etc/vintf` which versions of `android.hardware.vibrator` the system accepts at each level.
6. The HAL of a camera crashes once per day. Describe what `init`, `servicemanager`, `cameraserver`, and the application see, in order.
7. A colleague proposes to read `/sys/class/opal/opal0/temperature` directly from `system_server`. List what is lost and what is gained.
:::
