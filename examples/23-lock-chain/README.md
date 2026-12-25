# 23-lock-chain - who blocks whom

When the Watchdog kills `system_server`, or when an application does not respond, `/data/anr` receives
the stacks of all the threads. The thread that the report names is usually a victim: it waits for a
lock held by another thread, which waits for a third one. `lockchain.py` and `lockchain.sh` (same
output) follow these links and print the last thread, the one that really does something.

    make check
    adb shell su root cat /data/anr/anr_2026-... | ./lockchain.py

The test runs `Locks.java`, which blocks four threads on purpose, and sends it `SIGQUIT` to obtain a dump.
