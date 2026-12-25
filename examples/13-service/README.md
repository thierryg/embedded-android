# 13-service: a daemon started by init

`opald.c` is a daemon that receives its socket from init; `opald.rc` describes the service: user,
groups, socket, restart, and two actions. The test installs both in `/system` of a **second**
virtual device (`CVD_NUM=2`), because that needs `adb remount` and two restarts, then checks what
init does: socket, identity, `oom_score_adj`, triggers, restart after a crash.

    make check      # about 90 s; the second device is stopped at the end

Expected: `13-service: 12 passed, 0 failed`.

`init` refuses to create a socket that has no label of its own ("Failed to bind socket ... Permission
denied"), so the test also adds a line to `file_contexts`.

The service borrows the SELinux domain `su`, which exists only in userdebug and eng builds. On a
product, write a domain for the daemon and remove the line `seclabel`.
