# Audio {#ch-audio}

A sound that an application produces crosses three processes before it reaches a converter: the application, `audioserver`, and the audio HAL. This chapter follows it: who chooses the loudspeaker, who mixes, how the samples move without a copy too many, and why the same tone comes out after 5 ms on one path and after 200 ms on another. It ends with what a board that has an ALSA codec needs, and with a client of the HAL that plays a sound without any of the framework.

## The processes and their roles {#sec-audio-overview}

The [audio server]{.idx key="audio!audioserver"} is the native process `/system/bin/audioserver`. Its `main()`, in `frameworks/av/media/audioserver/main_audioserver.cpp`, creates three services and publishes them in the service manager:

- [`AudioFlinger`]{.idx key="AudioFlinger"} (`media.audio_flinger`) moves samples: it owns the threads that mix the tracks of the applications and write to the HAL;
- [`AudioPolicyService`]{.idx key="AudioPolicyService"} (`media.audio_policy`) decides: which device, which output, which volume;
- [`AAudioService`]{.idx key="AAudio!AAudioService"} (`media.aaudio`) gives applications a direct access to the buffer of the hardware. It only starts when the configuration allows this path.

The first two are created together and only then made public, because each calls the other: a client that found `AudioFlinger` before the policy existed could block it. The Java side, `AudioService`, lives in `system_server`. It holds the state that must survive a restart of `audioserver`: volumes, connected devices, audio focus, ringer mode.

```{.stack caption="The audio stack, from the application to the codec" #fig-audio-stack}
Application [blue]: AudioTrack, AudioRecord | AAudio (NDK) | MediaCodec, SoundPool...
system_server [teal]: AudioService: volumes, focus, devices | SpatializerHelper | HardeningEnforcer
-- Binder for control, shared memory for the samples --
audioserver [green]: AudioFlinger *2 | AudioPolicyService *2 | AAudioService
libaudiohal [green]: DeviceHalAidl, StreamHalAidl | HIDL 7.1, 7.0, 6.0 for older vendors
-- stable AIDL: Binder for control, FMQ or MMAP for the samples --
Audio HAL [orange]: IModule/default | IModule/bluetooth | IModule/r_submix | effect IFactory
-- system calls on /dev/snd --
Kernel [gray]: ALSA PCM and controls | ASoC machine, codec, and platform drivers
```

Two rules explain most of the design. Control goes through Binder, samples never do: they travel in shared memory that is prepared once. And the decisions are separated from the work: `AudioFlinger` does not know why a track goes to the headset, the policy never touches a sample.

::: {.history title="From the 2014 course"}
The slides show AudioFlinger inside `mediaserver`, with a vendor library `libaudio.so` loaded in the same process. Android 7.0 split the media server [@arch-media]: audio, camera, codecs, extractors, and DRM now run in separate processes, each with its own SELinux domain. The HAL is a separate process too: `libhardware` modules, then HIDL, now AIDL. OpenSL ES, the native interface of the time, is replaced by AAudio.
:::

## AudioFlinger: threads and tracks {#sec-audio-flinger}

An application that plays creates an `AudioTrack`. The constructor asks the policy for an *output*, a number that designates a thread of AudioFlinger, and then calls `createTrack()` on AudioFlinger. The answer contains a block of shared memory. Its first part is a control block, `audio_track_cblk_t` (`frameworks/av/include/private/media/AudioTrackShared.h`), with the positions of the writer and of the reader and a futex; the rest is a circular buffer. From then on, `AudioTrack.write()` is a `memcpy()` and an update of a counter: no system call, no Binder transaction, unless the buffer is full or empty and one side must sleep.

On the other side, one [playback thread]{.idx key="AudioFlinger!playback thread"} exists for each open output. The class depends on what the output does:

| Class (`Threads.h`) | Work | Used for |
|---|---|---|
| `MixerThread` | resamples and mixes the tracks, applies volumes and effects | the general case |
| `DirectOutputThread` | one track, no mixing, no conversion | HDMI bitstream, exact formats |
| `OffloadThread` | one compressed track, decoded by a DSP | long music with the screen off |
| `DuplicatingThread` | copies one mix to several outputs | ringtone on headset and speaker |
| `SpatializerThread` | multichannel mix, then the spatializer effect | 5.1 or 7.1 on headphones |
| `BitPerfectThread` | no change of the samples | USB converters |
| `MmapPlaybackThread` | no samples: volume, route, and statistics | AAudio MMAP |
| `RecordThread`, `DirectRecordThread` | capture | microphones |

