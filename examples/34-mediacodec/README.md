# 34-mediacodec: encode, multiplex, extract, decode

`clip.c` draws a video, encodes it with `AMediaCodec`, writes an MP4 file with `AMediaMuxer`,
reads it with `AMediaExtractor`, decodes it, and compares the pixels with the originals.

    make check
    ../cuttlefish/cvd.sh adb shell /data/local/tmp/clip -m video/hevc -s 1280x720 /data/local/tmp/a.mp4

| Option | Meaning |
|---|---|
| `-m MIME` | `video/avc` (default), `video/hevc`, `video/av01` |
| `-e NAME`, `-d NAME` | encoder and decoder by name, for example `c2.android.av1.decoder` |
| `-s WxH`, `-n N`, `-b RATE` | size, number of frames, bits per second |

Expected result: the names of the components that Android chose, and a quality of more than
35 dB. On Cuttlefish all the codecs are software; the rates only compare them with each other.
