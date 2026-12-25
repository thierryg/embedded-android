# 33-audio-hal: play a sound without AudioFlinger

`halplay` is a client of the AIDL audio HAL (`android.hardware.audio.core.IModule`). It lists
the ports and the routes of the module, then does what AudioFlinger does for a mixer thread:
port configurations, patch, output stream, and commands through the Fast Message Queues.
`fmq.h` is a small implementation of these queues: shared memory, two counters, and a futex.

    make            # the first time: fetches the AIDL files and compiles the stubs (2 minutes)
    make check
    ../cuttlefish/cvd.sh sh '/data/local/tmp/halplay -l'

| File | Role |
|---|---|
| `fetch.sh` | AIDL files of the HAL from AOSP, at the revisions of the build, and generation of the stubs |
| `stubs.sh` | compiles the generated files |
| `fmq.h` | the message queue |
| `halplay.cpp` | the client |

The program runs as root on a `userdebug` build: on a product, SELinux only lets
`audioserver` find this service. It plays while AudioFlinger is in standby: a real HAL may
refuse a second stream on the same output (`maxOpenStreamCount`).
