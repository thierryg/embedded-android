# 54-meld: glibc and Bionic side by side

The smallest hybrid system: `linux.c` is compiled for GNU/Linux, `android.c` with the NDK. Both run on
the same Android device and talk through an abstract UNIX socket. The kernel does not know the C
library; the only things that the first program misses are its loader and `libc.so.6`, which the
test copies from this machine.

    make            # bin/linux (compiler of this machine) and bin/android (NDK)
    make check      # the machine and the device must have the same processor

Expected result: `3 passed, 0 failed`. In a product, the GNU/Linux part would be a complete root file
system in a container, with its own SELinux domain (see chapter 54).
