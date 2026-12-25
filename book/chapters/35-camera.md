# Camera {#ch-camera}

A camera is the subsystem where the software controls the most hardware at once: a sensor, a lens motor, a flash, an image processor, and several consumers that want the same picture in different sizes. This chapter explains the model that makes this manageable, a pipeline of requests, and follows it from the application to the vendor code. It then compares the ways to have a camera on a product: a vendor HAL, a USB camera, libcamera, a virtual camera.

## The objects and the processes {#sec-camera-objects}

Three processes take part. The application describes what it wants. `cameraserver`, a native process with its own user, arbitrates the access and keeps the state of the sessions. The *camera provider* of the vendor drives the hardware.

![The objects of a capture](figures/ch35-objects.pdf){#fig-camera-objects width=100%}

[`CameraService`]{.idx key="CameraService"} (`frameworks/av/services/camera/libcameraservice/CameraService.cpp`, registered as `media.camera`) finds the providers in the service manager. A provider is an instance of [`ICameraProvider`]{.idx key="camera!provider"}: `internal/0` for the cameras of the device, `external/0` for USB cameras, `virtual/0` for the virtual cameras of the platform. Each provider lists its devices by name (`device@1.1/internal/0`), and the service maps them to the numbers that applications see ("0", "1"...).

An application has three interfaces: Camera2 in Java, its equivalent in C in the NDK (`libcamera2ndk`), and the old class `android.hardware.Camera`, which `cameraserver` translates (`api1/Camera2Client.cpp`). CameraX, the library that most applications use, is a layer above Camera2 and contains workarounds for the devices.

A connection passes several checks before the HAL hears of it (`validateClientPermissionsLocked()`): the permission `CAMERA`; an application that is active, not idle in the background; the switch "camera access" of the privacy settings; the current user. Then comes the arbitration. A camera belongs to one client. If a second one arrives, `handleEvictionsLocked()` compares the priorities, which come from the activity manager: the application in the foreground wins, and at equal priority the last one to ask wins. The other receives `onDisconnected()`. The history is in the dump. Here, two copies of the example of this chapter were started one second apart:

```
$ dumpsys media.camera
== Camera service events log (most recent at top): ==
  12-24 17:06:03 : CONNECT device 0 client for package client.pid<32034> (PID 32034)
  12-24 17:06:03 : DISCONNECT device 0 client for package client.pid<31908> (PID 31908)
  12-24 17:06:03 : EVICT device 0 client held by package client.pid<31908> (PID 31908,
    score 200, state 1)
 - Evicted by device 0 client for package client.pid<32034> (PID 32034, score 200, state 1)
  12-24 17:06:02 : CONNECT device 0 client for package client.pid<31908> (PID 31908)
```

These lines are the first thing to read when a camera "does not open" or closes on its own: they say who took it.

::: {.history title="From the 2014 course"}
The slides leave the camera out, as "not covered", and the reason was good. The HAL of the time, `camera.h`, had a preview that was started and stopped, and a method `take_picture()`; the settings were strings, applied at some unknown frame. Android 5.0 brought the model of this chapter to applications with Camera2, on top of the third version of the HAL. The HAL was then a library loaded in `mediaserver`; it is now a separate process of the vendor with an AIDL interface.
:::

## The model: a pipeline of requests {#sec-camera-model}

The camera is described as a function. The input is a [capture request]{.idx key="camera!capture request"}: all the settings of one picture (exposure, gain, position of the lens, processing) and the list of the buffers to fill. The output is a *capture result*: the settings that were really used, the state of the automatic functions, and the filled buffers. One request gives one result, in order [@camera-requests-doc]. There is no preview mode and no picture mode. A preview is a request that repeats.

This model exists because the hardware is a pipeline. When the application changes the exposure, the sensor must receive it one or two frames in advance, and the frames in the image processor were taken with the old value. A setting without a frame number is ambiguous. With the request, the settings, the metadata, and the pixels stay together.

The example `burst.c` proves it. It sends ten requests at once, with an exposure that doubles from one to the next, and measures the brightness of each picture:

```{.c include="35-camera-burst/burst.c" snippet="session"}
```

```
$ burst -n 10 -j /data/local/tmp/burst.jpg
camera 0  back     LEVEL_3  sensor 1856x1392, rotated by 90, pipeline of 8 frames
camera 1  front    FULL     sensor 1920x1440, rotated by 270, pipeline of 8 frames
camera 2  back     LIMITED  sensor 1440x480, rotated by 90, pipeline of 8 frames
frame  asked ms   used ms brightness  start ms result ms  image ms
    0       1.0       1.0      122.1      76.4      79.6      79.1
    1       2.0       2.0      167.8     109.6     110.7     110.5
    2       4.0       4.0      194.2     143.0     144.1     143.9
    3       8.0       8.0      214.8     176.5     177.7     177.5
    4      16.0      16.0      230.5     209.7     210.9     210.7
    5       1.0       1.0      120.8     243.3     244.2     244.1
...
10 images, 10 results, 0 failures
```

Every picture has the exposure of its own request, at the full rate of the sensor. The first result needs 80 ms, the next ones 33 ms each: the pipeline has a depth, not a cost per frame. The camera service can record the passage of the settings. This is the same burst seen by `cmd media.camera watch start -m android.sensor.exposureTime`, from the arrival of the request at the HAL to its result:

```{.gantt caption="Requests in flight (milliseconds)" end="280" step="40" #fig-camera-pipeline}
frame 0, 1 ms: 0-87.5
frame 1, 2 ms: 0.6-120.9
frame 2, 4 ms: 1.1-154.3
frame 3, 8 ms: 1.7-187.7
frame 4, 16 ms: 21.1-221.1
frame 5, 1 ms: 54.6-254.5
```

Four requests are sent without delay. After that the HAL accepts a new one each time that a frame finishes, so that four or five are always in flight. An application that waits for a result before it sends the next request runs at one third of the rate.

## Streams and sessions {#sec-camera-streams}

Before any request, the application declares all its outputs. A [stream]{.idx key="camera!stream"} is a size, a format, and a surface that receives the buffers: a `SurfaceView` for the preview, the input of a video encoder, an `ImageReader` for pictures. The set of streams is a *session*. The HAL configures its hardware once for the whole set (`configureStreams()`); a request then chooses which streams it feeds.

The configuration is slow: the HAL has 500 ms, and it programs scalers, memory bandwidth, and clocks. Therefore a well-written application creates the session with every stream that it will need, including the one of the high-resolution picture, and never changes it while the preview runs.

A device cannot produce any combination. The [hardware level]{.idx key="camera!hardware level"} tells what is guaranteed:

| Level | Meaning | Typical use |
|---|---|---|
| `LEGACY` | translation to an old HAL, no control per frame | old devices |
| `LIMITED` | the base, plus the declared capabilities | secondary cameras, simple boards |
| `EXTERNAL` | `LIMITED` with fewer guarantees | USB cameras |
| `FULL` | manual sensor and processing, control per frame at full rate | main cameras |
| `LEVEL_3` | `FULL`, RAW output, and reprocessing of YUV pictures | main cameras |

: Hardware levels {#tbl-camera-levels}

Tables of the reference documentation list the guaranteed combinations for each level, for example a preview, a video of the maximum recording size, and a JPEG. Other combinations can be asked with `isSessionConfigurationSupported()`, which goes to the HAL (`isStreamCombinationSupported()`). The HAL answers from its knowledge of the bandwidth, and must not lie: a configuration that was accepted and that drops frames fails the CTS.

The service corrects some errors on its own. A stream of a size that the camera does not have is replaced by the nearest supported size (`roundBufferDimensionNearest()`): `burst -s 641x481` works and silently receives another size. Code that computes positions from the requested size, not from the received image, breaks here.

Some formats do not exist in the HAL. When an application asks for HEIC, for JPEG with a gain map (Ultra HDR), or for a depth photograph, `cameraserver` creates a *composite stream* (`api2/HeicCompositeStream.cpp`, `JpegRCompositeStream.cpp`): it asks the HAL for simpler buffers and encodes the file.

### A picture without delay {#sec-camera-zsl}

The user presses the button on the picture that is on the screen. With the pipeline above, a request sent at this moment gives a picture taken several frames later. Two mechanisms remove the delay, called [zero shutter lag]{.idx key="camera!zero shutter lag"}. In the first, the HAL keeps the last full-size frames in a ring, and serves the still request from it when the request carries `android.control.enableZsl`; the timestamp of the result is then older than the request. In the second, the application keeps the ring. It asks for a stream of opaque buffers with the capability `PRIVATE_REPROCESSING`, chooses a frame, and sends it back through an *input stream* with the settings of the final processing (the field `inputBuffer` of the HAL request). The first is simple and depends on the vendor. The second costs memory and lets an application choose the best frame or merge several.

## The HAL {#sec-camera-hal}

The interface is in `hardware/interfaces/camera`, in four parts: `provider`, `device`, `metadata`, `common`. The session is the center:

| Interface | Direction | Methods |
|---|---|---|
| `ICameraProvider` | to the HAL | `getCameraIdList()`, `getCameraDeviceInterface()`, `getConcurrentCameraIds()`, `notifyDeviceStateChange()` |
| `ICameraDevice` | to the HAL | `getCameraCharacteristics()`, `isStreamCombinationSupported()`, `open()`, `setTorchMode()` |
| `ICameraDeviceSession` | to the HAL | `configureStreams()`, `processCaptureRequest()`, `flush()`, `signalStreamFlush()`, `switchToOffline()`, `close()` |
| `ICameraDeviceCallback` | to the framework | `notify()`, `processCaptureResult()`, `requestStreamBuffers()`, `returnStreamBuffers()` |

: The AIDL interfaces of the camera {#tbl-camera-aidl}

In `cameraserver`, one object `Camera3Device` stands for an open camera. Its `RequestThread` takes the next request, waits for the fences of the buffers, and calls the HAL. The threads are visible during a capture. The one that holds the rate has a real-time class (column `SCH`: 1 is `SCHED_FIFO`):

```
# ps -T -p $(pidof cameraserver) -o TID,SCH,NI,CMD
29696   0   0 C3Dev-1-Status
29697   1   0 C3Dev-1-ReqQueu
29699   0   0 CDU-1-FrameProc
```

```{.seq caption="One request in the HAL" #fig-camera-request}
participants: Application, RequestThread, HAL, Buffer queue
Application -> RequestThread: capture(request)
RequestThread -> Buffer queue: dequeueBuffer
RequestThread -> HAL: processCaptureRequest(N)
HAL: returns as soon as it can accept N+1
HAL --> Application: notify(shutter N, timestamp)
HAL --> Application: processCaptureResult(N, metadata)
HAL --> RequestThread: processCaptureResult(N, buffers)
RequestThread -> Buffer queue: queueBuffer (to the consumer)
```

The contract of [`processCaptureRequest()`]{.idx key="camera!processCaptureRequest"} is worth reading in the comments of `ICameraDeviceSession.aidl`. The points that new HALs miss:

- The call must return when the HAL can accept the next request, not when the picture is ready. It is the regulator of the pipeline.
- The shutter notification carries the timestamp of the beginning of the exposure of the first line, in a clock that the characteristics declare (`android.sensor.info.timestampSource`). Video stabilization and augmented reality need the same clock as the gyroscope: `REALTIME`.
- The metadata may arrive in several parts (`partialResult`), the buffers may arrive before or after, but the results of each stream must be in order.
- A lost frame is an event, not a silence. `notify()` has four errors: `ERROR_DEVICE` (everything is lost, the client is disconnected), `ERROR_REQUEST`, `ERROR_RESULT` (no metadata), `ERROR_BUFFER`. A request without any answer stays in the list "In-flight requests" of the dump, and the application freezes.
- `flush()` must return everything within 100 ms (1000 ms at worst). It is called at every closing.

The metadata travel as an opaque block, `camera_metadata`: a sorted table of tags and values. A fast message queue carries them ([chapter 25](#ch-aidl)), because a result has about a hundred entries, thirty times per second. The tags are defined in `system/media/camera/docs/metadata_definitions.xml`, from which the headers, the Java constants, and the documentation are generated. A vendor adds private tags with `getVendorTags()`; the dump of Cuttlefish shows two of them, `com.google.internal.thermal_throttling` and `com.google.internal.OutputIntent`.

### Buffers {#sec-camera-buffers}

By default the service attaches the output buffers to each request. If the pipeline has eight stages, eight buffers for each stream are always busy, even though the pixels are written in one stage only. For a 50-megapixel stream this is a lot of memory. A HAL can manage them itself: it declares `HAL_BUFFER_MANAGER` and calls `requestStreamBuffers()` just before the write. The emulated HAL does it, in a thread called `StreamBufMgr`. The dump of the service counts the buffers:

```
    Stream[0]: Output
      Consumer name: ImageReader-640x480f23u3m6-29687-0
      Dims: 640 x 480, format 0x23, dataspace 0x8c20000
      Combined usage: 0x60033, max HAL buffers: 8
      Frames produced: 28, last timestamp: 2695041659854 ns
      Total buffers: 14, currently dequeued: 4, currently cached: 0
    In-flight requests:
      Frame 28 |  Timestamp: 0, metadata arrived: false, buffers left: 1
      Frame 29 |  Timestamp: 0, metadata arrived: false, buffers left: 1
```

Fourteen is the sum of eight for the HAL and six for the `ImageReader` of the program. A copy of `burst.c` that does not give its images back shows the consequence: the capture stops after exactly 14 frames. The pool is empty, the HAL has nothing to write to. An application that forgets `image.close()` looks like a broken camera.

### Who computes the exposure {#sec-camera-3a}

Three loops run permanently: auto-exposure (AE), autofocus (AF), and auto white balance (AWB), called [3A]{.idx key="camera!3A"}. They are in the HAL, not in the framework. The hardware produces statistics (histograms, sharpness, colors by zone) for each frame, the algorithm computes the settings of a following frame. The interface only defines state machines: a request carries a trigger (`android.control.afTrigger`), the results carry the state (`PASSIVE_SCAN`, `FOCUSED_LOCKED`...). The quality of a product is in this part and in the tuning of the image processor, and it is never in AOSP. For a comparison of two builds, `cmd media.camera watch start -m 3a` records the values of all these tags.

## The emulated cameras {#sec-camera-emulated}

The provider of the virtual device is a complete HAL whose sensor is a program. The common part, `hardware/google/camera/common/hal`, implements the AIDL interface and the management of requests and buffers, and calls a smaller interface, the hardware layer (`hwl_interface`: `ConfigurePipeline()`, `SubmitRequest()`, `Flush()`). The part `devices/EmulatedCamera/hwl` implements this layer with a simulated scene, whose colors depend on the exposure and on the gain. This split is a good starting point for a new HAL.

The cameras are described by JSON files, one key per metadata tag, in the directory `etc/config` of its APEX. The source of the image can also be test bars or a video file. A product team can thus declare the camera of its future hardware, with its sizes and levels, and develop the application before the board exists.

The provider is packaged in a vendor APEX, and the image contains three variants of it:

```
# ls /vendor/apex | grep camera
com.google.emulated.camera.provider.hal.apex
com.google.emulated.camera.provider.hal.fastscenecycle.apex
com.google.emulated.camera.provider.hal.v4l2.apex
```

One is active, chosen at boot by a property whose name is `ro.boot.vendor.apex.` followed by the name of the APEX. This mechanism lets one image serve several cameras. The third variant (`device/google/cuttlefish/guest/hals/virtio_media`) is a HAL on V4L2, for a video device that the host provides through virtio-media.

## External, virtual, and libcamera {#sec-camera-choices}

A board without the camera stack of a phone vendor has four options:

| Option | Good for | Limits |
|---|---|---|
| HAL of the SoC vendor | image quality, high resolution | a binary, tied to its kernel and its sensors |
| External provider | UVC cameras, HDMI capture | the CPU does the work, few controls |
| libcamera | mainline kernel, open image processors | older HAL interface, tuning by you |
| Virtual camera | remote or synthetic images | needs a virtual device and a producer |

: Four ways to have a camera {#tbl-camera-options}

**[USB cameras]{.idx key="camera!USB"}.** The external provider (`hardware/interfaces/camera/provider/default`) watches `/dev` with inotify. When a node `video*` appears, it checks that the node is a capture device, asks for its formats, and declares a camera of level `EXTERNAL`. Its list `kSupportedFourCCs` contains MJPEG, NV12, YUV420, and Z16 for depth; `ExternalCameraDeviceSession.cpp` decodes, scales, and converts on the processor with libyuv and libjpeg. A camera that only sends YUYV, a common case, needs a change of this code. For a product [@camera-external-doc]: enable the UVC driver in the kernel, add the external provider service to the packages and the file `external_camera_config.xml` to `/vendor/etc` (nodes to ignore, number of buffers, maximum rate for each size), declare the instance `external/0` in the VINTF manifest, and label it in the policy. The device feature `android.hardware.camera.external` tells applications what to expect. Many applications look for a front or back camera and find none: this is the most frequent surprise of a kiosk project.

**[libcamera]{.idx key="camera!libcamera"}.** This project drives complex cameras on a mainline kernel, where the driver exposes each block of the image processor through the Media Controller interface. The tree contains it (`external/libcamera`), with pipelines for the Raspberry Pi (`rpi`), Rockchip (`rkisp1`), NXP i.MX8 (`imx8-isi`), and simple receivers (`simple`), and a layer `src/android` that presents a camera module of the generation of `libhardware` (`camera_module_t`). Two consequences for a product: a provider process that loads such a module is needed (AOSP has one with the HIDL 2.4 interface, `hardware/interfaces/camera/provider/2.4/default`), and the `Android.bp` file of the tree builds the variants that Google uses (`virtual`, and one for Intel IPU7), not the one of your board. The alternative is a HAL on the simple V4L2 interface, for a camera module with an integrated image processor. The external provider is a good base for it.

**Virtual cameras.** An application with the right role can create a camera whose images it produces: a phone used as the webcam of another device, a remote session. The service `virtual_camera` (`frameworks/av/services/camera/virtualcamera`) implements the AIDL interfaces of the HAL, runs on the system partition, and is started on demand (its `.rc` file is `disabled` and declares `ICameraProvider/virtual/0`). The virtual camera belongs to a *virtual device* of the `VirtualDeviceManager`.

Several sensors that look in the same direction may form one *logical camera*. The application opens one device; the HAL chooses the sensor according to the zoom and synchronizes the exposures. The identifiers of the physical cameras stay available for an application that wants them, with their own streams and settings (`physicalCameraSettings` in the request).

## The driver before the HAL {#sec-camera-driver}

On a board of your own, the camera starts in the kernel. A MIPI sensor is an I2C device for its registers, and a CSI-2 transmitter for its pictures. The [device tree]{.idx key="camera!device tree"} describes both. This is the example of the binding of a common sensor in the kernel (`sony,imx219.yaml`):

```dts
imx219: sensor@10 {
    compatible = "sony,imx219";
    reg = <0x10>;
    clocks = <&imx219_clk>;
    VANA-supply = <&imx219_vana>;   /* 2.8v */
    VDIG-supply = <&imx219_vdig>;   /* 1.8v */
    VDDL-supply = <&imx219_vddl>;   /* 1.2v */
    port {
        imx219_0: endpoint {
            remote-endpoint = <&csi1_ep>;
            data-lanes = <1 2>;
            clock-noncontinuous;
            link-frequencies = /bits/ 64 <456000000>;
        };
    };
};
```

Work in this order, and go to the next step only when the previous one is correct: the three supplies, the clock and the reset, with an oscilloscope; the identifier register of the sensor, read by the `probe()` of its driver; the CSI-2 receiver, whose counters of errors must stay at zero; then a picture in memory, without Android. The rules for sensor drivers are in the kernel documentation [@camera-sensor-kernel-doc].

The last step deserves a script, because each new kernel must pass it again. The example `35-v4l2-check` asks the driver for a format and a rate, captures two seconds, and verifies the numbers and the times of the frames. The kernel has a virtual camera, [`vivid`]{.idx key="vivid (driver)"}, that behaves as a real driver [@camera-vivid-doc]. Cuttlefish contains the module, and the option `-v` loads it:

```
# v4l2check.sh -v
/dev/video1: vivid, 640 x 360 NV12, 25/s
ok    capture and streaming
ok    format: 640/360 NV12
ok    50 frames, rate 24.96/s
ok    no frame lost by the driver
ok    timestamps grow, monotonic clock
# v4l2check.sh -v 1000 700 NV12 25 | grep FAIL
FAIL  format: 1280/720 NV12
# v4l2check.sh -v 1920 1080 NV12 60 | grep FAIL
FAIL  120 frames, rate 29.99/s
```

The two failures are normal for V4L2, and surprise the authors of a HAL. A driver that receives an unknown size does not return an error: it answers with the nearest one that it has. And it accepts a rate of 60, then delivers what this size allows. A HAL must read back what it obtained, and publish in its characteristics only the combinations that were measured.

The timestamps need the same care. The buffers of `vivid` have the flags `ts-monotonic` and `ts-src-eof`: the time of the *end* of the frame, on a clock that stops during suspend. Android wants the *start* of the exposure. The external provider of AOSP takes the time of the driver as it is, and a comment of `ExternalCameraDeviceSession.cpp` says that the end of the frame is better than the time of the call. This is acceptable for a video call, not for stabilization. A HAL that declares the source `REALTIME` must subtract the readout and the exposure, and convert the time to the clock that includes suspend, the one of the sensors ([chapter 46](#ch-sensors)).

## Testing and debugging {#sec-camera-debug}

Correctness of the interface is checked by VTS (`VtsAidlHalCameraProvider_TargetTest`) and by the CTS. The images themselves are checked by the [ITS]{.idx key="ITS (camera)"}, the image test suite of CTS Verifier: the device is on a stand in front of charts, scripts on the host send requests with exact settings and measure the pictures: linearity of the exposure, noise, geometry, latency of the settings, synchronization with the gyroscope [@camera-its-doc]. `burst.c` is a very small version of its first tests. Run the ITS early: several of its failures (wrong timestamps, wrong noise model) need changes in the driver.

| Symptom | Look at | Usual cause |
|---|---|---|
| No camera in the list | `dumpsys media.camera`, first lines | provider absent from the manifest or not started |
| `CAMERA_DISABLED` | "Access Denial" in the log | background application, privacy switch, policy of an administrator |
| Session refused | log of the HAL at `configureStreams` | combination not supported, or gralloc usage unknown |
| Preview freezes | "In-flight requests" in the dump | a buffer or a result never returned |
| Rate too low | "currently dequeued", exposure time in the results | consumer too slow; or long exposure in the dark, which is normal |
| Green or shifted image | stride and format of the buffer | gralloc and HAL disagree |

: Diagnosis of the camera {#tbl-camera-debug}

A last command is useful for a device with a screen that does not match its sensor. A sensor is mounted with an angle (`android.sensor.orientation`, usually 90 or 270), and applications compute the rotation from it and from the display. On a board where the camera was glued in another direction, correct the characteristic in the HAL, not in the applications; `cmd media.camera set-rotate-and-crop` tests the effect of a compensation.

::: exercises
1. Run `burst` with 16 frames and a size of 1856x1392. Compare the delay between the start and the result with the one of 640x480. What takes the time in this HAL?
2. Change `BUFFERS` to 3 and remove `AImage_delete()` from `on_image()`. Predict the number of results before the capture stops, then check it.
3. Send a request with an exposure of 50 ms. What happens to the interval between the frames? Which tag of the result explains it?
4. The eviction of the example was decided at equal priority. Open the camera application, keep it in the foreground, and start `burst`. Which one wins, and what are the scores?
5. Copy `emu_camera_front.json`, declare a sensor of 4000x3000, and describe the steps to have it used by a Cuttlefish product. Which tags must change together?
6. A client reports that the preview runs at 15 frames per second in the evening and 30 at noon. Which request setting would you check before the driver?
7. Your board has a UVC camera and an application that calls `CameraManager.getCameraIdList()` and takes the first camera with `LENS_FACING_BACK`. List two ways to make it work, and their cost.
:::
