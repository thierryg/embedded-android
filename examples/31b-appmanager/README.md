# 31b-appmanager: an application manager that starts with Android

Opal Apps brings the device to the state described by `policy.json`: applications required, forbidden,
disabled, or suspended. It works after each boot, every day, and when a package is installed; it also shows
the list of applications, with the usual actions.

| File | Role |
|------|------|
| `Policy.java` | what is wanted: reads `policy.json` |
| `Inventory.java` | what is present: reads `PackageManager` |
| `Plan.java` | the difference between the two, a pure function |
| `Actions.java` | install, remove, disable, suspend, stop |
| `Reconciler.java`, `ReconcileJob.java` | execute the plan, now or every day |
| `BootReceiver.java` | the start with Android |
| `AppsApplication.java` | worker thread, and reaction to new packages |
| `MainActivity.java`, `CommandReceiver.java` | the screen, and the same thing for scripts |
| `Android.bp`, `privapp-permissions-opal.xml` | how it would be integrated in an image |

Run:

    make                # bin/opalapps.apk, signed with the public test key of the platform
    make check          # on a second virtual device, with a restart: about three minutes

By hand, on a `userdebug` device:

    adb install bin/opalapps.apk
    adb shell am start -n org.example.opal.apps/.MainActivity
    adb shell am broadcast -n org.example.opal.apps/.CommandReceiver -a PLAN

The rules are read from `files/policy.json`, `/product/etc/opal/policy.json`, or the assets, and the packages
from `files/repository/`, `/product/opal/apps/`, or an https address.

Expected result: `11 passed, 0 failed`.
