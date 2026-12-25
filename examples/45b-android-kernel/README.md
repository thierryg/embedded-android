# 45b-android-kernel: what Android adds to Linux

* `ack_diff.py`, `ack_diff.sh`: what the Android kernel of our device changes in a directory of Linux
  6.18.32, from two small downloads: `./ack_diff.py mm fs/f2fs`, `./ack_diff.py -n drivers/android`.
* `shared.c`: memory shared by file descriptor, with a sealed memfd (instead of ashmem) and with a
  DMA-BUF heap (instead of ION).
* `hook/meminfo_hook.c`: a module attached to a vendor hook; it adds a line to `/proc/meminfo`.
  The GKI for x86_64 does not export this hook, so `make` shows the error of the link.
* `ack-kernel.sh`, `ack.config`: a small kernel from the same commit, with all the hooks;
  `hookvm.sh` loads the module in it, in QEMU.

      make check          # without the kernel: about 20 seconds
      make hook check     # with it: 260 MB to download, 1.4 GB of disk, 3 to 10 minutes the first time

The kernel needs the packages `bison flex libelf-dev libssl-dev bc cpio`, the virtual machine
`qemu-system-x86_64`, a static `busybox` and `/dev/kvm`. `hookvm.sh` prints:

    Linux 6.18.32
    before: 0 line
    OpalBuffers:          42 kB
    after: 0 line
