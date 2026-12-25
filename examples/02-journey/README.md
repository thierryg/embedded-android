# 02-journey: follow a touch and a connection through the system

Three small tools for the tour of chapter 2.

- `tap.c` creates a virtual touch screen with `/dev/uinput` and puts a finger on it. The event
  starts in the kernel, like that of a real panel, and crosses EventHub, InputReader and
  InputDispatcher. `input tap`, in comparison, injects the event in InputDispatcher.
- `netpath.c` connects a socket twice, with the C library then with raw system calls, and prints
  the mark of the socket (`SO_MARK`). The first one shows the network chosen by `netd`.
- `snapshot.sh` (in Android, as root) lists the processes and their executables. `owners.py` and
  `owners.sh` (on this machine) count them by partition, modules (APEX) included.

Run:

    make            # bin/tap, bin/netpath
    make check      # the tests, on the device of ../cuttlefish/cvd.sh

By hand:

    adb push bin/tap /data/local/tmp/ && adb shell /data/local/tmp/tap 500 500
    adb shell getevent -lt          # in another terminal, to see the events of the kernel
    adb shell su root sh /data/local/tmp/snapshot.sh > snapshot.txt && ./owners.py -l snapshot.txt

Expected result: `8 passed, 0 failed`. The user `shell` may open `/dev/uinput` because it belongs to
the group `uhid`; an application may not.
