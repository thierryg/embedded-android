# Media: Codecs, Containers, DRM {#ch-media}

A video file is a hostile input: a complex format, parsed and decoded by code that aims for speed, on data that comes from anywhere. This explains the shape of the media layer of Android more than any other reason. This chapter shows which process opens the file, which one decodes it, how the compressed data and the pictures travel between them, and what a vendor provides for a hardware codec. Two programs of the book follow the complete path, one with a clear video and one with an encrypted video.

## Who runs what {#sec-media-processes}

The media layer is spread over processes that have few rights each. On the virtual device:

| Process | Partition | User, SELinux domain | Role |
|---|---|---|---|
| `mediaserver` | system | `media`, `mediaserver` | players and recorders of the simple API; resource manager |
| `media.extractor` | system, plugins in an APEX | `mediaex`, `mediaextractor` | opens containers (MP4, Matroska...) |
| `media.swcodec` | an APEX | `mediacodec`, `mediaswcodec` | software codecs (`com.android.media.swcodec`) |
| codec HAL | vendor | `mediacodec`, `mediacodec` | codecs of the vendor |
| DRM HAL | vendor or APEX | `media`, `hal_drm_*` | licenses, decryption |
| `media.metrics` | system | `media`, `mediametrics` | statistics of the sessions |
| `drmserver` | system | `drm`, `drmserver` | the old DRM of file downloads |

