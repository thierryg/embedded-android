# 25-procmem - who uses the memory

`collect.sh` runs on the device and copies the numbers of `/proc/*/smaps_rollup`; `procmem.py` and
`procmem.sh` run on the PC and add them for each class of importance. The kernel walks all the pages
of a process for each reading, so the collection takes a few seconds of processor time.

    adb push collect.sh /data/local/tmp/
    adb shell su root sh /data/local/tmp/collect.sh > memory.txt
    ./procmem.py -n 20 memory.txt
