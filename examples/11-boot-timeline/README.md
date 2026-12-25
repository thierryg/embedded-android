# 11-boot-timeline: the timeline of the last boot

`boot_timeline.py` (and `boot_timeline.sh`, the same in bash and awk) merges two records that every
Android device keeps: the properties `ro.boottime.*` written by init, and the events `boot_progress_*`
of the framework.

    adb root                    # the user shell does not see ro.boottime.*
    adb shell getprop > getprop.txt
    adb logcat -d -b events -v monotonic > events.txt
    ./boot_timeline.py getprop.txt events.txt

The buffer of events is small: run it soon after the boot. `make check` does all of this on the
virtual device and compares both versions. Expected: `11-boot-timeline: 4 passed, 0 failed`.
