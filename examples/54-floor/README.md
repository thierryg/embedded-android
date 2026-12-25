# 54-floor: the smallest user space on the kernel of Android

How much of the memory and of the boot time of Android belongs to its kernel? `floor.sh` boots the
generic kernel image (the one that `45-gki-module` downloads) in QEMU, with a root file system that
contains BusyBox and one script, `init`. It prints the time of the first program and the memory used.

    ./floor.sh 5                 # five runs; MEM=3072 CPUS=3 by default
    make check

It needs KVM, `qemu-system-x86_64`, `cpio`, and a static `busybox`. Expected result:
`2 passed, 0 failed`, with 0.5 to 2.5 s and 84 to 113 MB in our 13 runs on a loaded machine.

The comparison with Android has limits: Cuttlefish uses another virtual machine monitor (crosvm) with
many more devices, and loads about sixty modules that are absent here.
