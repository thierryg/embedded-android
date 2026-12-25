# 46-char-driver: a character driver for Linux 6.18 and later

* `opal.c`: platform driver and misc device; `read()`, `poll()`, `ioctl()`, sysfs. The device is
  simulated with a timer, so it runs on any machine.
* `opal_ioctl.h`: the interface with user space; `opalctl.c`: the program that uses and tests it.
* `opal.dts`: how a board describes the device; `aosp/`: files for a product (not compiled here).

      make check                                        # the GKI in QEMU, then the running device
      make linux KDIR=/path/to/a/kernel/build           # another kernel, 6.18 or later

The first build fetches 80 MB of headers and scripts (see `../45-gki-module/kernel.sh`). The virtual
machine needs `qemu-system-x86_64`, `busybox` (static) and `/dev/kvm`; without them, this part is
skipped. On the device the module is loaded, tested, unloaded, and the files are removed.

Expected: `opalctl test` prints 12 lines `ok` in the virtual machine and 12 in Android.
