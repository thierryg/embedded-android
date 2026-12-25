# 39-power-cut: which writes survive

`update.c` changes a file with one of five methods, then calls the ioctl `F2FS_IOC_SHUTDOWN`:
from there f2fs writes nothing more, as if the power was cut. `powercut.sh` does it on a volume of
128 MB in a loop device, mounts the volume again, and prints what remains. No reboot, and the
result is the same at each run:

    make check
    # powercut.sh
    method       cut         after the restart
    truncate     nosync      speed=1, 8 bytes
    rename       nosync      speed=1, 8 bytes
    rename-sync  nosync      speed=1, 8 bytes
    append       nosync      0 records of 100
    append-sync  nosync      100 records of 100
    truncate     checkpoint  NO CONTENT, 8000 bytes
    rename       checkpoint  NO CONTENT, 8000 bytes
    rename-sync  checkpoint  speed=2, 8000 bytes
    append       checkpoint  0 records of 100
    append-sync  checkpoint  100 records of 100

- `nosync`: the cut comes at once. The old state is intact; what was not followed by `fsync()` is lost.
- `checkpoint`: f2fs had the time to write its metadata, but not the data. The new name exists and
  the file has the right size, full of zeros. Only `fsync()` before `rename()` prevents it.
- `powercut.sh 100` uses a small file, that f2fs keeps in the inode: the defect does not appear.
  A test with small files proves nothing.

The program needs root (loop device, mount) and `make_f2fs`, which are in a userdebug build.
