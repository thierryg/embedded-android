# 31b-updater: a system update application

Opal Updater asks a server for an update, gives it to `update_engine`, shows the progress, restarts the
device, and judges the result after the first boot on the other slot.

| File | Role |
|------|------|
| `UpdateController.java` | the state machine in front of `update_engine` |
| `Release.java` | the offer of the server, checked before it is shown |
| `CheckJob.java`, `BootReceiver.java` | daily check, verdict after a restart |
| `MainActivity.java` | the only screen |
| `CommandReceiver.java` | the same commands for scripts |
| `make-release.py`, `make-release.sh` | describe an OTA package for the server (Python and bash) |
| `Android.bp` | how it would be declared in the source tree |

Run:

    make                # bin/opalupdater.apk, signed with the public test key of the platform
    make check          # a complete update on a second virtual device: about three minutes

The package used by the test is made by `../44-ota`. It contains a few small partitions of the running
version: the system stays the same, but runs from the other slot. The test plays the server with
`../44-ota/serve.c`, stops the update in the middle, kills the application, and restarts the device.

By hand, on a `userdebug` device:

    adb install bin/opalupdater.apk
    adb shell am start -n org.example.opal.updater/.MainActivity
    adb shell am broadcast -n org.example.opal.updater/.CommandReceiver -a CHECK --es url URL
    adb shell am broadcast -n org.example.opal.updater/.CommandReceiver -a STATE

Expected result: `15 passed, 0 failed`.
