# 10c-ndkstub: stub libraries, or how the NDK is made

The `.so` files of the NDK contain no code. They are generated from the `.map.txt` files of
AOSP by `build/soong/cc/ndkstubgen`. This example does the same outside of the tree.

| File | Role |
|:-----|:-----|
| `mapstub.py`, `mapstub.sh` | generator of stubs; same output as `ndkstubgen` (compared byte for byte) |
| `liblog.map.txt` | interface of `liblog`, copied from AOSP (Apache 2.0) |
| `logtail.c` | reads the log with functions that the NDK leaves out; links with our stub only |
| `libopal.map.txt`, `opal.h`, `libopal.c` | a library of our own, with levels and surfaces |
| `client.c` | program of a partner, who has the stub and the header but not the library |
| `aosp/Android.bp` | the same library in the tree (not compiled here) |

    make            # bin/stub/*.so, bin/libopal.so, bin/logtail, bin/client
    make check      # generators, messages of the linker, then the programs on the device

    ./mapstub.py --api 35 --arch arm64 --systemapi liblog.map.txt /tmp/liblog
    44 symbols      # /tmp/liblog.c, /tmp/liblog.map, /tmp/liblog.list

Expected result: `13 passed`. When `$AA_WORK/aosp/build/soong` holds the sources of AOSP, the
test also runs the official generator; without it, 12 checks remain.

A symbol of the system API is not a promise to applications: `logtail` works from
`/data/local/tmp`, where the linker allows the libraries of the system, not inside an application.
