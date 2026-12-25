# Graphics: From View to Panel {#ch-graphics}

A `View` calls `invalidate()`, and less than 50 ms later the panel shows other pixels. Between the two, four programs
and a kernel driver exchange buffers without copying them and without waiting for each other. This
chapter follows one frame through them: HWUI, which draws; the buffer queue, which transports;
SurfaceFlinger, which assembles the windows; the composer HAL, which decides what the hardware does alone.
It then explains the clock that drives them, how to find who is late, and what a board needs to have a
display.

## The path of a frame {#sec-graphics-path}

![The path of a frame, by process](figures/ch32-path.pdf){#fig-graphics-path width=100%}

Three ideas explain this architecture.

- **A window is a buffer, not a set of drawing commands.** Each application draws alone, in its own
  memory, with its own access to the GPU. Nothing else can damage its image, and the system can move, scale, or
  fade a window without asking its owner to draw again.
- **Buffers circulate by reference.** A buffer is a [dma-buf]{.idx}, a file descriptor that the
  GPU, the display controller, the camera, and the video decoder can import. A full screen of 720 x 1348 pixels takes
  3.9 MB; it is never copied between the GPU of the application and the panel, unless the composition needs it.
- **Nobody waits for the GPU.** A buffer travels with a [fence]{.idx key="fence (graphics)"}, a file descriptor
  that becomes readable when the work is finished. The next stage can start its preparation immediately, and gives the
  fence to the hardware that must respect it. The fence of Linux is `sync_file`
  [@aosp-graphics-sync].

SurfaceFlinger is not the window manager: it knows *layers*, with a position, an order, a buffer, and nothing about
activities. `WindowManagerService` creates and moves the layers ([chapter 34](#ch-windows)); the application only
fills those that it received.

## Drawing: HWUI {#sec-graphics-hwui}

[HWUI]{.idx} (`frameworks/base/libs/hwui`) is the library that turns the calls of `Canvas` into commands
for the GPU. Its principle is to separate *recording* from *drawing*, in two threads.

**On the UI thread.** `invalidate()` draws nothing. It marks the view, goes up to the root, and
`ViewRootImpl.scheduleTraversals()` does two things: it puts a [synchronization barrier]{.idx key="Handler!sync barrier"} in
the message queue, so that no ordinary message runs before the frame, and it asks [`Choreographer`]{.idx} for the next VSYNC.
When it arrives, `Choreographer` runs its callbacks in a fixed order: `CALLBACK_INPUT`,
`CALLBACK_ANIMATION`, `CALLBACK_INSETS_ANIMATION`, `CALLBACK_TRAVERSAL`, `CALLBACK_COMMIT`. The traversal measures
and lays out the views that asked for it, then calls `onDraw()` only for those that are marked. The
`Canvas` that they receive records its commands in a [`RenderNode`]{.idx}: one per view, with a display list and properties such as
the position, the alpha, or the clip.

**On the RenderThread.** `syncAndDrawFrame()` gives the tree to the thread `RenderThread` of the process. During the short
*sync* phase the UI thread is blocked, because both threads look at the same tree. Then it continues, and `RenderThread`
converts the display lists to calls of [Skia]{.idx}, which produces commands for the GPU. A `RenderNode` that has not changed is not
recorded again; an animation that only changes a property (translation, alpha, circular reveal) can run on
`RenderThread` alone, and stays smooth when the UI thread is busy.

The class `CanvasContext` draws through one of these pipelines (`libs/hwui/pipeline/skia`):

| Pipeline | Output | Where |
|:-------------------------|:-----------------------------------------|:------------------------------------|
| `SkiaOpenGLPipeline` | OpenGL ES, through EGL | `debug.hwui.renderer=skiagl` |
| `SkiaVulkanPipeline` | Vulkan | `skiavk`, or `ro.hwui.use_vulkan` |
| `SkiaIpcPipeline` | a list of commands for SurfaceFlinger | new, disabled in AOSP |
| `SkiaCpuPipeline` | pixels, with the processor | previews and tests on a computer |

: The pipelines of HWUI in Android 17 {#tbl-graphics-pipelines}

The third one is the most original. With out-of-process rendering ([OOPR]{.idx}), the application no longer draws: it writes
its display list in shared memory, attaches it to the layer with `setRenderCommandBuffer()`, and SurfaceFlinger replays it
directly in the image of the screen. One pass of the GPU and one full-screen buffer disappear. The drawing now happens in a
system process, so `ActivityManagerService` enables it only for SystemUI and the launcher, and only if the flag
`out_of_process_rendering` is set and if SurfaceFlinger uses Graphite, the Vulkan back end of Skia.

A frame thus has a fixed sequence of phases: input, animation, layout, and recording on one thread; sync, commands, and GPU on the
other. `dumpsys gfxinfo` keeps about twenty dates for each of the last 120 frames, and
our example `32-framestats` converts them to durations:

```{.python include="32-framestats/framestats.py" snippet="phases"}
```

Here Settings scrolls on the virtual device, whose only GPU is the processor:

```console
$ adb shell dumpsys gfxinfo com.android.settings framestats | ./framestats.py
phase                      median     90 %      max
wait for the UI thread        5.0     26.4     53.4
input                         0.4      0.9      8.3
animation                     0.0      0.1      0.5
measure and layout            0.1      0.1      9.2
record (draw)                 0.1      0.9      3.2
wait for RenderThread        15.7     35.0     55.3
sync                          0.1      0.3      0.8
issue commands                1.7      4.4     10.9
GPU, swap                    16.7     34.8     53.6
TOTAL                        45.4     96.9    157.2
105 frames, 90 after their deadline
```

The application is innocent: its own work takes less than 1 ms, and the layout is only expensive in the few frames
where a new row appears. The time is spent in `GPU, swap`, and the wait for `RenderThread` is its consequence: this thread had not
finished the previous frame. On a phone with a GPU, the same reading would lead to the opposite conclusion; the
method is the same: find the first phase that is too long, not the total.

::: {.history title="From the 2014 course"}
In the course, `libEGL.so` read `/system/lib/egl/egl.cfg` to find the OpenGL driver of the vendor, and `libagl` was the software implementation,
limited to OpenGL ES 1. A property has replaced the file, and ANGLE above SwiftShader has replaced `libagl`. HWUI called OpenGL itself, on the UI
thread: `RenderThread` came with Android 5.0, and Skia now generates all the commands. OpenGL ES is becoming a layer above Vulkan, which Google
declared the official graphics API of Android in 2025 [@android-vulkan].
:::

## Buffers: gralloc and BufferQueue {#sec-graphics-buffers}

**Allocation.** A display controller has constraints that `malloc()` ignores: alignment of the lines,
compression between the GPU and the display, memory that is physically contiguous. Only the vendor knows
them, so the allocation is a HAL. Its historical name is [gralloc]{.idx}, and it has two halves:

- the *allocator*, `android.hardware.graphics.allocator.IAllocator`, is an AIDL service. It receives a width, a height, a format,
  and a *usage*, a set of bits such as `GPU_RENDER_TARGET`, `COMPOSER_OVERLAY`, `CPU_READ_OFTEN`, or `PROTECTED`,
  and chooses the memory and the layout that satisfy all the future users of the buffer;
- the *mapper* gives the processor access to a buffer and reads its metadata. It must be fast, so it is a
  library, loaded in every process that touches a buffer. Since version 5 it is neither HIDL nor AIDL but a structure of
  C functions, `AIMapper`, that `/vendor/lib64/hw/mapper.<suffix>.so` exports. The service gives the suffix
  in `getIMapperLibrarySuffix()`.

```console
# service list | grep graphics.allocator
46 android.hardware.graphics.allocator.IAllocator/default: [android.hardware...
# grep -oE '/vendor.*(mapper|gralloc).*' /proc/$(pidof com.android.launcher3)/maps | sort -u
/vendor/lib64/android.hardware.graphics.mapper@4.0.so
/vendor/lib64/hw/mapper.minigbm.so
/vendor/lib64/libgralloctypes.so
/vendor/lib64/libminigbm_gralloc.so
```

`GraphicBuffer` in C++, `HardwareBuffer` in Java, and [`AHardwareBuffer`]{.idx} in the NDK are three names of the same object. The last one is
the public one; it can be sent to another process, and imported in OpenGL ES, Vulkan, or a neural network.

**Transport.** A [`BufferQueue`]{.idx} connects a *producer* and a *consumer* with a small set of slots, whose
buffers are used again and again:

![The states of one slot, and the fence that goes with each call](figures/ch32-buffer.pdf){#fig-graphics-buffer width=88%}

The [acquire fence]{.idx key="fence (graphics)!acquire"} tells the consumer when the image is complete; the
[release fence]{.idx key="fence (graphics)!release"} tells the producer when nobody reads the old
image any more. With two buffers, a producer that misses one VSYNC loses a second one waiting for a free buffer. With three, it draws in advance;
that is the "triple buffering" of Android 4.1, paid with one more frame of latency. When the queue is always full,
every frame is regular but late by one period. `Choreographer` detects this *buffer stuffing* during an animation, delays one
frame so that a buffer becomes free, and shifts the clock of the animation to hide it.

The `Surface` of Java and the `ANativeWindow` of C are the producer side. The consumer depends on the object: `SurfaceTexture`
gives the images to OpenGL, `ImageReader` to the application, `MediaCodec` to an encoder. For a window, the
consumer is in the same process.

**Submission.** This consumer is [`BLASTBufferQueue`]{.idx}. In `acquireNextBufferLocked()` it takes the buffer that HWUI just queued
and puts it in a `SurfaceControl.Transaction`, with its fence, its size, its color space, its damaged region, and the
identifier of the VSYNC for which it was drawn. The transaction goes to SurfaceFlinger in one one-way Binder call. The interest is
atomicity: the buffer of the new size, and the new position decided by WMS, can be merged in the same transaction.
Before Android 12, buffers and geometry took two different paths, and a resized window could be stretched during one frame.

::: note
A `SurfaceView` has its own layer, below the window, which is transparent at that place. Its content goes directly to the
composer, which is best for video, games, and protected content. A `TextureView` is drawn by HWUI like any
other view: it can be rotated or faded with its neighbors, but each image passes through the GPU one more time.
:::

## The same thing, by hand {#sec-graphics-example}

Everything that `BLASTBufferQueue` does exists in the public API of the NDK: `ASurfaceControl` is a layer, `ASurfaceTransaction` a
transaction, `AChoreographer` the clock. Our example `32-surface` creates two layers under a `SurfaceView`. The first receives a new
image at each VSYNC, painted by the processor in one of three `AHardwareBuffer`. The second has no buffer at all, only a
color, and moves with the same transactions:

```{.cpp include="32-surface/jni/surface.cpp" snippet="draw"}
```

The release fence is not a detail. `onVsync()` gives it to `AHardwareBuffer_lock()`, which waits for it: without this,
the program would write in the image while the display reads it, and the result is a horizontal cut, *tearing*, that no log reports. The fence
comes back in the callback of the *next* transaction, since a buffer is only free when another one has replaced it:

```{.cpp include="32-surface/jni/surface.cpp" snippet="complete"}
```

```console
$ adb logcat -s OpalSurface
OpalSurface: 120 frames, 0 vsync without a free buffer, 0 never displayed
OpalSurface: vsync to latch: 16.9 ms
OpalSurface: present, compared with the prediction: -10.9 ms (120 fences)
```

Between the VSYNC of the application and the *latch*, the moment when SurfaceFlinger takes the buffer, there is a full period: this is the normal pipeline, that
[a later section](#sec-graphics-vsync) explains. The negative number in the last line is a property of this device: its composer has no real panel and
signals the present fence as soon as it has finished. With two buffers instead of three, the first line becomes `120 vsync without a free buffer`: one VSYNC in two is lost, and the image moves at 30
frames per second. When the computer is busy, some frames are "never displayed": they arrive together with a newer one, and SurfaceFlinger keeps only the last.

While the example runs, SurfaceFlinger lists its layers:

```console
# dumpsys SurfaceFlinger --hwclayers
 VRI-org.example.opal.surface/org.example.opal.surface.SurfaceActivity#2663
   10 |     1 |      DEVICE |   0 |    0    0  720 1348 |  0.0  0.0  720.0 1348.0
 opal-color#2673BackgroundColorLayer#2147483800
    9 |     0 | SOLID_COLOR |   0 |  212  400  332  520 |  0.0  0.0    0.0    0.0
 opal-buffer#2672
    8 |     0 |      DEVICE |   0 |   40  100  296  356 |  0.0  0.0  256.0  256.0
 Background for c9d40ac SurfaceView[o[...]e.opal.surface.SurfaceActivity]#2670
    7 |     0 | SOLID_COLOR |   0 |    0    0  720 1348 |  0.0  0.0    0.0    0.0
```

(The dump also shows the status bar and the taskbar, and more spaces.) The columns are the order, the type of the window, the *composition type*, the rotation, the place on the screen, and the part of the
buffer that is shown. The window of the activity is above our layers and full of transparent pixels: that is the hole of the
`SurfaceView`.

## SurfaceFlinger {#sec-graphics-sf}

[SurfaceFlinger]{.idx} is a native daemon that `init` starts in the class `core`. Its main thread sleeps
until the Scheduler wakes it, then does two things: *commit*, which computes the new state, and *composite*, which sends it to the
displays.

**Commit.** The [front end]{.idx key="SurfaceFlinger!front end"} (`FrontEnd/`) receives transactions from all the processes. Binder
threads put them in queues, one per *apply token*: the order is guaranteed only inside a queue. Then the main thread:

1. filters those that are ready: the desired presentation time has come, the buffer has been drawn, the
   barriers with other transactions are satisfied. For a simple change of one buffer, it accepts a fence that is *not yet* signaled
   (`AutoSingleLayer`): the display will wait for it, and the frame gains the last milliseconds of the GPU;
2. applies them to the `RequestedLayerState` of each layer, exactly what the clients asked for;
3. rebuilds, only if needed, the tree of the layers, whose nodes inherit position, alpha, and crop from their
   parents;
4. produces a flat list, sorted from bottom to top, of `LayerSnapshot`: what must be drawn, with every inherited value computed.

The snapshots are also the list of the windows that InputDispatcher uses to find who receives the touch. An invisible layer that
takes the touches is found in the same dump:

```console
# dumpsys SurfaceFlinger --frontend | grep -A2 "SettingsHomepageActivity#1873"
  Layer [1873] eba96c8 ActivityRecordInputSink com.android.settings/...
    invisible reason=nothing to draw
    bounds={-7200,-13480,13480,7200}
```

**Composite.** The `CompositionEngine` has one `Output` per display, physical or virtual. `Output::present()`
chooses the color mode, asks the composer what it can do, has the rest drawn by the [`RenderEngine`]{.idx}, and presents. `RenderEngine` is Skia again, in the
process of SurfaceFlinger, with a cache of shaders that is filled at boot so that the first notification does not wait for a compiler. On our
device it reports `RE GLES (Ganesh)`; the property `ro.surface_flinger.renderengine_graphite_vulkan` selects Graphite and Vulkan.

A virtual display (screen recording, cast to a television, `scrcpy`) is an `Output` whose result goes to
the `BufferQueue` of a consumer, for example a video encoder. A screenshot is a composition too, with a selection
of layers and without a display.

## Who composes: the composer HAL {#sec-graphics-hwc}

A display controller can read several images at once and blend them while it sends the lines to the panel. Each of these
readers is a [plane]{.idx key="plane (display)"} (or *overlay*). With them, the status bar, an application, and a video
are on the screen while the GPU sleeps: this is the most important saving of energy of the graphics stack. But the planes are few, typically four on a
phone [@aosp-hwc], with different limits on formats, scaling, and rotation. The [composer HAL]{.idx key="HAL!composer"},
`android.hardware.graphics.composer3` (often called HWC), answers one question for each frame: *which layers
can you take?*

```{.seq caption="One frame between SurfaceFlinger and the composer" #fig-graphics-hwc}
participants: SurfaceFlinger, RenderEngine, Composer HAL, DRM/KMS
SurfaceFlinger -> Composer HAL: executeCommands(layers, presentOrValidateDisplay)
Composer HAL -> DRM/KMS: atomic commit, TEST_ONLY
DRM/KMS --> Composer HAL: possible or not
Composer HAL --> SurfaceFlinger: presented, or: layers 4 and 5 become CLIENT
== only if something changed ==
SurfaceFlinger -> RenderEngine: draw layers 4 and 5
RenderEngine --> SurfaceFlinger: client target + acquire fence
SurfaceFlinger -> Composer HAL: setClientTarget, presentDisplay
Composer HAL -> DRM/KMS: atomic commit
Composer HAL --> SurfaceFlinger: present fence, release fence of each layer
```

SurfaceFlinger proposes a composition type for each layer; the HAL accepts it, or answers with another one:

| Type | Who draws the layer |
|:------------------------|:----------------------------------------------------------------------|
| `CLIENT` | SurfaceFlinger with the GPU, in a common buffer, the *client target* |
| `DEVICE` | the display controller, from a plane |
| `SOLID_COLOR` | the controller, without a buffer |
| `CURSOR` | a small plane whose position changes without a new frame |
| `SIDEBAND` | a hardware stream outside SurfaceFlinger, such as a TV tuner |
| `DISPLAY_DECORATION` | a dedicated block, for rounded corners and cutouts |
| `REFRESH_RATE_INDICATOR` | as `DEVICE`, without counting as activity |

: Composition types of composer3 (`Composition.aidl`) {#tbl-graphics-composition}

![Five layers for two planes: the GPU merges those that do not fit](figures/ch32-planes.pdf){#fig-graphics-planes width=92%}

If the scene does not change, only the buffers do, and the answer is the same. That is why the
first call is `presentOrValidate`: when nothing is `CLIENT`, the HAL may present immediately, and one round trip is saved. When the GPU is needed,
SurfaceFlinger can also bet that the answer will be the same as before and start drawing during the validation. All the commands of a
frame are grouped in one Binder transaction, `executeCommands()`.

Which path is used is visible in the dump. A debug transaction forces the GPU, which is the first thing to try when the colors or the
geometry of a layer are wrong. If the defect disappears, the composer is guilty:

```console
# service call SurfaceFlinger 1008 i32 1        # all the layers become CLIENT
# dumpsys SurfaceFlinger --comp-displays | grep usesClient
   usesClientComposition=true flipClientTarget=false reusedClientComposition=false
# service call SurfaceFlinger 1008 i32 0
```

::: warning
"DEVICE" means that the *HAL* composed the layer, not that a plane did. The composer of Cuttlefish
(`device/generic/goldfish/hals/hwc3`) accepts almost everything, then `GuestFrameComposer` blends the layers with the processor and `libyuv`, or
`HostFrameComposer` leaves this work to the host. Never measure composition on a virtual device.
:::

## The clock: VSYNC, deadlines, refresh rate {#sec-graphics-vsync}

The panel reads a new image at a fixed rhythm. The beginning of each cycle is the [VSYNC]{.idx}. If everybody started to work at
this moment, SurfaceFlinger would compose before the applications have drawn, and every frame would wait
for a whole period. The Scheduler of SurfaceFlinger therefore works backward from the date when the image must be visible:

```{.gantt caption="Two frames in flight at 60 Hz: each one starts 32 ms before it is visible" end="66" step="8" #fig-graphics-vsync}
Panel, VSYNC: 0-0.3 ; up 0 16.6 33.3 50 66
Frame A, application: 1-9
Frame A, SurfaceFlinger: 17.6-21
Frame A, visible: 33.3-50
Frame B, application: 17.6-30
Frame B, SurfaceFlinger: 34.3-38
Frame B, visible: 50-66
```

The application has one *app duration* (16.67 ms here) and SurfaceFlinger one *SF duration* (15.67 ms). They are not measured but
configured by the product, for each class of refresh rate, with `debug.sf.late.app.duration`, `debug.sf.late.sf.duration`, and their variants `early` and
`earlyGl`, used during a touch or when the GPU composes. A shorter SF duration reduces the latency, and
increases the risk of missing the panel:

```console
# dumpsys SurfaceFlinger --scheduler | grep -E "app duration|SF duration" | head -2
           app duration:  16666666 ns          SF duration:  15666666 ns
```

An interrupt for each cycle would keep a processor awake. `VSyncPredictor` therefore collects a few dates, computes a
line through them (period and phase), and predicts the next ones; the interrupt is then disabled. The
[present fence]{.idx key="fence (graphics)!present"}, signaled when an image reaches the panel, verifies the prediction for free. If it drifts, the interrupt is enabled for some cycles.
`VSyncDispatchTimerQueue` finally converts the predictions to timers, one for the applications (thread `app`), one for SurfaceFlinger itself.

**Several refresh rates.** Since Android 11 a panel may have several modes. Each layer votes: a video asks for 24 Hz with `Surface.setFrameRate()`, an application that
draws at 60 images per second is recognized by a heuristic, a finger on the screen asks for the maximum, and an idle screen for the minimum.
[`RefreshRateSelector`]{.idx} gives a score to each mode and chooses. An application may also be given a divisor of the rate of the panel. With the
[adaptive refresh rate]{.idx} of Android 15 (composer3 version 3), one mode is enough: the panel accepts a new image at any multiple of a short step,
and the rate follows the content without a change of mode [@aosp-arr].

**Who was late?** SurfaceFlinger compares, for each frame, the expected and the real dates; this [frame timeline]{.idx} gives
a name to each delay:

| `JankType` | Meaning | Where to look |
|:-----------------------------|:------------------------------------------|:------------------------|
| `AppDeadlineMissed` | the application or its GPU work was late | `gfxinfo`, trace |
| `BufferStuffing` | on time, but behind a full queue | previous frames |
| `SurfaceFlingerCpuDeadlineMissed` | commit or composite too long | number of layers |
| `SurfaceFlingerGpuDeadlineMissed` | `RenderEngine` too long | blur, `CLIENT` layers |
| `DisplayHAL` | everything on time, but the panel late | composer, kernel |
| `PredictionError` | the model of the VSYNC was wrong | present fences |
| `Dropped` | replaced by a newer frame | producer too fast |

: The main reasons of a janky frame (`JankInfo.h`) {#tbl-graphics-jank}

```console
# dumpsys SurfaceFlinger --frametimeline -all
    Layer - TX - VRI-com.android.settings/com.android.settings.Settings#2071 [*]
    Present State : Presented
    Jank Type : App Deadline Missed, App Resynced Jitter
                 Start time    |    End time     |    Present time
    Expected    |   3183.33    |    3200.00      |    3215.67
    Actual      |   3239.75    |    3409.36      |    3431.33
```

Perfetto records the same information (`android.surfaceflinger.frametimeline`), with the layers and the
transactions, which Winscope replays step by step ([chapter 62](#ch-tracing)) [@perfetto-frametimeline]. On a user build,
these data sources and `dumpsys gfxinfo` are what remains to investigate a complaint.

## Color, secure windows, protected content {#sec-graphics-color}

**Color.** Every buffer has a [dataspace]{.idx}: primaries, transfer curve, and range. SurfaceFlinger chooses the color mode of the
panel according to the visible layers (`NATIVE`, `SRGB`, `DISPLAY_P3`, a mode for HDR), and `RenderEngine` or the planes convert
the others. When HDR content is on the screen, the standard layers are dimmed so that the brightness of the panel can rise without blinding the
user; each layer has its ratio, `desiredHdrSdrRatio` in the dump. The night light and the corrections for color
blindness are one 4 x 4 matrix, applied by the composer if it can. A matrix that the hardware does not support moves every layer to the GPU, for
hours: that is the first thing to look at when a product consumes more in the evening.

**Secure and protected** are two different protections:

| | Secure window | Protected buffer |
|:----------------|:---------------------------------------|:------------------------------------------|
| Who asks | `FLAG_SECURE` of the window | usage `PROTECTED`, by the video decoder |
| What it prevents | screenshots, casts, unsafe displays | any access by the processor |
| Who applies it | SurfaceFlinger, which draws black | the memory controller and the hardware |
| Used for | bank, password, codes | films ([chapter 42](#ch-media)) |

: Two protections of the image {#tbl-graphics-secure}

A protected buffer must stay in hardware from the decoder to the panel. If it has to be composed by the GPU, the GPU needs a protected context;
`RenderEngine` creates one if the driver supports it, and otherwise the layer is black. This is the usual reason of a black rectangle in the place of a
video on a new board: the sound is there, the decoder works, and one overlay too many forced the composition by the GPU. On an external display, HDCP must also be negotiated;
composer3 received `startHdcpNegotiation()` for this.

## Bringing up a display on a board {#sec-graphics-board}

Under the composer, Android and a desktop Linux use the same kernel interface, [DRM/KMS]{.idx}: connectors, CRTC, planes, and
the *atomic commit*, which changes all of them during the same vertical blanking, or only tests if it is possible [@kernel-drm-kms].
The names of the four pieces to choose:

| Piece | Free implementations in AOSP | Selected by |
|:---------------|:------------------------------------------|:------------------------------------------|
| Kernel driver | `msm`, `vc4`, `rockchip`, `i915`, `virtio-gpu`... | device tree |
| Composer | `external/drm_hwcomposer` | APEX or service in the product |
| Allocator, mapper | `external/minigbm` | the VINTF manifest, the suffix |
| OpenGL ES, Vulkan | `external/mesa3d`, ANGLE, SwiftShader | `ro.hardware.egl`, `ro.hardware.vulkan` |

: The user-space pieces of a display {#tbl-graphics-board}

`drm_hwcomposer` is the reference for a new board: a daemon that implements composer3 version 5 above any atomic driver. Its
`GenericCompositionPlanner` shows the algorithm of a composer in a page: it looks for the layers that no plane can take, extends this range until the
remaining layers fit in the planes, tests the result with `DRM_MODE_ATOMIC_TEST_ONLY`, and gives everything to the GPU if the kernel refuses. When the
scene is static for some time, it also asks for one flat image, because reading one buffer costs less than reading four. It is packaged as the
vendor APEX `com.android.hardware.graphics.composer.drm_hwcomposer`.

An order that works, from the kernel to the applications:

1. **The panel alone.** `/sys/class/drm/card*-*/status` says `connected`, and `modes` is not empty. Test the driver with
   `modetest` of libdrm, `SurfaceFlinger` stopped. No Android component can repair this level.
2. **The allocator.** The service is registered, the mapper loads, `VtsHalGraphicsMapperStableC_TargetTest` passes. The nodes
   `/dev/dri/*` have the right owner in `ueventd.rc` and the right SELinux type.
3. **The software renderer.** `ro.hardware.vulkan=pastel` ([SwiftShader]{.idx}) and `ro.hardware.egl=angle` ([ANGLE]{.idx}) give a slow and correct image. It
   separates the problems of the display from those of the GPU. This is the configuration of our virtual device.
4. **The composer**, first with everything in `CLIENT` (transaction 1008), then with planes.
5. **The GPU driver**, then the energy: refresh rate, idle, brightness.

```console
# getprop | grep -E "ro.hardware.(egl|vulkan|gralloc|hwcomposer)"
[ro.hardware.egl]: [angle]
[ro.hardware.gralloc]: [minigbm]
[ro.hardware.hwcomposer]: [ranchu]
[ro.hardware.vulkan]: [pastel]
# cat /sys/class/drm/card0-Virtual-1/modes
720x1348
```

Step 3 explains an odd name in the dumps: an application that calls OpenGL ES speaks to ANGLE, which speaks
Vulkan to SwiftShader, which compiles the shaders for the processor.

```{.stack caption="The drivers of the virtual device, and those of a board" #fig-graphics-drivers}
Clients [blue]: HWUI (Skia) | RenderEngine (Skia) | a game *2
-- libEGL, libGLESv2, libvulkan: loaders of the platform --
OpenGL ES on Vulkan [green]: ANGLE *2 | Mesa Gallium or vendor library
Vulkan [yellow]: SwiftShader ("pastel") *2 | Mesa or vendor library
Execution [gray]: processor *2 | DRM driver of the GPU
```

A driver that passes the tests of Vulkan is not always enough. HWUI on Vulkan needs a device with *two queues*: one draws, the other
copies the bitmaps to buffers from another thread. SwiftShader has only one. With `debug.hwui.renderer=skiavk`, Settings therefore
aborts at its start on our virtual device:

```console
F HWUI    : Failed to initialize Vulkan: Physical device does not support 2 queues
            (fallback disabled)
```

The word "fallback" refers to a new flag, `vulkan_default_and_fallback`: Vulkan becomes the default pipeline, and OpenGL ES
the solution when it cannot be initialized. A product with an old or modest GPU driver should test both, with `dumpsys gfxinfo PACKAGE | grep Pipeline`.

The file `SurfaceFlingerProperties.sysprop` declares the other settings, the properties `ro.surface_flinger.*`. A panel mounted sideways needs `primary_display_orientation`. Background blur is
expensive: `supports_background_blur` should be 0 on a weak GPU. `has_wide_color_display`, `set_idle_timer_ms`, and
`refresh_rate_switching` describe the possibilities of the panel. A device without any display is a special case, that
[chapter 38](#sec-custom-remove) treats.

### Compared with Wayland {#sec-graphics-wayland}

An engineer who knows [Wayland]{.idx} and Weston finds the same ideas in another arrangement [@wayland-book]:

| Android | Wayland |
|:---------------------------------------|:---------------------------------------------------|
| `SurfaceControl`, tree of layers | `wl_surface`, subsurfaces |
| `Transaction.apply()` | pending state, then `wl_surface.commit` |
| `AHardwareBuffer` from gralloc | `wl_buffer` of `linux-dmabuf`, allocated with GBM |
| fences in the transaction | implicit in the dma-buf, or `linux-drm-syncobj-v1` |
| `Choreographer` | `wl_surface.frame`, `presentation-time` |
| WMS decides, SurfaceFlinger composes | one program, the compositor, does both |
| composer HAL, in another process | the compositor calls DRM/KMS itself |
| HWUI | GTK, Qt, or the application |

: The same functions in Android and in Wayland {#tbl-graphics-wayland}

Two differences are more than names. In Android the order of the windows is a policy written in Java, which a crash of the
composition does not lose, and a transaction can group layers of several processes. And the lowest level is an interface with a version, tested by the VTS:
SurfaceFlinger comes from a generic system image and works above the composer of a vendor who has never seen it.

::: {.history title="From the 2014 course"}
The course presented the composer as a C structure with `prepare()` and `set()`, in `hwcomposer.BOARD.so`, next to `gralloc.BOARD.so`, and a kernel
driver with private nodes, `/dev/nvhost-ctrl` and others on a Tegra tablet. The composer became a HIDL service with Android 8.0, then AIDL (`composer3`) with
Android 13, the only form that the compatibility matrices accept since Android 14; the kernel interface is now DRM/KMS. The question asked to the hardware,
"which layers can you take?", has not changed.
:::

::: exercises
1. Run `32-framestats` on Settings, then on the launcher while the list of applications opens. Which phase dominates in each case? Which one would remain on a phone
   with a real GPU?
2. In `32-surface`, use two buffers, then four. Explain the lost VSYNCs with [the states of a slot](#fig-graphics-buffer): which buffer is in which state at
   each VSYNC? What does the fourth buffer bring, and what does it cost?
3. Remove the wait for the release fence (give -1 to `AHardwareBuffer_lock()`). Why do you see no difference on Cuttlefish, and what would
   you see on a board?
4. Force the composition by the GPU with the transaction 1008 and look at `--comp-displays` and `--hwclayers`. What is the buffer of the client target, how many are there,
   and who is their producer?
5. Find in `dumpsys SurfaceFlinger --frontend` all the layers that are invisible, and group them by reason. Which reason is the most frequent, and why
   does the system keep these layers?
6. Record a trace with the data source `android.surfaceflinger.frametimeline` while a list scrolls. Compare the classification of the frames with the output of
   `framestats.py` for the same seconds.
7. Read `GenericCompositionPlanner::GetClientLayers()` in `drm_hwcomposer`. A scene has six layers and the controller four planes. How many layers go to the
   GPU, and why is it not two?
8. Your product has one full-screen application and a GPU that is too slow for it at 60 Hz. List three changes that reduce the work, and the property
   or API of each one.
:::