: The threads of AudioFlinger {#tbl-audio-threads}

`dumpsys media.audio_flinger` prints them. On the virtual device, the main output is this one:

```
Output thread 0x77357aafe790, name AudioOut_D, tid 792, type 0 (MIXER):
  I/O handle: 13
  Standby: yes
  Sample rate: 48000 Hz
  HAL frame count: 4096
  HAL format: 0x1 (AUDIO_FORMAT_PCM_16_BIT)
  ...
  Output devices: 0x2 (AUDIO_DEVICE_OUT_SPEAKER)
  Normal frame count: 4096
  Standby delay ns=3000000000
  AudioStreamOut: 0x7733c3813a60 flags 0x2 (AUDIO_OUTPUT_FLAG_PRIMARY)
  No FastMixer
```

A *frame* is one sample of each channel. The thread works by periods of "normal frame count" frames: it mixes one period, writes it to the HAL, and blocks there until the hardware has room. This write is the clock of the whole chain. Three seconds after the last track stops, the thread calls `standby()` on the HAL, which can then power the amplifier down.

### The fast mixer {#sec-audio-fastmixer}

A mixer that runs every 20 ms or more tolerates the delays of a normal thread, but adds at least two periods of latency. The [fast mixer]{.idx key="AudioFlinger!fast mixer"} is a second thread, with a real-time priority (`SCHED_FIFO`, priority 3), which runs at the rate of the HAL. It takes the result of the normal mixer through a pipe, adds up to a few *fast tracks* directly, and writes the sum to the HAL. It does little on purpose: no resampling, no effect, no lock that a normal thread could hold. Its configuration arrives by a lock-free state queue (`fastpath/StateQueue.h`).

`AudioFlinger` creates it only when the HAL has a short period. The test is in the constructor of `MixerThread`: `initFastMixer = mFrameCount < mNormalFrameCount`. The normal frame count is computed from the HAL buffer so that one normal period lasts at least 20 ms (`kNormalPlaybackPeriodMs`):

| HAL period at 48 kHz | Normal mixer | Fast mixer |
|---|---|---|
| 240 frames, 5 ms | 960 frames, 20 ms | yes, every 5 ms |
| 960 frames, 20 ms | 960 frames | no |
| 4096 frames, 85 ms (Cuttlefish) | 4096 frames | no: "No FastMixer" |

: Effect of the period of the HAL {#tbl-audio-periods}

This is the first thing to look at on a product with late sounds: the dump says whether the fast mixer exists, and the HAL frame count says why. An output with the flag `DEEP_BUFFER` never has one: it is meant for music, with long periods that let the processor sleep.

A track is only accepted as fast if its sample rate is the rate of the device, if a slot is free, and if the client has a callback thread with a real-time priority. That priority is granted by `system_server`: `SchedulingPolicyService` (`scheduling_policy`) raises the thread of the application on the request of `audioserver`. The other conditions are described with the design of the reduced latency [@audio-latency-doc].

## AAudio and MMAP {#sec-audio-aaudio}

[AAudio]{.idx key="AAudio"} is the native interface (`<aaudio/AAudio.h>`). It has two back ends. The *legacy* one is an `AudioTrack`. The other is [MMAP]{.idx key="AAudio!MMAP"}: the HAL opens a stream without interrupts (`AUDIO_OUTPUT_FLAG_MMAP_NOIRQ`), and exports the buffer of the DMA itself. The writer places its samples just ahead of the read position of the hardware. Nobody wakes up at the end of each period: the position is estimated from timestamps of the hardware [@audio-aaudio-doc].

![The data paths of a playback stream](figures/ch33-paths.pdf){#fig-audio-paths width=96%}

In *exclusive* mode one application owns this buffer. In *shared* mode a thread of `AAudioService` mixes several clients into it (`AAudioServiceEndpointPlay.cpp`), with priority `SCHED_FIFO` 3 against 2 for the callback thread of the application. The path depends on three conditions: a mix port with the MMAP flag in the configuration of the HAL, a HAL that implements it, and a policy. The policy comes from `IModule.getMmapPolicyInfos()`; the HAL of Cuttlefish reads it from properties:

```
[aaudio.hw_burst_min_usec]: [2000]
[aaudio.mmap_exclusive_policy]: [2]
[aaudio.mmap_policy]: [2]
```

The value 2 means "try MMAP, fall back if it fails"; 1 is never, 3 is always (`AudioMMapPolicy.aidl`).

### Measuring it {#sec-audio-measure}

The parameters given to AAudio are wishes. The only way to know the path is to ask after the opening, which is what the example does:

```{.c include="33-aaudio-tone/tone.c" snippet="open"}
```

The latency needs no microphone. `AAudioStream_getTimestamp()` returns a pair: the frame number N was at the output of the device at the time T. The program knows the number of the next frame that it will write, so it can compute when this frame will be heard:

```{.c include="33-aaudio-tone/tone.c" snippet="latency"}
```

On the virtual device:

```
$ tone -m low -b 2                          $ tone -m none
path         MMAP                           path         AudioTrack (AudioFlinger)
granted      performance low, shared        granted      performance none, shared
burst        120 frames (2.5 ms)            burst        4098 frames (85.4 ms)
buffer       240 frames of 1920             buffer       8196 frames of 8196
latency      4.9 ms (min 4.5, max 5.2)      latency      208.7 ms (min 170.6, max 256.2)
underruns    0                              underruns    0
```

The burst is the unit of transfer of the device. The latency of the first path is nearly the size of the buffer that the program keeps full: 240 frames are 5 ms. The program can go down to one burst; if it is late once, it hears a click and `AAudioStream_getXRunCount()` increases. The usual strategy is to begin with two bursts and to add one after each underrun. The second path shows two buffers of 85 ms, one in the track and one in the HAL, plus the time spent waiting for the next period.

Do not trust one measure. On the virtual device, with a busy host, 16 of 60 runs gave a result that was too small by about 10, 20, or 30 ms: -5.1 ms instead of 4.9, or 4.9 instead of 14.8 with six bursts. The first is absurd, the second looks good. The dump of AAudio (`dumpsys media.aaudio`) shows a device buffer of 480 frames, 10 ms: the position of the device was probably wrong by whole turns of this ring, and no underrun was counted. The program compares its result with the content of the buffer, and prints `impossible` when it is smaller. Do the same check on your board, where the timestamps come from your HAL.

The mode `exclusive` shows a failure that is worth knowing, because it is silent. The shell asks for low latency and exclusive access, and receives the slowest path:

```
$ tone -m low -s exclusive
path         AudioTrack (AudioFlinger)
granted      performance none, sharing shared
```

The log explains it. The HAL opened the MMAP stream and returned a descriptor of its buffer, but SELinux refused to pass it to the process:

```
avc:  denied  { read write } for path="/memfd:mmap-sim-69 (deleted)" ...
      scontext=u:r:shell:s0 ...
```

AAudio then tried its next choice, the legacy path. On a new board, a missing rule for the memory of the HAL has exactly this symptom: everything works, 200 ms late. The latency from input to output of a finished product is measured with a loopback cable or adapter; the documentation lists the methods [@audio-latency-doc].

## The policy: who decides {#sec-audio-policy}

[`AudioPolicyService`]{.idx key="AudioPolicyService"} checks permissions and tracks the clients. It delegates the decisions to `AudioPolicyManager` (`services/audiopolicy/managerdefault`), which knows the devices and the outputs, which in turn asks an [engine]{.idx key="audio policy!engine"} for the rules. The engine is a library chosen by the configuration: `libaudiopolicyenginedefault.so`, with the rules of a phone written in C++, or `libaudiopolicyengineconfigurable.so`, whose rules are data, used by cars and other products with unusual devices.

An application never names an output. It gives [audio attributes]{.idx key="audio attributes"}: the *usage* says why it plays (`USAGE_MEDIA`, `USAGE_ALARM`, `USAGE_VOICE_COMMUNICATION`), the *content type* says what (music, speech), flags add constraints. Everything else is deduced.

![From the attributes of a stream to a device](figures/ch33-policy.pdf){#fig-audio-policy width=82%}

A *product strategy* groups the usages that must follow the same route; a *volume group* groups those that share a slider. The dump of the policy prints the result of the engine for each strategy:

```
$ dumpsys media.audio_policy
...
    -STRATEGY_MEDIA (id: 0)(ZoneId: 0)
      Selected Device: {AUDIO_DEVICE_OUT_SPEAKER, @:}
       Group: 10 stream: AUDIO_STREAM_MUSIC
        Attributes: { Content type: AUDIO_CONTENT_TYPE_UNKNOWN Usage: AUDIO_USAGE_MEDIA ...
    -STRATEGY_PHONE (id: 1)(ZoneId: 0)
```

When two strategies compete for one device, the one with the higher priority wins: with the default engine, the phone, then enforced sounds (camera shutter), then alarms and ringtones, accessibility, notifications, media, and key tones. These names are visible in the design document that the sources now contain, `frameworks/av/services/audiopolicy/AudioPolicyDesignAndImplementationOverview.md`, the best introduction to this code.

### Ports, routes, and the configuration file {#sec-audio-config}

The policy sees the hardware as a graph. A [device port]{.idx key="audio policy!port"} is a loudspeaker, a microphone, a connector. A *mix port* is a stream that the HAL can open, with its formats and flags. A *route* says which sources may reach a sink. A [patch]{.idx key="audio policy!patch"} is an active connection. A product declares the graph in `audio_policy_configuration.xml`. Extract of the primary module of the device:

```xml
<mixPort name="primary output" role="source" flags="AUDIO_OUTPUT_FLAG_PRIMARY">
    <profile name="" format="AUDIO_FORMAT_PCM_16_BIT"
             samplingRates="8000 11025 16000 32000 44100 48000"
             channelMasks="AUDIO_CHANNEL_OUT_MONO AUDIO_CHANNEL_OUT_STEREO"/>
</mixPort>
<devicePort tagName="Speaker" type="AUDIO_DEVICE_OUT_SPEAKER" role="sink"/>
<route type="mix" sink="Speaker"
       sources="primary output,compressed_offload,mmap_no_irq_out"/>
```

::: warning
With an AIDL HAL, the framework no longer reads this file. The HAL describes its ports and routes itself, through `IModule.getAudioPorts()` and `getAudioRoutes()`, and its engine through `IConfig`. The policy says so in its dump: `Config source: AIDL HAL`. The example HAL of AOSP parses the XML with `AudioPolicyConfigXmlConverter` to build its answer; another HAL may do without any file. With a HIDL HAL, the framework still reads the XML.
:::

Volume curves map the position of a slider to decibels, per volume group and per category of device; the attenuation is applied by AudioFlinger when it mixes, or by the codec if the HAL implements hardware volume. `dumpsys audio` shows the index chosen by the user (`Volume Groups (device: index)`), `dumpsys media.audio_policy` the curves.

### The start of a track {#sec-audio-start}

```{.seq caption="Opening and starting a playback track" #fig-audio-start}
participants: Application, Policy, AudioFlinger, Audio HAL
Application -> Policy: getOutputForAttr(attributes, format, flags)
Policy: engine: strategy, device, then the best output
Policy --> Application: output 13, port id
Application -> AudioFlinger: createTrack(output 13)
AudioFlinger --> Application: shared memory, flags granted
Application -> AudioFlinger: start()
AudioFlinger -> Policy: startOutput(port id)
Policy -> AudioFlinger: createAudioPatch() if the route changes
AudioFlinger -> Audio HAL: setAudioPatch(), then commands start and burst
== then only shared memory and message queues ==
```

A change of device while a track plays follows the same way: a headset is connected, `AudioService` receives the event and informs the policy, which recomputes the device of each active strategy and sends new patches. If the new device needs another output, the track is invalidated and the client library creates it again, without the application noticing.

## The AIDL audio HAL {#sec-audio-hal}

The interfaces are in `hardware/interfaces/audio/aidl/android/hardware/audio/`: `core` for the devices and the streams, `effect` for the effects. One service exists per [module]{.idx key="audio HAL!module"}, that is per piece of hardware that is managed separately:

```
android.hardware.audio.core.IConfig/default
android.hardware.audio.core.IModule/default
android.hardware.audio.core.IModule/bluetooth
android.hardware.audio.core.IModule/r_submix
android.hardware.audio.effect.IFactory/default
```

`r_submix` is not hardware: it is a loop that captures the sound of the system, for a screen cast or a recording. `libaudiohal` chooses the transport at the start: AIDL if the service is declared in the VINTF manifest, then HIDL 7.1, 7.0, and 6.0 (`FactoryHal.cpp`). Older versions are not supported any more.

The life of a stream uses Binder only at both ends:

1. `setAudioPortConfig()` fixes the format of the mix port and selects the device port. If the HAL refuses, it returns the configuration that it suggests.
2. `setAudioPatch()` connects both. This is where a real HAL programs the mixer of the codec. The answer contains the minimum size of the buffer and the latency.
3. `openOutputStream()` returns an `IStreamOut` and a [`StreamDescriptor`]{.idx key="audio HAL!StreamDescriptor"}: the descriptors of three [Fast Message Queues]{.idx key="FMQ"}, for the commands, the replies, and the samples; or, for an MMAP stream, the buffer itself instead of the third queue.

Then the client writes samples in the data queue, sends a command `burst(n)`, and waits for the reply, which gives the state, the position of the hardware, the latency, and the underruns. The commands drive a state machine that is part of the interface:

![States of an output stream, and the commands that change them](figures/ch33-stream.pdf){#fig-audio-stream width=100%}

Nothing plays before the first burst, so the HAL may open the PCM device late. A drain can finish early (`DRAIN_EARLY_NOTIFY`), which lets an offloaded song follow another without silence.

::: {.history title="From the 2014 course"}
The former HAL was a C structure, `struct audio_stream_out`, whose function `write()` was called directly by the mixer thread. HIDL replaced it with interfaces and introduced the message queues, but kept its semantics, `write()` and `standby()`. The AIDL version makes the states explicit and testable: the VTS module `VtsHalAudioCoreTargetTest` sends the sequences of commands and checks each reply.
:::

### A client of 200 lines {#sec-audio-halplay}

The example `33-audio-hal` plays a sound without `audioserver`. It opens a stream like AudioFlinger does (steps 1 to 3), then maps the three queues with its own implementation of the FMQ. The synchronized queue is simple: two counters of bytes that never decrease, a ring, and a futex word whose bits mean "not full" and "not empty".

```{.cpp include="33-audio-hal/fmq.h" snippet="fmq"}
```

Everything else is a loop:

```{.cpp include="33-audio-hal/halplay.cpp" snippet="play"}
```

The output shows the states, and a latency of 85 ms that explains the measures of the previous section: this HAL works with periods of 4096 frames.

```
"primary output" to "Speaker": 4 bytes per frame, queue of 16384 bytes, bursts of 2048 frames
getStatus          status 0, state STANDBY       0 frames heard, latency 0 ms
start              status 0, state IDLE          0 frames heard, latency 0 ms
burst              status 0, state ACTIVE        0 frames heard, latency 85 ms
burst              status 0, state ACTIVE    18432 frames heard, latency 85 ms
drain              status 0, state DRAINING  22528 frames heard, latency 0 ms
getStatus          status 0, state IDLE      22528 frames heard, latency 0 ms
standby            status 0, state STANDBY   22528 frames heard, latency 0 ms
```

While another program plays through `audioserver`, the answer to `start` is the status -22 (`EINVAL`), and the stream stays in the state ERROR: this HAL opens its PCM device only once. A client that waits for IDLE without a limit then waits for ever, as our first version did.

With `-l`, it prints the ports and the routes, in other words the audio hardware as the framework sees it. This is a good first test for a new HAL.

## Effects, spatial audio, and sound dose {#sec-audio-effects}

An [effect]{.idx key="audio effects"} is an object of the effect HAL, created by `IFactory` from an identifier (UUID), and attached to an *audio session*: a number that groups the tracks of a player, or 0 for the whole output. AudioFlinger inserts the effects of a session in the mixer thread, as an *effect chain*. Each effect has its own thread in the HAL and exchanges float samples through message queues; its states are INIT, IDLE, PROCESSING, and DRAINING (`effect/state.gv` in the interface). The file `/vendor/etc/audio_effects_config.xml` lists the libraries and the effects that are applied by default to a stream or to a source, such as echo cancellation on `voice_communication`.

The [spatializer]{.idx key="audio effects!spatializer"} turns a multichannel mix into two channels that give the impression of sources placed around the listener. It is a normal effect with a special place: a `SpatializerThread` keeps the channels separate until the effect. Head tracking adds a sensor in the headset; `libheadtracking` predicts the pose of the head to compensate the delay of the radio link [@audio-spatial-doc]. The device has no such effect, and says so in `dumpsys audio`: `STATE_NOT_SUPPORTED due to effect not expected`.

*Sound dose* measures the exposure of the ears over seven days, for products with a headphone output that must follow the standards on hearing safety. The computation is done by the HAL (`ISoundDose`) or by AudioFlinger (`services/audioflinger/sounddose`), and `AudioService` shows the warnings.

## AudioService: focus, volumes, and the hardening of Android 17 {#sec-audio-service}

[Audio focus]{.idx key="audio focus"} is a convention between applications: the one that wants to play asks for the focus, and the one that loses it pauses or lowers its volume. `MediaFocusControl` keeps a stack of requesters, visible in `dumpsys audio`. The framework does part of the work itself: it lowers ("ducks") or fades out the players of the application that loses the focus, without its help.

Android 17 stops trusting the convention for applications in the background [@audio-bg-doc]. Three kinds of calls are concerned: playback, requests for focus, and changes of volume. The check uses two *app operations*, `CONTROL_AUDIO` and `CONTROL_AUDIO_PARTIAL`: they are allowed when the application is visible or has a suitable foreground service. The decision for playback is in AudioFlinger (`getHardeningDecision()` in `Tracks.cpp`):

| Case | Enforcement for playback |
|---|---|
| System usages, holders of `MODIFY_AUDIO_ROUTING` or `MODIFY_PHONE_STATE` | none |
| Application that targets API level 36 or lower | none |
| Usage alarm, with the permission for exact alarms | partial |
| Holder of `BLUETOOTH_CONNECT` | partial |
| Any other application that targets level 37 | full |

: The playback restrictions of Android 17 {#tbl-audio-hardening}

*Partial* asks for a visible activity or a foreground service, of any type except `shortService`. *Full* also asks that this service has the *while-in-use* capability, which it gets when it is started by the user or while the application is visible. For volume and focus, `HardeningEnforcer` in `system_server` applies the partial level to all applications, and the full level to those that target level 37. The documentation announces the partial level for the playback of all applications too; the code of this build exempts the older targets, as the table shows. A refused playback is not an error: the track runs and is muted. The trace is in the log and in the dump, with the word `AudioHardening`.

::: tip
This concerns embedded products. A service of your own that plays an alarm sound at boot, without any window, may become silent after an update of its target level. Give it the right usage and a foreground service, or make it a privileged application with `MODIFY_AUDIO_ROUTING`. To test: `adb shell cmd audio set-enable-hardening enable` applies the full level to everybody, `throw` makes the calls fail loudly, `disable` removes the check.
:::

## Audio on a board {#sec-audio-board}

The order of work for a board with a codec that ALSA supports:

1. **The kernel.** The card must appear in `/proc/asound/cards` and its nodes in `/dev/snd`, with the owner `system` and the group `audio` (`system/core/rootdir/ueventd.rc`). A Generic Kernel Image contains the core of ALSA and ASoC; the codec and the machine driver are vendor modules.
2. **The hardware alone.** The tools of [tinyalsa]{.idx key="tinyalsa"} are in the `userdebug` image, and need no framework. `tinypcminfo` shows the limits of the driver, `tinymix` reads and sets the controls of the codec, `tinyplay` plays a WAV file:

    ```
    # tinypcminfo -D 0 -d 0
    PCM out:
     Format Name:	S8, S16_LE, S24_LE, S32_LE
            Rate:	min=5512Hz	max=192000Hz
        Channels:	min=1		max=2
     Period size:	min=7		max=122880
    Period count:	min=2		max=16
    # tinymix -D 0
    Mixer name: 'VirtIO SoundCard'
    # tinyplay /data/local/tmp/t.wav -D 0 -d 0 -p 1024 -n 4
    Playing sample: 2 ch, 48000 hz, 16 bit 192000 bytes
    ```

    Continue only when the sound is good, and write down the list of controls that make the path from the converter to the loudspeaker.
3. **The HAL.** The example of AOSP (`hardware/interfaces/audio/aidl/default`) is a usable start: its primary module drives the ALSA card 0, device 0, through tinyalsa (`primary/StreamPrimary.cpp`), and looks for controls with standard names (`Master Playback Volume`, `PCM Playback Volume`, `Capture Switch`: `alsa/Mixer.cpp`). It has no notion of codec paths: a real product applies a set of controls in `setAudioPatch()`, usually written in an XML file and loaded with the library `audio_route` (`system/media/audio_route`).
4. **The configuration.** Declare only what exists: ports, formats, routes. Attach the devices that are soldered (`attachedDevices`); the others arrive by events: jack detection, USB, Bluetooth.
5. **The declarations.** The feature `android.hardware.audio.output`; the fragments of the VINTF manifest; the SELinux domain of the HAL with access to `audio_device`; the realtime rights of the HAL (`rlimit rtprio`, capability `SYS_NICE` in its `.rc` file).
6. **The latency.** Choose the period (2 to 5 ms if the DMA allows it), check that the fast mixer appears, then add an MMAP port.
7. **The tests.** `VtsHalAudioCoreTargetTest`, `VtsHalAudioEffectTargetTest`, then the audio modules of the CTS and its verifier application ([chapter 64](#ch-testing)).

A USB sound card only needs the USB module in the configuration (`usb_audio_policy_configuration.xml`): `UsbAlsaManager` in `system_server` detects the card, and the module opens it. Bluetooth has its own module, which passes the samples to the Bluetooth stack ([chapter 44](#ch-connectivity)).

| Symptom | Where to look |
|---|---|
| No sound, no error | `dumpsys media.audio_flinger`: is the thread out of standby, does "Total writes" grow, what is "Signal power history" |
| Sound on the wrong device | `dumpsys media.audio_policy`: selected device of the strategy, routes |
| Clicks | underruns of the track, real-time priority of the threads, `Delayed writes` |
| Late sound | fast mixer, granted AAudio path, frame count of the HAL |
| `audioserver` restarts | `TimeCheck` abort: a call to the HAL took too long; read the tombstone |
| Too quiet | volume index, curve, codec control, in this order |

: Reading the symptoms {#tbl-audio-symptoms}

"Signal power history" is precious: AudioFlinger measures the energy of what it gives to the HAL. If the values are finite and the loudspeaker is silent, the problem is in the HAL, the codec, or the amplifier.

::: exercises
1. Run `tone -m none -t 20` in one terminal and `dumpsys media.audio_flinger` in another. Find the track, its usage, its session, and the user of the client. What does the thread do three seconds after the end?
2. With `-b 1`, `-b 2`, `-b 4`, and `-b 8`, draw the latency as a function of the buffer. Then load the processors of the device (`for i in 1 2 3 4 5 6; do yes > /dev/null & done`) and compare the underruns with and without the option `-c`. Kill the loads afterwards.
3. Which output port would a stream with the format MP3 and the flag `COMPRESS_OFFLOAD` use on this device? Which thread class? Find the answer in the dump of the policy.
4. Modify `halplay` so that it pauses for 200 ms in the middle of the sound. Which commands does the state machine ask for, and what happens to the counter of frames?
5. In `halplay`, remove the call to `wait()` in `readBlocking()`. The program still works. What is the difference, and how do you measure it?
6. A product has one loudspeaker and an alarm that must be heard even if a video plays at full volume. Compare three solutions: the usage of the stream, a volume group of its own, and an output of its own in the HAL.
7. Why does `AudioService` keep the volumes, and not `AudioPolicyService`?
:::

## Going further {#sec-audio-further}

The design documents in the sources are recent and precise: the overview of the audio policy named above, and `AudioDeviceManagementDesign.md` in the directory of `AudioService`. The porting pages of the documentation cover the HAL [@audio-hal-doc] and the policy file [@audio-policy-doc]. The library Oboe, on top of AAudio, contains the reference test program for latency (OboeTester). Playback of files and codecs continue in [chapter 42](#ch-media).
