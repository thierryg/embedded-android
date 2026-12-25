# 45-gki-module: a module for the unmodified kernel of the device

* `kernel.sh prepare` fetches what Google publishes for the GKI build of the device (headers,
  configuration, checksums of the symbols, kernel image) and the scripts of the kernel, and prepares
  `$AA_WORK/gki` (80 MB). `kernel.sh module DIR` compiles a module, `kernel.sh vm FILE...` boots the
  same GKI in QEMU with some files and runs the script `run`.
* `hello.c`: the smallest useful module, `/proc/opal_hello`.
* `outside/`: a module that uses a symbol outside of the list; its build must fail.
* `kmi.py`, `kmi.sh`: compare the symbols of modules with a `Module.symvers`.

      make check
      ./kmi.py -v $AA_WORK/gki/kernel_x86_64_Module.symvers bin/hello.ko

The compiler is the Clang of the NDK. This is good enough to learn and to test; a product uses the
DDK, with the toolchain of the kernel branch (see `../46-char-driver/aosp/BUILD.bazel`). On another
device, change `BUILD` and `COMMIT` in `kernel.sh`: both are in `uname -r`.
