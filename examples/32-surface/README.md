# 32-surface: two layers without View, HWUI, or OpenGL

A `SurfaceView` gives its surface to a native thread, which creates two layers below it and drives
them with the public NDK API:

* `opal-buffer` receives a new image at each vsync, from a pool of three `AHardwareBuffer`; the
  release fence of the display protects each buffer;
* `opal-color` has no buffer: SurfaceFlinger gives its color to the composer (`SOLID_COLOR`);
* one `ASurfaceTransaction` per frame changes both layers, with the frame timeline that
  `AChoreographer` proposed.

      make check
      adb logcat -s OpalSurface
      120 frames, 0 vsync without a free buffer, 0 never displayed
      vsync to latch: 16.9 ms
      present, compared with the prediction: -10.9 ms (120 fences)

The times depend on the device and on its load. With `kBuffers = 2`, one vsync in two finds no free
buffer. The present fence is early because the virtual device has no real panel. The test looks for
the layers in `dumpsys SurfaceFlinger`, and reads one pixel of a screen capture.
