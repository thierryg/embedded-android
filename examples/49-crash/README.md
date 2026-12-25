# 49-crash: six crashes, and how to read their tombstones

* `crash.cpp`: a program that dies through a null pointer, an `abort()`, a buffer overflow, a use after
  free, a wrong `close()`, or an infinite recursion.
* `tombstone.py`, `tombstone.sh`: print the cause and the first backtrace of a tombstone, with the
  functions and the lines, from directories that contain the unstripped files.

The Makefile produces `bin/crash`, with symbols, which stays here, and `bin/stripped/crash`, which goes to
the device. Both have the same build identifier.

      make
      make check                       # 18 checks, about 25 seconds
      LLVM_BIN=$AA_WORK/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin \
          ./tombstone.py bin/tombstones/uaf.txt bin

The two memory errors are only detected because the test asks for GWP-ASan with environment variables.
Without them, `crash overflow` and `crash uaf` end normally: this is the reason why these errors live
for years. The program is copied to `/data/local/tests/unrestricted`, because the SELinux policy lets
`crash_dump` read this directory; a program in `/data/local/tmp` gives a tombstone without build identifiers.
