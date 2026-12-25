# 33-aaudio-tone: which audio path did I get, and how late is it?

`tone.c` asks AAudio for a stream, prints what the audio server granted (data path, sharing
mode, burst, buffer), plays a sine wave, and computes the output latency from the timestamps
of the stream. No microphone is needed.

    make
    make check                      # on the device of ../cuttlefish/cvd.sh
    ../cuttlefish/cvd.sh adb shell /data/local/tmp/tone -m low -b 2

| Option | Meaning |
|---|---|
| `-m none\|low\|saving` | performance mode that is asked for (default: low) |
| `-s shared\|exclusive` | sharing mode that is asked for (default: shared) |
| `-b N` | size of the buffer in bursts |
| `-c` | data callback instead of blocking writes |
| `-t`, `-f`, `-v` | seconds, hertz, volume in percent |

Expected result on Cuttlefish: `-m low` gives an MMAP stream with bursts of 2.5 ms, `-m none`
gives a track of AudioFlinger with a buffer of more than 100 ms. The audio device of
Cuttlefish is virtual: the values measure the software path, not a loudspeaker. The size of the
burst and the latency of a real product depend on its audio HAL.

The line `impossible` means that the latency is smaller than the content of the buffer. On the
virtual device with a busy host, this happened in 16 of 60 runs: the result was too small by 10, 20 or
30 ms. 10 ms is the size of the buffer of the device (480 frames in `dumpsys media.aaudio`), so its
position was probably wrong by whole turns. Ignore the value and measure again.
