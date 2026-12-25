# 22-cow - copy on write, measured

After the fork, a child of the zygote uses the pages of the zygote until one of the two
writes in them. `collect.sh` runs on the device as root and prints `smaps_rollup` for the
zygote and its children; `cow.py` and `cow.sh` turn it into a table (same options, same output).

```
../cuttlefish/cvd.sh adb shell su root sh < collect.sh > data.txt     # or: adb shell ...
./cow.sh -n 8 < data.txt
```

The column `zygote` counts the dirty shared pages. A page can be dirty and shared in two
cases only: it was written before a fork, or it belongs to a shared memory. Ashmem and memfd
regions that two applications share are counted too; on the test device they are small.

`make check` runs the two programs on the same data. It changes nothing on the device.
