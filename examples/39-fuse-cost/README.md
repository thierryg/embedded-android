# 39-fuse-cost: what shared storage costs

`fusecost.c` writes and reads a file, then creates, lists, opens and deletes small files, in each
directory of its command line. Three directories of the same partition give three results:

    make check                          # compiles, measures on the device
    adb push bin/fusecost /data/local/tmp/
    $ fusecost /sdcard/Download /sdcard/Android/data/com.android.shell/files /data/local/tmp
    ---- MB/s ---- ------------ us per file ------------
     write   read   create   list   stat   open   delete
       109   2377  16514.3  109.9    6.2  480.0  11653.8  /sdcard/Download
       291   2502     69.1    0.9   31.1   25.5     54.0  /sdcard/Android/data/.../files
       243   2959     12.0    0.3    1.2    1.8      9.1  /data/local/tmp

- `/sdcard/Download` goes through FUSE and `MediaProvider`: a row of the database for each file.
- `/sdcard/Android/data` goes through FUSE too, but a BPF program sends the requests to the file
  system below without waking `MediaProvider`.
- The rates are of the same order everywhere: with *FUSE passthrough*, the data do not cross the daemon.

The numbers change with the load of the device; the ratios are what matters. The user counts: as
root, the creation in `/sdcard/Download` is faster, because `MediaProvider` does not record the
files of root.
