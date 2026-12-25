# 26-abx - read the binary XML files of the system

`packages.xml`, the settings, the permissions: since Android 12, most state files in `/data/system`
are binary XML (ABX). On the device, `abx2xml FILE -` prints them. These programs do the same on the
PC, for a copy from a device that does not start any more:

    adb exec-out su root cat /data/system/packages.xml > packages.xml
    ./abxread.py packages.xml | grep -A3 'org.example'

`abxread.sh` needs only `od` and `awk`. Both print the same text as `abx2xml`, except for real numbers
that are not whole: they are printed as bits. `types.abx` contains one value of each type of the format.
