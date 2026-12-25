# Linux Essentials for the Platform Developer {#ch-linux-basics}

What must an Android platform developer know about Linux below the framework? Not how to assemble a
root file system by hand: the build of AOSP does it. But a new sensor, a relay or a radio module begins with
a driver, and the driver decides how simple the HAL above it will be. This chapter gives the parts of
Linux that are needed for that: the user space that Android replaces, the device model, the device
tree, one complete character driver, and the subsystems that often make a private driver useless.
The code is compiled for Linux 6.18 and runs on the unmodified kernel of the virtual device, and on
Linux 7.3.

## Two systems on one kernel {#sec-linux-userspace}

A "classic" embedded Linux system and Android share the kernel, and almost nothing above it.

| | Embedded Linux (Yocto, Buildroot) | Android |
|---|---|---|
| Toolchain | GCC or Clang, built for the board | Clang prebuilt in AOSP; NDK outside |
| C library | glibc or musl | bionic ([chapter 22](#ch-bionic)) |
| Commands | BusyBox or coreutils | toybox, `mksh` |
| First process | systemd, OpenRC, BusyBox `init` | Android `init` ([chapter 18](#ch-init)) |
| Files in `/dev` | `devtmpfs` and udev | `ueventd` |
| Root file system | FHS: `/usr`, `/lib`, `/var` | `/system`, `/vendor`, `/product`, `/data` |
| Users | persons and services | one identifier per application |
| Configuration | files in `/etc` | properties, resources, overlays |
| Communication | D-Bus, sockets | Binder |
| Security | users, sometimes SELinux | SELinux always, and in enforcing mode |

: The same kernel, two user spaces {#tbl-linux-two}

[toybox]{.idx key="toybox"} plays the part of BusyBox: one program, one symbolic link for each command. The
device has 210 of them in `/system/bin`. A second copy, `/vendor/bin/toybox_vendor`, serves the vendor
scripts, because a vendor process may not execute the programs of the system partition.

```
$ adb shell ls -l /system/bin/ls /vendor/bin/ls
lrwxr-xr-x 1 root shell  6 2009-01-01 00:00 /system/bin/ls -> toybox
lrwxr-xr-x 1 root shell 13 2009-01-01 00:00 /vendor/bin/ls -> toybox_vendor
```

Can a team keep its existing [Linux software]{.idx key="root file system!of embedded Linux"}? A static program runs without changes. A program
linked to glibc needs its own `ld-linux` and libraries, in a private directory. Neither is integrated:
no Binder, no permission, no SELinux domain until you write one. For a large existing stack, a Linux
virtual machine is cleaner than a mixture ([chapter 52](#ch-avf)). For a daemon that has a future in the
product, a port to bionic and to AIDL costs less over the years.

::: {.history title="From the 2014 course"}
Forty slides built a Linux user space by hand: a workspace directory with environment variables, a
toolchain made with crosstool-NG, a root file system filled with `mkdir`, the libraries of glibc or
uClibc copied one after the other, BusyBox 1.18, static device files made with `mknod`. The
exercise remains instructive. In products, Yocto and Buildroot do it, uClibc was replaced by musl
and uClibc-ng, `devtmpfs` replaced the static files, and nobody needs a home-made toolchain to build Android.
The cross-compilation question itself disappeared: the NDK is one download, and
`clang --target=aarch64-linux-android35` compiles for the device.
:::

## The kernel in one page {#sec-linux-kernel}

The kernel is one program, in one address space, whose parts are separated by conventions and not by
protection. Of the 38 million lines of Linux 7.3, 26 million are drivers, and a device uses a very small
part of them.

```{.stack caption="The kernel seen from a HAL" #fig-linux-kernel}
User space [gray]: HAL daemon | toybox, `init`, `ueventd` | framework
-- system calls: open, read, poll, ioctl, mmap --
Generic services [blue]: VFS, page cache | processes, scheduler | memory | network
Subsystems [green]: block, UFS, MMC | input, IIO, LED | DRM, V4L2, ALSA | USB, PCI, I2C, SPI
Drivers [orange]: storage host | touch, sensors | display, camera, codec | buses and gadgets
-- registers, interrupts, DMA --
Hardware [gray]: SoC | board
```

A driver never runs as a program of its own. Its functions are called in one of three contexts, and
most of the errors of beginners come from a wrong answer to the question "where am I?".

| Context | Called by | May sleep | Allocation | Lock |
|---|---|---|---|---|
| Process | a system call, a work queue, a kernel thread, a threaded interrupt | yes | `GFP_KERNEL` | `mutex` |
| Interrupt | the hardware, an `hrtimer` | no | `GFP_ATOMIC`, better none | `spinlock_t` |
| Softirq, tasklet, timer | the end of an interrupt | no | `GFP_ATOMIC` | `spinlock_t` |

: The contexts of the kernel {#tbl-linux-contexts}

Data that is shared between an interrupt and a system call needs a
[spinlock]{.idx key="kernel!spinlock"}, taken with
`spin_lock_irqsave()` in process context. If the handler needs to sleep, for example to
read a chip on an I2C bus, request a [threaded interrupt]{.idx key="interrupt!threaded"} with
`devm_request_threaded_irq()`: the handler then runs in a kernel thread and may sleep.

## The device model {#sec-linux-model}

Three kinds of objects describe the hardware: a [bus]{.idx key="device model!bus"} (PCI, USB, I2C, or
*platform* for the blocks of the SoC that no bus can discover), a *device* found on this bus, and a
*driver* that declares which devices it handles. When both are present, the bus calls the function
[`probe()`]{.idx key="device model!probe()"} of the driver with the device. The order of arrival does not matter.

Everything is visible in [`/sys`]{.idx key="sysfs"}. This is the driver of this chapter, loaded in the device:

```
# cd /sys/devices/platform/opal.0; cat uevent
DRIVER=opal
MODALIAS=platform:opal
# cat misc/opal/uevent
MAJOR=10
MINOR=267
DEVNAME=opal
# ls -l /dev/opal
crw------- 1 root root 10, 267 2026-12-24 17:00 /dev/opal
```

When an object appears, the kernel sends a [uevent]{.idx key="uevent"}, a small text message, on a netlink
socket. In Android, `ueventd` receives it. It creates the file in `/dev`, with the owner and the
mode given by the `ueventd.rc` files and the label given by SELinux ([chapter 19](#ch-initrc)). Without a
rule the file belongs to root, mode 0600, label `device`: no HAL can open it. This is what you see above.

```{.seq caption="From insmod to the file in /dev" #fig-linux-model}
participants: init or modprobe, Platform bus, opal driver, ueventd
init or modprobe -> Platform bus: insmod opal.ko: driver "opal"
Platform bus: device found in the device tree, compatible "example,opal"
Platform bus -> opal driver: probe(device)
opal driver -> Platform bus: misc_register(): class misc, 10:267
Platform bus --> ueventd: uevent add, DEVNAME=opal
ueventd: mknod /dev/opal, chown, chmod, label
```

`MODALIAS` gives the opposite direction: the device exists and the driver is not loaded yet. `modprobe`
looks for this string in `modules.alias`, which `depmod` made from the `MODULE_DEVICE_TABLE()` of each
module. In a desktop distribution, udev does it for every device. Android normally does not: the lists of
[chapter 56](#ch-kernel) load what the product needs, in a known order. `ueventd` loads modules by alias
only when a line `modalias_handling enabled` in a `ueventd.rc` asks for it.

## The device tree {#sec-linux-dt}

A PCI or USB device tells its identity. A block of the SoC, or a chip on an I2C bus, does not. The
[device tree]{.idx key="device tree"} describes them: a tree of nodes with properties, compiled by `dtc` to
a binary file that the bootloader gives to the kernel.

```{.c include="46-char-driver/opal.dts" snippet="node"}
```

`compatible` selects the driver; the driver has the same string in its table. The standard properties
(`reg`, `interrupts`, `clocks`, `resets`, `*-supply`, `*-gpios`) are read by the core of the kernel; a
private one starts with the name of the vendor. The format of each node is defined by a schema in
`Documentation/devicetree/bindings`, and `make dtbs_check` verifies it. The tree describes the hardware, not
a policy: "this resistor is 10 kOhm" belongs there, "use mode 3" does not.

In Android the binary trees are in `vendor_boot` (the SoC) and in the partition
[`dtbo`]{.idx key="partition!dtbo"} (the board). The bootloader merges both, chooses among several overlays
when the image contains more than one board revision, and passes the result
([chapter 60](#ch-porting)). The running tree is in `/proc/device-tree`. On the x86 virtual device it is almost empty:
ACPI and PCI describe the hardware. This is why the driver below can also create its device by itself.

## A complete driver {#sec-linux-driver}

`examples/46-char-driver/opal.c` is a [character driver]{.idx key="driver!character"}: a file in `/dev` that
gives a stream of measurements. The fictional device measures at a regular period. A high-resolution timer
stands for its interrupt, so the driver runs on any machine; every other part is what real
hardware needs.

The interface comes first, since it cannot change once a HAL uses it. All the types have a fixed size,
and the unused field must be zero, so that a later version can give it a meaning:

```{.c include="46-char-driver/opal_ioctl.h" snippet="uapi"}
```

The time stamp is `CLOCK_BOOTTIME`, the clock of the Android sensors: a sample can be compared with those of
other sensors, also after a suspend. The state is one structure per device, never global variables:

```{.c include="46-char-driver/opal.c" snippet="state"}
```

The interrupt stores the sample and wakes the readers. When the queue is full, the driver counts the loss
and the reader sees it as a hole in the sequence numbers. To hide a loss is the worst choice.

```{.c include="46-char-driver/opal.c" snippet="irq"}
```

`read()` is where most of the subtle points are: it waits without holding a lock, gives up at once
for a non-blocking file, and returns `-ERESTARTSYS` for a signal, without which a process that waits could
not be killed.

```{.c include="46-char-driver/opal.c" snippet="read"}
```

Each value that comes from user space is hostile. It is copied once with `copy_from_user()`, then checked;
to read it twice would let another thread change it between the check and the use.

```{.c include="46-char-driver/opal.c" snippet="ioctl"}
```

`probe()` obtains the resources. The functions [`devm_*`]{.idx key="driver!managed resources (devm)"} attach each one to the device; the
kernel releases them in reverse order, on an error as well as at the removal, and the old `goto` ladders
disappear. The device file is registered last: from this line on, another process can open it.

```{.c include="46-char-driver/opal.c" snippet="probe"}
```

`opalctl` is the client. The test runs it in a small virtual machine that boots the same GKI image, then
in Android:

```
# ./opalctl read 3
     0     2400.990989 s   100
     1     2400.995980 s    99
     2     2401.000963 s    98
lost: 0
# ./opalctl test
ok    poll() waits for a sample
ok    too small a buffer: EINVAL
ok    bad pointer: EFAULT
ok    a slow reader sees the losses
...
```

::: tip
Test a driver in a virtual machine first: a crash costs one second. Enable the checks of the
kernel in a debug build: `CONFIG_PROVE_LOCKING` finds a lock taken in the wrong context even when nothing
goes wrong, `CONFIG_KASAN` finds accesses outside of a buffer, `CONFIG_DEBUG_ATOMIC_SLEEP` finds a sleep
in an interrupt.
:::

### What the books of 2014 still say {#sec-linux-api}

Internal interfaces have changed much, and old examples do not compile. The functions of the left column
were on the slides; each was looked up in the headers of Linux 7.3.

| 2014 | Today |
|---|---|
| `register_chrdev()` with a chosen major | `misc_register()`, or `cdev_device_add()` for many devices |
| `ioctl` in `file_operations` | `unlocked_ioctl` and `compat_ioctl` |
| `interruptible_sleep_on()` | removed; `wait_event_interruptible()` |
| `init_timer()`, `hrtimer_init()` | removed; `timer_setup()`, `hrtimer_setup()` |
| `do_gettimeofday()`, `xtime` | removed; `ktime_get_ts64()`, `ktime_get_boottime_ns()` |
| `check_mem_region()`, `ioremap_nocache()` | removed; `devm_platform_ioremap_resource()` |
| `request_irq()` with `SA_INTERRUPT` | `devm_request_irq()`, `devm_request_threaded_irq()` |
| `lock_kernel()` (big kernel lock) | removed; one lock for each data structure |
| `blk_init_queue()` | removed; multi-queue: `blk_mq_alloc_disk()` |
| `add_mtd_partitions()` | removed; `mtd_device_register()` |
| `register_framebuffer()` | exists for old drivers; new ones use DRM/KMS |
| `create_proc_entry()` | removed; `proc_create()`, or better sysfs and debugfs |
| `printk(KERN_ERR ...)` | `dev_err()`, `dev_err_probe()`: with the name of the device |
| `remove()` returns `int` | returns nothing: a removal cannot fail |

: The interfaces of the slides, and those of Linux 7.3 {#tbl-linux-api}

Two additions help to write correct code. `guard(mutex)(&lock)` takes a lock and releases it at the end
of the block, whatever the way out. And a driver can be written in Rust, where the compiler
refuses many of the errors of this section ([chapter 56](#ch-kernel)).

## Use a subsystem before you write a driver {#sec-linux-subsystems}

The driver above is good for learning, and usually wrong for a product. Its interface is private: no
existing tool, HAL or test knows it. Linux has a subsystem for nearly every kind of device. It gives the user
space interface, the buffers, the power management; the driver keeps only what is specific to the chip:
half of the acceleration, light and pressure drivers of Linux 7.3 have fewer than 360 lines. Often the
driver for your chip already exists.

| Hardware | Subsystem | Interface in user space | Used in Android by |
|---|---|---|---|
| Buttons, touch panels, encoders | `input` | `/dev/input/event*` | `system_server`, directly: no HAL |
| Accelerometer, ADC, pressure, current | [IIO]{.idx key="IIO"} | `/sys/bus/iio`, `/dev/iio:device*` | sensors HAL, power statistics HAL |
| Indicator, backlight | `leds`, `backlight` | `/sys/class/leds/*/brightness` | lights HAL |
| Relays, single wires | GPIO | `/dev/gpiochip*` | your HAL |
| Vibrator | `input` (force feedback), `leds` | `/dev/input/event*` | vibrator HAL |
| Battery, charger | `power_supply` | `/sys/class/power_supply` | health HAL |
| Temperature, fans | `thermal`, `hwmon` | `/sys/class/thermal` | thermal HAL |
| Codec, microphone | ALSA, ASoC | `/dev/snd/*` | audio HAL |
| Camera, video codec | V4L2, media controller | `/dev/video*`, `/dev/media*` | camera HAL, Codec2 |
| Display | DRM/KMS | `/dev/dri/card*` | composer HAL |
| CAN bus | network | socket `AF_CAN` | vehicle HAL |
| Serial module (GNSS, modem) | `tty`, `serdev`, `gnss` | `/dev/ttyS*`, `/dev/gnss*` | GNSS HAL, radio HAL |
| Microcontroller on SPI or I2C | `spidev`, `i2c-dev`, `mfd` | `/dev/spidev*`, `/dev/i2c-*` | your HAL, for prototypes |

: Which subsystem for which hardware {#tbl-linux-subsystems}

The first row shows what a standard interface is worth. A driver for a rotary knob that registers an input
device works in every application, without one line of Android code; a key layout file translates the codes
([chapter 34](#ch-windows)). The virtual device has six [input devices]{.idx key="input!device"}:

```
$ adb shell grep Name /proc/bus/input/devices
N: Name="Power Button"
N: Name="Sleep Button"
N: Name="Cuttlefish Vhost User Rotary 0"
N: Name="Cuttlefish Vhost User Keyboard 0"
N: Name="Cuttlefish Vhost User Switches 0"
N: Name="Cuttlefish Vhost User Multitouch Touchscreen 0"
```

Two old habits to give up. The files `/sys/class/gpio/export` are obsolete, and the GKI does not contain
them: use the [GPIO character device]{.idx key="GPIO!character device"} `/dev/gpiochip*` with the ioctls of
`linux/gpio.h`, where the kernel releases the line when the process dies. And `/dev/mem` does not exist in Android: a
process that needs registers has to use UIO, or a real driver. `spidev` and `i2c-dev` are not in the GKI
either; a prototype that needs them must build them as modules.

## From the driver to the application {#sec-linux-path}

![From the chip to the application](figures/ch46-path.pdf){#fig-linux-path width=78%}

On Android, no application and no framework class opens the file of a driver. The path is always
the same, and each step has its own chapter:

1. the driver is a module in `vendor_dlkm` ([chapter 56](#ch-kernel));
2. a line of `/vendor/etc/ueventd.rc` gives the file to the user of the HAL:

```{.default include="46-char-driver/aosp/ueventd.opal.rc"}
```

3. the SELinux policy of the vendor gives it a type, and opens it to one domain. The `ioctl` commands
   are allowed one by one ([chapter 49](#ch-selinux)):

```{.default include="46-char-driver/aosp/sepolicy/opal.te"}
```

4. the HAL opens the file, and offers an AIDL interface with units and errors that do not depend on the
   chip ([chapter 25](#ch-aidl) and [chapter 26](#ch-hal));
5. a system service uses the HAL, checks the permission of the caller and shares the device between
   applications ([chapter 37](#ch-new-service)).

Is the kernel the right place for your code? Move to the HAL everything that is not time critical and does
not need an interrupt: conversions, calibration, filters, protocols. A crash of the HAL costs a restart of
one process; a crash in the kernel restarts the device. The HAL can be updated and tested alone, and is not
under the GPL.

::: note
The [license]{.idx key="license!GPL, modules"} of the kernel has consequences for the vendor. A module that uses a symbol marked
`EXPORT_SYMBOL_GPL` must declare `MODULE_LICENSE("GPL")`; the kernel refuses to load it otherwise.
The 2014 course already warned: "nobody is immune to the GPL". A customer who receives a device can request
the sources of its kernel and of its GPL modules.
:::

::: exercises
1. Load `opal.ko` on the virtual device. Find the driver, the device, the class and the file in `/sys`, and
   print the messages of the kernel with `toybox uevent` during `insmod`. What creates `/dev/opal`?
2. Add a command `OPAL_IOC_GET_STATS` to the driver, which returns the counters. Explain how an old
   `opalctl` and a new driver, then the reverse, behave.
3. Remove the `spin_lock_irqsave()` of `opal_tick()` and look for a failure with several readers. Why is it
   hard to see, and which kernel option finds it?
4. `opalctl` is started twice at the same time. Which samples does each process receive? Change the driver so
   that each reader gets every sample. What does it cost?
5. Write the device tree node of an accelerometer on an I2C bus with one interrupt line, with the help of its
   binding in `Documentation/devicetree/bindings/iio/accel`.
6. Your board has a buzzer connected to a PWM output. Find the existing driver, the subsystem, the
   interface and the Android component that could use it. How many lines do you write?
7. A driver works in your virtual machine and `insmod` fails on the device with "Unknown symbol". Give the
   possible causes, and the command that separates them.
:::
