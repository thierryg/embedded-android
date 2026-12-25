# 39-scoped-storage: the shared storage seen by an application

`scoped.sh` runs on the device as root. It takes the user id of an application without any
storage permission, and tries to list, read and create files:

    make check                          # needs a device, and root
    adb push scoped.sh /data/local/tmp/
    # /data/local/tmp/scoped.sh
    ls /sdcard/Download                          ok, no output
    cat /sdcard/Download/report.pdf              cat: ...: Permission denied
    echo mine > /sdcard/Download/mine.txt        ok, no output
    ls /sdcard/Download                          mine.txt
    ...

The mode bits have no part in these answers: `MediaProvider` receives the requests through FUSE
and decides with the owner of each file, that it keeps in its database. The argument of the script gives
another package: try one that has the access to all files.

The SELinux context remains the one of `su`: the script shows the rules of `MediaProvider` only.
