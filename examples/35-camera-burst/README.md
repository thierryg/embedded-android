# 35-camera-burst: one exposure per request

`burst.c` lists the cameras, then sends a burst of requests with exposures of 1, 2, 4, 8, and
16 ms, and prints when each frame started, when its metadata and its picture arrived, and how
bright it is. It uses the camera NDK (`libcamera2ndk`), without any application.

    make check
    ../cuttlefish/cvd.sh adb shell /data/local/tmp/burst -c 1 -n 16
    ../cuttlefish/cvd.sh adb exec-out cat /data/local/tmp/burst.jpg > burst.jpg

| Option | Meaning |
|---|---|
| `-l` | only list the cameras |
| `-c ID` | camera to use, `0` by default |
| `-n N` | length of the burst, up to 32 |
| `-s WxH` | size of the stream |
| `-j FILE` | take a JPEG picture after the burst |

Expected result: the brightness grows with the exposure of the *same* line, and the results
follow each other at the rate of the sensor (33 ms). The shell has the permission `CAMERA`; an
application must ask for it.
