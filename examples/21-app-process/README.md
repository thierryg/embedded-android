# 21-app-process: a command line tool in Java

The old `am`, `pm` and `input`, and today `svc`, `content`, `uiautomator` or `bmgr`, are Java programs that no
application contains: a script sets `CLASSPATH` and starts `app_process` with the name of a class.
This example builds one with the tools of an application (its APK is only a container of
`classes.dex`).

    make check
    adb shell /data/local/tmp/apptool runtime     # the process, its class loader, its heap
    adb shell /data/local/tmp/apptool procs       # the processes known by ActivityManager
    adb shell /data/local/tmp/apptool packages    # a Context without an application
    adb shell /data/local/tmp/apptool watch 60    # each start and end of a process, live

(The test removes the two files; copy them again with `adb push apptool bin/apptool.apk
/data/local/tmp/`.) The tool has the user and the permissions of its caller. The interfaces that
`android.jar` hides are reached by reflection: the checks of ART on hidden interfaces are enabled by
zygote, for applications only. `aidl/` holds a copy of the hidden interface `IProcessObserver`, for the
compiler; the class of the framework is used at run time.
