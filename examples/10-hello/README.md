# 10-hello: a first native program

A C program compiled with the NDK, copied to `/data/local/tmp`, and started with `adb`.

    make            # bin/hello, for x86_64 (ABI=aarch64 for an ARM device)
    make check      # run it in the virtual device of ../cuttlefish/cvd.sh

With your own phone: `AA_ADB=adb make ABI=aarch64 check`. `/data/local/tmp` is the only
directory in which the user `shell` may both write and execute.
