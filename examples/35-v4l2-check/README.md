# 35-v4l2-check: qualify a V4L2 camera before the HAL

`v4l2check.sh` runs on the device and uses `v4l2-ctl`, present in the vendor image of Cuttlefish
(on another product, add the package `v4l2-ctl` to the image). It checks what a camera HAL needs from the
driver: capabilities, format, rate, no hole in the numbers of the frames, monotonic timestamps.

    make check
    # v4l2check.sh /dev/video2 1280 720 NV12 30     a real camera
    # v4l2check.sh -v                               the virtual camera of the kernel (vivid)
    /dev/video1: vivid, 640 x 360 NV12, 25/s
    ok    capture and streaming
    ok    format: 640/360 NV12
    ok    50 frames, rate 24.96/s
    ok    no frame lost by the driver
    ok    timestamps grow, monotonic clock

Two failures to try with `-v`: `1000 700 NV12 25` (the driver changes the size to 1280x720 and
reports no error) and `1920 1080 NV12 60` (the driver delivers 30 frames per second).

With `-v` the script loads `vivid.ko` for a few seconds and unloads it.
