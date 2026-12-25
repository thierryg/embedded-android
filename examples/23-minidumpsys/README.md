# 23-minidumpsys - the principle of dumpsys

`minidumpsys SERVICE ARGS` asks a service for its state with `AIBinder_dump()`: it gives the write end
of a pipe, a second thread makes the call, and the main thread reads with a time limit. It prints
the same text as `dumpsys SERVICE ARGS`, then the size and the duration on the error output.

    make check
    adb shell /data/local/tmp/minidumpsys battery

`AServiceManager_checkService()` is not in the NDK, so the program looks for it with `dlsym()`; a
program of the platform would link with it. The option `-t` is the reason of the second thread: a
service that never returns from its `dump()` blocks the thread that called it, not the program.
