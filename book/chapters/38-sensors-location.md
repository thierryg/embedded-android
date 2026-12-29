# Sensors, Location, USB, and Small Hardware {#ch-sensors}

This chapter follows the devices that a product adds around the processor: motion and light sensors, a satellite receiver, a USB connector, LEDs, a vibrator, a serial line. For each family, Android has a service in `system_server`, a HAL, and rules that decide who may use it. The chapter answers three questions. How does a measure reach an application, and why is its rate not the one that you asked? What do you write to connect your own chip? And how does an application reach a wire (GPIO, I2C, UART) for which Android has no API?

## Sensors: the path of an event {#sec-sensors-path}

An application sees a *sensor* as a source of events: a type, a timestamp, and a few numbers in fixed units (m/s², µT, lux). The unit and the axes do not depend on the chip. [`SensorService`]{.idx key="SensorService"} runs in `system_server`, but it is C++ code (`frameworks/native/services/sensorservice`), with a thread of high priority that only waits for events.

![From the chip to the application](figures/ch38-sensors.pdf){#fig-sensors-path width=88%}

An event never crosses Binder. The HAL writes it in a [*fast message queue*]{.idx key="fast message queue"}, a ring in shared memory; `SensorService` sends it to each client through a socket pair, and the client waits on this socket with its `Looper`. Binder carries only the commands: list, enable, change the rate.

The NDK gives the same access as Java, and this is the shortest way to test a sensor. The example `38-sensors` lists the sensors of the device:

```
$ sensors
TYPE MODE        MAX-HZ FIFO WAKE DIRECT NAME
   1 continuous     100    0 no        0 Goldfish 3-axis Accelerometer
   4 continuous     100    0 no        0 Goldfish 3-axis Gyroscope
   2 continuous     100    0 no        0 Goldfish 3-axis Magnetic field sensor
   8 on-change        -    0 yes       0 Goldfish Proximity sensor
   5 on-change        -    0 no        0 Goldfish Light sensor
  11 continuous     100    0 no        0 Rotation Vector Sensor
...
14 sensors
```

The first five come from the HAL. The *rotation vector* is a [virtual sensor]{.idx key="sensors!virtual"}: `SensorFusion`, a Kalman filter in `SensorService`, computes the orientation from the accelerometer, the gyroscope and the magnetometer. If your sensor hub computes it better, and it does for less energy, the HAL declares a sensor of the same type and the service keeps the one of the HAL.

The mode says when events come:

| Mode | An event is sent | Examples |
|---|---|---|
| continuous | at a fixed rate | accelerometer, gyroscope, pressure |
| on-change | when the value changes, and once at the start | light, proximity, step counter |
| one-shot | once, then the sensor disables itself | significant motion |
| special | as its type defines | step detector, tilt, heart rate |

: The reporting modes {#tbl-sensors-modes}

### The axes {#sec-sensors-axes}

The axes are attached to the *device*, held in its natural orientation: X to the right, Y to the top, Z out of the screen, toward the user. They do not turn when the display turns. The accelerometer measures the acceleration *minus gravity*, so a device
that does not move does not read zero:

| Position of the device, at rest | X | Y | Z |
|:--------------------------------------------|------:|------:|------:|
| Flat on a table, screen up | 0 | 0 | +9.81 |
| Flat on a table, screen down | 0 | 0 | -9.81 |
| Upright, in its natural orientation | 0 | +9.81 | 0 |
| Upright, turned a quarter to the left | +9.81 | 0 | 0 |
| In free fall | 0 | 0 | 0 |

: What the accelerometer must give, in m/s² {#tbl-sensors-axes}

This table is the first test of a new board, because the chip is rarely soldered in the direction of the screen. The correction, an exchange of axes and signs, belongs to the HAL or to its configuration, never to the applications. Two errors have typical signs: if the
picture turns the wrong way, X and Y are exchanged or one sign is false; if the device seems upside down on a table, it is Z.

The natural orientation is portrait for a phone, and usually landscape for a panel. An application that draws must therefore combine the axes with the rotation of the display: `SensorManager.remapCoordinateSystem()` does it. To separate gravity from the movement, use the virtual sensors
`TYPE_GRAVITY` and `TYPE_LINEAR_ACCELERATION`; their sum is the accelerometer.

## Rate, batches, and power {#sec-sensors-rate}

Reading is a loop on the queue:

```{.c include="38-sensors/sensors.c" snippet="read"}
```

The program prints the real period, and the delay between the measure and its arrival. The rate that you ask is not always the rate that you get:

```
$ sensors -t 1 -r 50 -n 100
Goldfish 3-axis Accelerometer: 100 events, 101 wakeups, period 20.0 ms, delay 0.8 ms (max 1.8)
$ sensors -t 1 -r 500 -n 200
Goldfish 3-axis Accelerometer: 200 events, 201 wakeups, period 10.0 ms, delay 0.6 ms (max 7.2)
$ sensors -t 1 -r 10 -n 20
Goldfish 3-axis Accelerometer: 20 events, 21 wakeups, period 66.7 ms, delay 0.7 ms (max 3.0)
```

The second command asks 500 Hz from a sensor limited to 100 Hz. The third asks 10 Hz and receives 15. The dump gives the reason:

```
$ dumpsys sensorservice
0x00000000) active-count = 1; sampling_period(ms) = {66.7}, selected = 66.67 ms;
    batching_period(ms) = {100.0}, selected = 100.00 ms
...
Connection Number: 0
     com.android.server.wm.WindowOrientationListener$AccelSensorJudge | uid 1000
```

A sensor has [one rate]{.idx key="sensors!rate"} for all its clients: `SensorDevice` takes the shortest period and the shortest delay that were asked, and the slower clients receive more events than they want. The window manager holds the accelerometer at 15 Hz to rotate the screen, as long as the screen is on. A filter that assumes a fixed period is therefore wrong: use the timestamps.

Three limits apply to applications:

- **200 Hz.** Above this rate an application needs the permission [`HIGH_SAMPLING_RATE_SENSORS`]{.idx key="HIGH\_SAMPLING\_RATE\_SENSORS"}. A gyroscope that is fast enough hears speech.
- **The background.** An application whose UID is idle receives nothing. The registration remains, and the events come back with the application. A foreground service is the way to record during hours ([chapter 35](#ch-power)).
- **The privacy switch.** The quick setting "Sensors off" of the developer options stops them all for all applications.

[*Batching*]{.idx key="sensors!batching"} is what makes a pedometer possible. The client accepts a delay (`maxReportLatencyUs`), the sensor keeps the events in a memory of its own, the *FIFO*, and the processor sleeps until the delay ends or the FIFO is almost full [@sensors-batching-doc]. With a FIFO of 3000 events and a sensor at 50 Hz, it wakes once per minute instead of 50 times per second. The column FIFO above shows 0: the virtual device has none, and the option `-l` of the program changes nothing there. Look at this number first when you choose a chip.

The last point is the *wake-up* flag. When the system is suspended, the events of an ordinary sensor stay in the FIFO, and the oldest are lost if it overflows. A sensor with this flag wakes the processor, and the HAL holds a wake lock until the service has read the event. The proximity sensor is of this kind: the screen must turn on when the phone leaves the ear.

A game controller or a headset needs more than 200 Hz with a stable delay. A [*direct channel*]{.idx key="sensors!direct channel"} is a buffer in shared memory where the sensor hub writes the events itself; the application reads it without any system call. The column DIRECT gives the highest supported level (0: none; 1, 2 and 3 are about 50, 200 and 800 Hz).

## Your sensor {#sec-sensors-hal}

### Where the code goes {#sec-sensors-subhal}

You rarely write a complete HAL. The service [`android.hardware.sensors-service.multihal`]{.idx key="multi-HAL"} of AOSP implements the interface `ISensors`, the message queues and the wake locks, and loads libraries named *sub-HALs* [@sensors-multihal-doc]. The list is a text file:

```
$ cat /vendor/etc/sensors/hals.conf
android.hardware.sensors@2.1-impl.cuttlefish.so
```

A sub-HAL exports one function, `sensorsHalGetSubHal_2_1()`, and implements the methods of `ISensorsSubHal`: the list, `activate()`, `batch()`, `flush()`, and a callback to post events. Each supplier delivers its library: motion from one, the air sensor from you. The sub-HAL of Cuttlefish asks the values to a process of the host through a virtual serial port (`/dev/hvc18` and `hvc19`); a real one reads the Linux drivers. The kernel subsystem for sensors is IIO ([chapter 58](#ch-linux-basics)): on a board, `/sys/bus/iio/devices/iio:device0/in_accel_x_raw` is the first thing to check, before any Android code.

Two more things are needed. The product must declare the *feature*, by copying a file of `frameworks/native/data/etc` such as `android.hardware.sensor.barometer.xml`: the stores and the applications filter on it. And the mounting matrix of the chip must be right. The axes of Android are the axes of the screen in its natural position; if the picture turns the wrong way, the matrix is wrong, not the window manager.

For a type that Android does not define (a carbon dioxide sensor), use a number from `TYPE_DEVICE_PRIVATE_BASE` (0x10000), a string type in your domain (`org.example.sensor.co2`), and, if the value is sensitive, a permission. The sensor framework requires the permission in the entry of the list, without any code in the framework. This is often a better answer than a new HAL: your application uses `SensorManager`, with rates, batches and power management for free.

### Sensors that come and go {#sec-sensors-dynamic}

A headset with head tracking, or a joystick with a gyroscope, brings its own sensors. A [*dynamic sensor*]{.idx key="sensors!dynamic"} appears in the list during the life of the system. AOSP contains a sub-HAL for the devices that follow the HID standard (`hardware/libhardware/modules/sensors/dynamic_sensor`): it watches `/dev/hidraw*`, parses the HID descriptor, and creates the sensors. Its `README.md` gives the changes for a product: a line in `hals.conf`, the package, `CONFIG_HIDRAW`, and the SELinux rules.

### Code that never sleeps {#sec-sensors-chre}

Counting steps, detecting that the user lifts the phone, listening for a keyword: this must run all day, and the application processor costs too much. Phones do it on a small processor with the [*CHRE*]{.idx key="CHRE"} (Context Hub Runtime Environment, `system/chre`) [@sensors-chre-doc]. It runs *nanoapps*, small programs in C or C++ with an event loop, that use the sensors, the Wi-Fi scan, the Bluetooth scan, the GNSS, and that send messages to an application of the system. [`ContextHubService`]{.idx key="ContextHubService"} and the HAL `IContextHub` carry the messages and load the nanoapps. Ordinary applications have no access.

A second, simpler interface exists for the common case, `IMotionContext`: the client asks to be told when the device is still, moved, or carried, and the hub does the rest. For a wall panel or a gateway, none of this is useful, and the services accept that it is absent.

## Location {#sec-sensors-location}

[`LocationManagerService`]{.idx key="LocationManagerService"} does not compute positions. It manages *providers*, and gives to each application what its permission allows.

- [`gps`]{.idx key="GNSS"} is the satellite receiver, for all constellations (GNSS is the general name).
- `network` finds a position from the Wi-Fi networks and the cells. It needs a database of the world, and AOSP has none: the package comes from Google or from another supplier. On a device without it, there is no position indoors.
- `fused` chooses the best source for the lowest energy. The package of AOSP, `com.android.location.fused`, simply combines the two others. `config_fusedLocationProviderPackageName` names its replacement.
- `passive` produces nothing: it repeats the positions that others obtained, for free.

![The location providers](figures/ch38-location.pdf){#fig-location-providers width=74%}

The event log of the service shows a real request. Here the phone process wants to know in which country it is, because the radio was switched off:

```
$ dumpsys location
17:29:32.883: fused provider +registration 1001/com.android.phone[telephony] -> Request[@0
    HIGH_ACCURACY, duration=+30s0ms, WorkSource{1001 com.android.phone}]
17:29:32.890: gps provider +registration 1000/com.android.location.fused[FusedOverlayService]
    -> Request[@0 HIGH_ACCURACY, hiddenFromAppOps, WorkSource{1001 com.android.phone}]
17:29:32.903: gps provider received location[1]
17:29:32.904: gps provider delivered location[1] to 1000/com.android.location.fused[...]
17:29:32.904: fused provider delivered location[1] to 1001/com.android.phone[telephony]
17:29:32.910: gps provider request = ProviderRequest[OFF]
```

The *work source* follows the request through the packages: the battery statistics charge the energy of the receiver to the phone process, not to the fused provider.

| Rule | Effect |
|---|---|
| `ACCESS_COARSE_LOCATION` only | position rounded to a grid of about 2 km with a random offset, one update per 10 minutes at most |
| `ACCESS_FINE_LOCATION` | exact position; the user can grant the coarse one instead |
| application in the background | needs `ACCESS_BACKGROUND_LOCATION`; one update per 30 minutes at most |
| location switched off | no provider works, except for emergency calls and a short list of the system |

: What limits an application {#tbl-location-rules}

A program of the product that must receive every position, a vehicle tracker for example, uses a foreground service with the type `location`.

### The receiver {#sec-sensors-gnss}

The HAL [`IGnss`]{.idx key="HAL!GNSS"} (`hardware/interfaces/gnss/aidl`) starts and stops the receiver and reports positions, satellites, and raw measurements. It is a core with extensions, returned by the methods `getExtension...()`: batches, geofences, antenna information, corrections. Several may be null. A simple module that sends NMEA sentences on a serial line needs only the core.

The first position is the difficult part. A receiver that knows neither the time, nor its approximate position, nor the orbits needs at least 30 seconds to receive them from the satellites, at 50 bits per second and with a good sky. The framework helps in three ways: `injectTime()`, `injectLocation()` with the last position, and the *PSDS* files (predicted orbits), that `GnssPsdsDownloader` fetches from the servers of the receiver's vendor. A device that needs minutes at each start usually lacks one of them. Check its access to the network, and the addresses of the servers in `/vendor/etc/gps_debug.conf`.

### Tests without satellites {#sec-sensors-mock}

A *test provider* replaces a real one, or adds a new one, without any HAL:

```
$ appops set com.android.shell android:mock_location allow
$ cmd location providers add-test-provider opal --supportsAltitude
$ cmd location providers set-test-provider-enabled opal true
$ cmd location providers set-test-provider-location opal --location 48.8584,2.2945 --accuracy 8
$ dumpsys location | grep -A3 "opal provider"
    opal provider [mock]:
      service: ProviderRequest[OFF]
      last location=Location[opal 48.858400,2.294500 hAcc=8.0 et=+1h18m41s670ms mock]
      enabled=true
$ cmd location providers remove-test-provider opal
$ appops set com.android.shell android:mock_location default
```

The position carries the mark `mock`, and an application can refuse it. To simulate a real receiver, Cuttlefish connects its GNSS HAL to a process of the host, and the host tool `cvd_update_location` moves it; the framework then sees no difference.

## USB, on both sides {#sec-sensors-usb}

A USB connection has two roles. The *host* gives the clock, usually the power, and asks; the *device* answers, and Linux names this role a [*gadget*]{.idx key="USB!gadget"}. A phone is a gadget for the PC and a host for a keyboard, on the same USB-C connector.

### The gadget role {#sec-sensors-gadget}

The kernel builds a gadget from *functions*: ADB, MTP (files), MIDI, network, serial port, webcam. They are assembled by creating directories in [`configfs`]{.idx key="configfs"}, mounted on `/config` [@usb-configfs-doc]. `UsbDeviceManager` keeps the wish of the user ("File transfer", "Webcam"), and applies it by one of two ways:

- with the HAL `IUsbGadget`: `setCurrentUsbFunctions(functions, ...)`, a mask of bits. The HAL writes in `configfs`;
- without the HAL, by setting the property `sys.usb.config` to a list such as `mtp,adb`. The rules of `init.usb.configfs.rc`, and those of the vendor, do the work.

The virtual device is a good laboratory. It has a controller, `dummy_udc`, that is connected by software to a host controller of the same kernel. The example `38-usb-gadget` creates a gadget with a serial port:

```{.bash include="38-usb-gadget/gadget.sh" snippet="up"}
```

A gadget is thus made of three directories (identity, configuration, functions), a link that puts a function in a configuration, and the name of the controller, which connects the cable. Both ends are then visible:

```
# gadget.sh up
# gadget.sh show
controller dummy_udc.0: configured
crw------- 1 root root u:object_r:usb_serial_device:s0  166,   0 ... /dev/ttyACM0
crw------- 1 root root u:object_r:device:s0             510,   0 ... /dev/ttyGS0
      name=/dev/bus/usb/001/004
      product_name=Opal serial gadget
# gadget.sh talk "temperature 21 C"
gadget to host: temperature 21 C
host to gadget: temperature 21 C
# gadget.sh down
```

A product with a service connector often wants this: ADB for development, and a serial console or a network interface for the factory. Add your function to the composition in the HAL, and give the port to one service with a rule of `ueventd` and a type in the policy. The defaults above, `root` and `device`, show what happens without them: nobody can open the port.

### The host role {#sec-sensors-host}

When a device is connected, the kernel looks for a driver. Keyboards, mice, audio, storage, cameras and serial converters are taken by the kernel and arrive in the framework by the ordinary way of each subsystem. For the rest, [`UsbHostManager`]{.idx key="UsbHostManager"} watches `/dev/bus/usb`, reads the descriptors, and tells the applications whose manifest has a filter for this vendor and product number.

The application then speaks to the device itself. `UsbManager.requestPermission()` shows a dialog; `openDevice()` gives the file descriptor of `/dev/bus/usb/001/004`, that `system_server` has opened; and the transfers are ordinary `ioctl` calls from the process of the application. It is a driver in user space. Many products use a USB-to-serial adapter this way, without any change of Android, at a price: the dialog of permission appears again at each connection, except when the application was started by its filter, or when an overlay of the product names it (`config_UsbDeviceConnectionHandling_component`). Two classes have one more rule: a video device needs the permission `CAMERA`, and a device with a microphone is refused while the microphone switch of the quick settings is off.

### Accessories {#sec-sensors-aoa}

What if the peripheral is a dock that powers the tablet? It must be the host, and the tablet a gadget, but the application wants to use the dock. This is the case of the [*Android Open Accessory*]{.idx key="Android Open Accessory"} protocol [@usb-aoa-doc]. The dock sends three vendor requests: what is your version, here are my names, start. The tablet reconnects with two bulk endpoints, and the application that declares the accessory receives them as a file descriptor. Android 17 has two implementations: the function `f_accessory` of the Android kernels, and a daemon in user space, `aoad` (`system/usb/aoa`), that a product enables with `ro.usb.userspace.aoa.enabled`.

The last subject is the connector itself. `UsbPortManager` and the HAL `IUsb` manage the roles, the power contract of USB-C, the detection of water, and `enableUsbData()`: a kiosk in a public place can keep the charge and cut the data.

## Lights, vibration, infrared {#sec-sensors-small}

Three small HALs, simple enough to be read in an hour, and good models for the first HAL of a product:

| HAL | Main methods | Remarks |
|---|---|---|
| [`ILights`]{.idx key="HAL!lights"} | `getLights()`, `setLightState()` | types: backlight, buttons, battery, notifications, microphone, camera |
| [`IVibrator`]{.idx key="HAL!vibrator"} | `on()`, `perform()`, `compose()` | effects, amplitudes, primitives; the driver decides the quality |
| `IConsumerIr` | `transmit()`, `getCarrierFreqs()` | remote control: a list of durations |

: The small HALs {#tbl-small-hals}

The HAL of lights had a central role in 2014, with the brightness of the screen; the composer HAL has taken this work ([chapter 40](#ch-graphics)). What remains are the indicators. An application changes one only with the permission `CONTROL_DEVICE_LIGHTS`, through `LightsManager`.

The vibrator is richer than it seems. An application names an effect (`EFFECT_CLICK`), and the service scales it with the settings of the user, the usage (alarm, touch), and the battery saver. The shell can play all the forms, and the dump keeps the history with the reason of each refusal:

```
$ cmd vibrator_manager synced oneshot 100
$ dumpsys vibrator_manager
17:36:10.545 | effect | finished | duration: 125ms | scale: NONE (1.00) | flags: 0
    | usage: COMMUNICATION_REQUEST | played: Step=100ms(amplitude=1.00, ...)
```

A device without the hardware simply does not declare the HAL. `Vibrator.hasVibrator()` returns false, and correct applications continue.

## A wire for the application {#sec-sensors-wire}

An application of an industrial product must close a relay on a GPIO, read a probe on I2C, or speak to a card on a UART. The answer of Android is short: an application cannot do it, and it is a choice. A wire has no user, no permission, and no arbitration; the device file belongs to `root`; the policy has `neverallow` rules against the opening of the serial ports and of `/dev/hidraw*` by the untrusted applications, and no type at all for the GPIO and I2C files, which are thus closed to everybody; `spidev`, `i2c-dev` and the old `/sys/class/gpio` are not in the GKI.

The usual shortcut is `chmod 666` and `setenforce 0`. It works in the laboratory, and it opens the hardware to every application of the device. Here are the correct ways, from the lightest to the most complete:

| Way | When | Cost |
|---|---|---|
| An existing subsystem | the wire is a button, a light, a sensor, a battery | a driver or a device tree node; the API exists |
| Own HAL and own system service | the function is a part of the product | [chapter 26](#ch-hal) and [chapter 37](#ch-new-service) |
| Own HAL called by one privileged application | one client | a stable AIDL HAL, and a policy for this application |
| `SerialManager` | a UART or a USB converter | configuration; see below |
| `UsbManager` | the device is on USB | nothing in the system |

: How an application reaches a wire {#tbl-sensors-wire}

Whatever the way, describe the *function* and not the wire. `setPump(true)` can check that the tank is not empty, refuse a second client, log who asked, and stop the pump when the client dies. `writeGpio(17, 1)` can do nothing of this, and the next version of the board will break it.

### Serial ports {#sec-sensors-serial}

[`SerialManager`]{.idx key="SerialManager"} existed for a long time as a hidden class for privileged applications. The product gives a list in the resource `config_serialPorts`, the application holds `SERIAL_PORT`, and `openSerialPort(path, speed)` returns the port. Android 17 adds a public API in `android.hardware.serial`, made for the serial ports that the user connects:

- `getPorts()` lists them with the vendor and product numbers, and a listener announces the changes;
- `requestOpen()` asks the user, as for a USB device, then returns a file descriptor;
- a daemon, `serialservice`, is the only process that opens the ports. The policy forbids the applications to go around it.

The daemon is optional: the product adds the package and sets `config_supportNativeSerialService`. Our virtual device does not have it, and `dumpsys serial` answers "Not connected to native service". Check it on your device before you design with this API; the UARTs of the board remain hidden from ordinary applications in all cases, and only `config_serialPorts` opens them.

::: {.history title="From the 2014 course"}
The slides show one table: a line for each device, with the Linux program that serves it (BlueZ through D-Bus, `libgps.so`, `wpa_supplicant`, the framebuffer) and a header file such as `sensors.h`, `gps.h` or `lights.h`. All these HALs were libraries, `sensors.<board>.so`, that `system_server` loaded in its own process. A defect in the library of a pressure sensor restarted the whole framework. Each is now a process with its own user, its own SELinux domain, and an AIDL interface ([chapter 26](#ch-hal)).

The way to add a sensor has also become shorter: a sub-HAL and a type of your own are enough, without any change in the framework.
:::

::: exercises
1. Run `sensors -t 1 -r 50 -n 1000 &` and `sensors -t 1 -r 100 -n 200` together. Predict the two periods, then look at `dumpsys sensorservice` while they run.
2. Read the rotation vector, and look at the list of active sensors in the dump. Which sensors of the HAL run, and at which rate?
3. `cuttlefish_sensor_injection rotate 30` aborts on the virtual device. Read the message in the log, then the method `setOperationMode()` of `device/generic/goldfish/hals/sensors/multihal_sensors.cpp`. Who prevents the injection?
4. Change `38-usb-gadget` to add a second serial port to the same gadget. How many interfaces does the host see (`dumpsys usb`)?
5. Write the configuration that gives `/dev/ttyACM0` to a user `opal` of your product, and the SELinux type to use. Which daemon creates the file with these rights?
6. A probe must be read each second during a month, by one application, on a device with a battery. Compare a sensor of a private type, a HAL with a service, and USB.
7. A tracker gives its first position after four minutes. Name three things to check, in order.
:::
