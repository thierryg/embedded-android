# 51-costs: what do elementary operations cost?

`costs.cpp` measures thirteen operations, from a mutex to the start of a program, and prints the median
of 41 batches in nanoseconds. It runs as the user `shell`, without root.

    make
    make check                       # runs it on the device and verifies the orders of magnitude

It is a benchmark that you can read completely. Compare your board with the table of the chapter, and
compare two versions of your kernel. `AServiceManager_checkService()` belongs to the platform, not to the
NDK: the program looks for it with `dlsym()`, and omits the line if it is missing.