: The processes of the media layer {#tbl-media-processes}

The two processes that touch the data of the file are the most confined. `media.extractor` and `media.swcodec` have no capability, a [seccomp]{.idx key="seccomp!media"} filter, and no access to the network:

```
$ grep -E 'CapEff|NoNewPrivs|Seccomp:' /proc/$(pidof media.swcodec)/status
CapEff:     0000000000000000
NoNewPrivs: 1
Seccomp:    2
```

The filter is a text file, `/apex/com.android.media.swcodec/etc/seccomp_policy/mediaswcodec.policy`, which lists the permitted system calls. It allows `mmap()` only without the combination of write and execute. A vendor adds the calls that its libraries need in a second file under `/vendor/etc/seccomp_policy/`. The filter is installed first, before the codecs are loaded (`SetUpMinijail()` in `main_swcodecservice.cpp`). An attacker who controls the decoder is in a process that can compute, answer its client, and little else. [Chapter 48](#ch-security) describes seccomp.

![The processes of a playback](figures/ch34-processes.pdf){#fig-media-processes width=100%}

The figure shows two ways to play a file. `MediaPlayer` is a remote control: the player itself, `NuPlayer`, runs in `mediaserver` (`frameworks/av/media/libmediaplayerservice/nuplayer`). Most applications use a player library instead, such as Media3 ExoPlayer, which reads the network and the container in the application and asks the system for codecs only. In both cases the client side of the codec is the same library, `libstagefright`, loaded in the process that uses it. A crash in this part is a crash of the application.

::: {.history title="From the 2014 course"}
The slides draw one block, "StageFright", in `mediaserver`: parsers, the players AwesomePlayer and NuPlayer, codecs through OpenMAX IL plugins, and Widevine. This process held all the permissions at once: camera, audio, video driver, files, network. Android 7.0 began the separation described above, to reduce the effect of the vulnerabilities of the media code [@arch-media]. AwesomePlayer is gone, NuPlayer remains, and OpenMAX is replaced by Codec2. The class names `OMXNodeInstance`, `ACodec`, and the aliases `OMX.google.*` in the lists are what is left of it.
:::

## MediaCodec: the contract {#sec-media-codec}

[`MediaCodec`]{.idx key="MediaCodec"} (Java) and `AMediaCodec` (NDK, `<media/NdkMediaCodec.h>`) are the same object. It is a box with two queues of buffers. The client takes an empty input buffer, fills it with one *access unit* (one coded picture, one audio frame), and gives it back. At the other end, it takes a full output buffer, uses it, and releases it. Between two calls the buffer belongs to the codec, and touching it is an error.

![States of a codec](figures/ch34-states.pdf){#fig-media-states width=100%}

The number of buffers is fixed by the codec, not by the client. So the client must never wait for an output before it gives the next input: a decoder with picture reordering, or an encoder with several threads, needs several inputs before the first output. The loop of the example does both sides without blocking on the first one:

```{.c include="34-mediacodec/clip.c" snippet="loop"}
```

Four details of this loop cause most of the bugs in real code:

- `INFO_OUTPUT_FORMAT_CHANGED` comes before the first picture. The real layout (stride, crop, color format) and, for an encoder, the headers of the stream (`csd-0`, `csd-1`: sequence and picture parameter sets for H.264) are in this format, not in the format that was given to `configure()`.
- The end of the stream is a flag that travels through the codec like a frame. The pictures still inside come out before it. Stopping after the last input loses them.
- The presentation time identifies a picture. The codec returns pictures in presentation order, whatever the order of the inputs.
- The input layout of an encoder has padding. For 640x360, the H.264 encoder of Android asked for a stride of 640 bytes and a height of 450 lines. The first version of `clip.c` computed the position of the chroma with this height and the size of the buffer, and crashed. The planes are described by the entry `image-data` of the format, and by `getInputImage()` in Java. A `Surface` as input avoids the question.

The program encodes 120 frames of 640x360, writes them with the multiplexer (`AMediaMuxer`), reads the file with the extractor (`AMediaExtractor`), decodes them, and compares the pixels:

```
$ clip -n 120 /data/local/tmp/clip.mp4
encode  c2.android.avc.encoder       120 frames, 349 frames/s, delay 4.1 ms
mp4     454462 bytes, 91 times smaller than the frames
decode  c2.android.avc.decoder       120 frames, 515 frames/s, delay 7.9 ms
quality at least 51.9 dB on 120 frames of 345600 bytes
```

The mode with callbacks (`AMediaCodec_setAsyncNotifyCallback()`, `MediaCodec.setCallback()`) removes the polling. It is the one to use in a product.

### A program without an application {#sec-media-threadpool}

The first run of `clip.c` waited forever for its first frame, and the log of `media.swcodec` contained `registerSender -- returned error` followed by `received corrupted work items`. The codec returns its work with a Binder call *to the client* (`IComponentListener.onWorkDone()`), and passes the memory through a second callback interface, the buffer pool. The program had no Binder thread to receive these calls. Applications get theirs from the zygote; a native program must start them:

```{.c include="34-mediacodec/clip.c" snippet="pool"}
```

This applies to all the native daemons that a product adds and that use a service with callbacks ([chapter 25](#ch-aidl)).

## Codec2: the interface below {#sec-media-codec2}

[Codec2]{.idx key="Codec2"} is the interface between `MediaCodec` and the implementations. It exists twice with the same model: as C++ classes (`C2Component`, `C2Work`, `C2Buffer` in `frameworks/av/media/codec2/core`), which a codec implements, and as a stable AIDL HAL (`hardware/interfaces/media/c2/aidl`), which carries them between processes. The versions 1.0 to 1.2 in HIDL are kept for older vendor partitions; `media.c2.hal.selection` says which one is in use (`aidl` here).

```{.stack caption="Codec2 between the API and a codec" #fig-media-c2-stack}
API [blue]: MediaCodec (Java) | AMediaCodec (NDK)
libstagefright [blue]: MediaCodec: states, errors | MediaCodecList: choice of the codec
libsfplugin_ccodec [blue]: CCodec: control | CCodecConfig: keys to C2Param | CCodecBufferChannel: data
-- IComponentStore, IComponent, IComponentListener (Binder); buffers as descriptors --
HAL library [green]: libcodec2_aidl: ComponentStore, Component, conversion of the types
Codec [orange]: SimpleC2Component: C2SoftAvcDec, C2SoftHevcEnc... | V4L2 components | vendor component
```

The interface is small:

| Interface | Main methods |
|---|---|
| `IComponentStore` | `listComponents()`, `createComponent()`, `createInterface()`, `createInputSurface()` |
| `IComponent` | `start()`, `queue()`, `flush()`, `drain()`, `stop()`, `reset()`, `release()`, `createBlockPool()` |
| `IComponentListener` | `onWorkDone()`, `onInputBuffersReleased()`, `onError()`, `onTripped()` |
| `IConfigurable` | `query()`, `config()`, `querySupportedParams()`, `querySupportedValues()` |

: The AIDL interfaces of Codec2 {#tbl-media-c2-aidl}

A client sends [work items]{.idx key="Codec2!work"}. A `Work` holds the input `FrameData` (flags, an *ordinal* with the time and the frame number, buffers) and a list of `Worklet`, one per component of the chain, where the output will be written. The same item comes back with its output filled. All calls that carry data are asynchronous, and a call may carry several items (`WorkBundle`):

```{.seq caption="One frame through a software codec" #fig-media-c2-seq}
participants: Client thread, CCodec, media.swcodec, Codec thread
Client thread -> CCodec: queueInputBuffer(index)
CCodec: wraps the buffer in a C2Work
CCodec -> media.swcodec: IComponent.queue(WorkBundle)
media.swcodec -> Codec thread: SimpleC2Component queue
Codec thread: process(work, pool)
Codec thread: allocates the output in the block pool
Codec thread --> CCodec: IComponentListener.onWorkDone()
CCodec --> Client thread: output buffer available
Client thread -> CCodec: releaseOutputBuffer(render)
```

All parameters use one mechanism. Every setting is a `C2Param`: an index that contains the type, the direction, and the port, then a structure of fixed layout. `config()` takes a set of these blobs and returns the settings that it had to change, one `SettingResult` for each. `CCodecConfig` contains the table that converts the string keys of `MediaFormat` to parameters. Keys with the prefix `vendor.` pass to the component without a table entry, which is how a vendor exposes a special function of its encoder without a change of the framework.

### Where the buffers live {#sec-media-buffers}

A picture of 3840x2160 pixels in 10 bits is 25 MB; copies are out of the question. Codec2 defines two sorts of memory, linear blocks (compressed data) and graphic blocks (pictures), both in [dma-buf]{.idx key="dma-buf!codecs"} objects. They are allocated from the heap `/dev/dma_heap/system`, from gralloc, or from the `BufferQueue` of the output surface. While the example encodes, the descriptors of the codec process show both kinds:

```
# ls -l /proc/$(pidof media.swcodec)/fd | grep -oE '/dmabuf[^ ]*' | sort | uniq -c
      9 /dmabuf:C2GrallocAllocation
     10 /dmabuf:system
```

Buffers are recycled. The [buffer pool]{.idx key="Codec2!buffer pool"} (`android.hardware.media.bufferpool2`) passes a descriptor the first time a buffer is used, then only its number, and an FMQ carries the notices of release. This is what avoids the cost of `mmap()` for each frame.

When the output is a `Surface`, no pixel goes to the client. The component allocates its pictures through `IGraphicBufferAllocator`, which stands for the queue of the surface; `releaseOutputBuffer(index, true)` or its variant with a time queues the picture for SurfaceFlinger ([chapter 40](#ch-graphics)). A hardware decoder can then write a picture that the display controller reads directly.

## The list of codecs, and which one is chosen {#sec-media-list}

`MediaCodecList` is built at the first use from two sources: the components declared by the stores (`listComponents()`: name, media type, rank) and XML files which describe their limits. The file of the software codecs is in the APEX; the file of the vendor is `/vendor/etc/media_codecs.xml`, with its includes. The entry of the vendor codec of Cuttlefish shows the vocabulary:

```xml
<MediaCodec name="c2.cuttlefish.hevc.decoder" type="video/hevc">
    <Attribute name="software-codec" />
    <Limit name="size" min="2x2" max="4096x4096" />
    <Limit name="block-size" value="8x8" />
    <Limit name="blocks-per-second" range="1-2000000" />
    <Limit name="concurrent-instances" max="32" />
    <Feature name="adaptive-playback" />
    ...
</MediaCodec>
```

`createDecoderByType()` takes the first codec of the list for this type, and the list is sorted by [rank]{.idx key="Codec2!rank"}, the lowest first. `dumpsys media.player` prints the whole list with the ranks:

| Codec | Rank | Where it runs | Security model |
|---|---|---|---|
| `c2.android.aac.decoder` | 8 | `media.swcodec` | sandboxed |
| `c2.android.inproc.aac.decoder` | 255 | in the client | memory safe |
| `c2.cuttlefish.hevc.decoder` | 256 | vendor HAL | sandboxed |
| `c2.android.hevc.decoder` | 512 | `media.swcodec` | sandboxed |
| `c2.android.av1-dav1d.decoder` | 512 | `media.swcodec` | sandboxed |
| `c2.android.av1.decoder` | 1024 | `media.swcodec` | sandboxed |

: Rank of some codecs on the virtual device {#tbl-media-ranks}

The convention is visible: software audio is preferred to anything, because it costs less energy than waking another block; for video, the vendor (256) wins over software (512). The rank explains the result of the example for H.265: the encoder is `c2.android.hevc.encoder`, the decoder is the one of the vendor. An XML file can set another rank for a codec (`rank="..."`), and `debug.stagefright.swcodec=1` puts the software codecs first, a fast way to know if a defect belongs to the hardware codec.

A rank does not consider the content. To choose with it, an application calls `findDecoderForFormat()`, which tests the size, the rate, and the profile against the limits. The limits that the vendor declares must therefore be true: the CTS checks them, including the number of concurrent instances [@media-oem-doc] and the measured rates of `media_codecs_performance.xml`.

The column "security model" is a property of the API of `MediaCodecInfo`. The three codecs `c2.android.inproc.*` (AAC, FLAC, MP3) come from a library of the APEX, `frameworks/av/media/module/libapexcodecs`, and run in the process of the client without any Binder call. This is acceptable because they are written in a memory-safe way (`SECURITY_MODEL_MEMORY_SAFE`): the sandbox replaced a property that the language now gives. Their high rank keeps them from being chosen by default.

### Too many codecs {#sec-media-resources}

A hardware block decodes a limited number of streams. `ResourceManagerService`, in `mediaserver`, arbitrates. Each `MediaCodec` declares what it holds; when a creation fails for lack of resources, the framework asks the manager to take a codec from another process: the largest one of the process with the lowest priority, which must be lower than the priority of the requester (`ProcessPriorityReclaimPolicy.cpp`). The victim receives a `CodecException` whose `getErrorCode()` is `ERROR_RECLAIMED` and must build its codec again. The log of the service shows each session:

```
$ dumpsys media.resource_manager
  Policies:
    SupportsMultipleSecureCodecs: 1
    SupportsSecureWithNonSecureCodec: 1
  Processes:
    Pid: 21647
      Client:
        Name: c2.android.avc.encoder
        Resources:
non-secure-codec/sw-video-codec:[]:1
battery/sw-video-codec:[]:1
```

An application that is visible and never releases its players blocks the others. On a product with one hardware decoder, this dump is the answer to "the video of the second application is black".

## Extractors {#sec-media-extractors}

`MediaExtractor` separates a container into tracks. The parsing happens in `media.extractor`. This process does not even receive the file descriptor: the client keeps it, passes a data source, and the parser asks for blocks by Binder calls. The service returns an `IMediaExtractor`, and the samples come back in shared memory. The parsers are plugins of the APEX `com.android.media` (`/apex/com.android.media/lib64/extractors`), so that a fix does not wait for a system update. Each plugin exports a structure `ExtractorDef` with a version, a UUID, and a function `sniff()`, which returns its confidence between 0 and 1 that the file is in its format. The best answer wins, not the file name.

`dumpsys media.extractor` lists them and the last files opened, with the metadata of the tracks and the requester:

```
Available extractors:
     MP4 Extractor: plugin_version(3), ..., version(2),
       path(/apex/com.android.media/lib64/extractors/libmp4extractor.so),
       supports: 3g2 3ga 3gp 3gpp 3gpp2 m4a m4r m4v mov mp4 qt
...
Recent extractors, most recent first:
  12-24 16:56:24: MPEG4Extractor for mime NULL, source TinyCacheSource(
    CallbackDataSource(774->20874, RemoteDataSource(FileSource(...)))), pid 20874: deleted
    track {widt: (int32_t) 640, nfrm: (int32_t) 30, mime: (char*) video/avc, ...}
```

The numbers `774->20874` are the two sides of the data source, the extractor and the client. The service also looks in `/system/lib64/extractors` and `/system_ext/lib64/extractors`, where a product adds a format of its own. The device has ten extractors: AAC, AMR, FLAC, MIDI, MP3, MP4, MPEG-2 PS and TS, Matroska, Ogg, and WAV. A stream of an adaptive protocol (DASH, HLS) does not use them when a player library handles it: the library has its own parsers.

## Protected content {#sec-media-drm}

[DRM]{.idx key="DRM"} in Android is an exchange of opaque messages. The application transports them between a license server and a plugin of the device, and never holds a key. A plugin implements one *scheme*, identified by a UUID that is also written in the file (the `pssh` box of MP4). AOSP contains one, [ClearKey]{.idx key="DRM!ClearKey"}, where the license is a plain JSON text. It protects nothing, but it takes the same path as the commercial schemes and is ideal to test an integration. Widevine and the others are vendor binaries under license.

| Object of the API | HAL (`hardware/interfaces/drm/aidl`) | Role |
|---|---|---|
| `MediaDrm` | `IDrmPlugin` | sessions, key requests, provisioning, offline licenses |
| `MediaCrypto` | `ICryptoPlugin` | decryption for a codec, with the keys of a session |
| (discovery) | `IDrmFactory` | creates both, for the schemes that it supports |

: The objects of DRM {#tbl-media-drm}

The example encrypts each sample of a video in memory as the scheme *cenc* does (AES in counter mode, the first bytes stay readable), plays the role of the server, and decodes:

```{.c include="34-clearkey/clearkey.c" snippet="license"}
```

```
$ clearkey /data/local/tmp/clip.mp4
plugin   Google, version 14
request  {"kids":["Ym9vay1leGFtcGxlLWtleQ"],"type":"temporary"}
answer   {"keys":[{"kty":"oct","kid":"Ym9vay1leGFtcGxlLWtleQ","k":"MDEyMzQ1Njc4OWFiY2RlZg"}]}
secure decoder required: no
decoded  30 frames, checksum eac0ee05
```

The connection between the license and the codec is the session number, given to a `MediaCrypto`, given to `configure()`. Each encrypted sample is then queued with its description:

```{.c include="34-clearkey/clearkey.c" snippet="secure"}
```

Without the license the first sample is refused with an error of the decryption (`-n` in the example). With it, the checksum of the pictures is the same as for the clear file.

```{.seq caption="An encrypted sample" #fig-media-drm-seq}
participants: Application, DRM HAL, Server, CCodec, Codec
Application -> DRM HAL: getKeyRequest(pssh)
DRM HAL --> Application: opaque request
Application -> Server: request (HTTPS)
Server --> Application: license
Application -> DRM HAL: provideKeyResponse()
== for each sample ==
Application -> CCodec: queueSecureInputBuffer(iv, key id)
CCodec -> DRM HAL: ICryptoPlugin.decrypt()
DRM HAL --> CCodec: clear data, or a secure handle
CCodec -> Codec: IComponent.queue()
```

The level of protection depends on the two last arrows. With a software scheme (`SW_SECURE_CRYPTO`), the clear samples come back in ordinary memory, in the process of the client. With a hardware scheme (`HW_SECURE_ALL`), `decrypt()` runs in the trusted environment and writes to a protected buffer that the processor cannot read. The CPU only sees a handle. The decoder must then be a *secure* component (a name that ends with `.secure`, created when `requiresSecureDecoderComponent()` returns true), its output is protected too, and only a protected plane of the display can show it. This chain needs the secure world, the memory firewall of the SoC, the decoder, and the display controller to agree. It cannot be tested on the virtual device, and it is one of the longest items of the integration of a product that shows films.

The client side of the HAL (`frameworks/av/drm/libmediadrm`) runs in the application. The documentation still describes a process `mediadrmserver` [@media-drm-doc]; the tree and the device of this book no longer have it.

## Performance class and transcoding {#sec-media-class}

An application that wants to know what a device can do has a hundred capabilities to query. The [media performance class]{.idx key="media performance class"} summarizes them: `Build.VERSION.MEDIA_PERFORMANCE_CLASS` is an API level, and a device that declares 35 satisfies the list of that level in the compatibility definition: number of concurrent codec sessions, time to initialize a codec, frames dropped, latency of audio and camera, memory, speed of the storage [@media-class-doc]. The value comes from `ro.odm.build.media_performance_class`. It is a promise of the manufacturer, checked by the CTS; it does not change by itself at a system update, and 0 means that nothing is declared, which is the case of Cuttlefish.

[Compatible media transcoding]{.idx key="transcoding"} solves another problem: cameras record in H.265, and an application may not support it. An application that declares its formats (`ApplicationMediaCapabilities`) receives an H.264 version when it opens such a file [@media-transcoding-doc]. The mechanism crosses three modules: MediaProvider sees the opening through FUSE ([chapter 47](#ch-storage)), checks the capabilities of the reader (`TranscodeHelperImpl.java`), and asks the service `media.transcoding`, in the APEX `com.android.media`, to do the work. The service runs with the task profile `ServiceCapacityLow`, on the small cores. It is declared `disabled` in its `.rc` file and does not run on the virtual device, whose emulated camera records H.264.

## Bringing a hardware codec to a product {#sec-media-porting}

Four elements are needed, and Cuttlefish has a complete small example of each in `device/google/cuttlefish/guest/hals/codec2` (new in the sources of 2026):

1. A component. The class `SimpleC2Component` (`frameworks/av/media/codec2/components/base`) provides the thread, the queue, and the states; the codec implements `onInit()`, `process()`, `drain()`, and `onFlush_sm()`, and declares its parameters in an interface class. For a kernel driver that follows the V4L2 stateful API, the project `external/v4l2_codec2` contains ready components (`c2.v4l2.avc.decoder`, `c2.v4l2.vp9.decoder`...).
2. A store and a service, registered as `IComponentStore/default`. The main program is short:

   ```cpp
     std::shared_ptr<C2ComponentStore> nativeStore =
         std::make_shared<android::CuttlefishComponentStore>();
     std::shared_ptr<IComponentStore> store =
         ::ndk::SharedRefBase::make<utils::ComponentStore>(nativeStore);
   ```
3. The declarations: a fragment of the VINTF manifest, an `.rc` file (class `hal`, user `mediacodec`), a seccomp policy, the SELinux domain `mediacodec`, and access to the device node of the driver.
4. The XML description, whose limits come from measurements. The CTS compares them with the reality of the device.

Problems appear in a constant order: the format of the pictures (the decoder and gralloc must agree on the stride and on the modifiers), then the number of buffers (a decoder that keeps 8 references and a surface that keeps 3 pictures need more than 8), then the flush after a seek, then the change of resolution in the middle of a stream.

::: tip
To follow a session, read three dumps in this order: `dumpsys media.metrics` (one line per finished codec session, with name, size, latency, errors), `dumpsys media.resource_manager` (who holds what now), and `dumpsys android.hardware.media.c2.IComponentStore/default` (what the store of the vendor declares). The property `log.tag.CCodecBufferChannel=V` adds the buffers to the log. Perfetto shows when each picture reaches the display ([chapter 62](#ch-tracing)).
:::

::: exercises
1. Run `clip` with `-m video/hevc`, then with `-d c2.android.hevc.decoder`. Which process works in each case? Prove it with `top` during a run of 1500 frames.
2. List the codecs of the device that are not sandboxed. Where are their libraries?
3. Change `clip.c` so that the client waits for the output of a frame before it queues the next one. What happens with H.264, and with H.265? Explain with the delay printed by the program.
4. Start two copies of `clip` with 1500 frames and look at `dumpsys media.resource_manager`. Which information would the manager use to choose a victim?
5. In `clearkey.c`, give the decoder an initialization vector that is wrong by one bit. Does the program fail? What does this say about the protection of integrity in this scheme?
6. Rename an MP4 file to `.mkv` and open it with `clip`-like code. Which extractor is used, and why?
7. A product shows a protected film correctly on its panel, but a black window in a screen recording. Is this a defect?
:::
