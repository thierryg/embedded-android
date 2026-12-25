/*
 * clip.c - encode, multiplex, extract, and decode a video with the NDK, and check the pixels.
 *
 * The program draws frames (a white bar that moves over a gradient), gives them to an encoder
 * (AMediaCodec), writes the result in an MP4 file (AMediaMuxer), reads this file back
 * (AMediaExtractor), decodes it, and compares each decoded frame with the original. It prints
 * the names of the codecs that Android chose, the rates, and the delay between the input of a
 * frame and its output.
 *
 * Usage: clip [-m MIME] [-e ENCODER] [-d DECODER] [-s WIDTHxHEIGHT] [-n FRAMES] [-b BITRATE] FILE
 */
#include <dlfcn.h>
#include <fcntl.h>
#include <math.h>
#include <media/NdkMediaCodec.h>
#include <media/NdkMediaExtractor.h>
#include <media/NdkMediaMuxer.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

enum { FPS = 30, YUV420_FLEXIBLE = 0x7f420888, MAX_FRAMES = 2000 };

static int width = 640, height = 360, frames = 60;
static double in_time[MAX_FRAMES], out_time[MAX_FRAMES];

/* Seconds of the monotonic clock. */
static double now(void)
{
    struct timespec t;

    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec + t.tv_nsec / 1e9;
}

/* Stop with a message when a call of the media library fails. */
static void check(media_status_t status, const char *what)
{
    if (status == AMEDIA_OK)
        return;
    fprintf(stderr, "clip: %s: error %d\n", what, status);
    exit(1);
}

/* [snippet:pool] */
/*
 * Start the Binder threads of the process. The codec returns its work with calls to this
 * process (IComponentListener). An application has these threads since its creation, a program
 * started by a shell has none, and would wait for its first frame forever.
 */
static void start_binder_threads(void)
{
    void (*start)(void) = (void (*)(void))
        dlsym(dlopen("libbinder_ndk.so", RTLD_NOW), "ABinderProcess_startThreadPool");

    if (start)
        start();
}
/* [/snippet] */

/* Value of the luminance of a pixel of a frame: a gradient, and a bar that moves. */
static uint8_t luma(int frame, int x, int y)
{
    int bar = frame * 4 % width;

    return x >= bar && x < bar + 16 ? 235 : (uint8_t)(32 + (x + y) * 128 / (width + height));
}

/*
 * Draw one frame. The luminance plane is always first, with lines of "stride" bytes. What
 * follows depends on the codec: planes U then V, V then U, or interleaved, with or without
 * padding. A gray picture (128 everywhere) avoids the question; a real program reads the
 * position of the planes in the "image-data" of the format, or uses a Surface.
 */
static void draw(uint8_t *data, size_t size, int stride, int frame)
{
    for (int y = 0; y < height; y++)
        for (int x = 0; x < width; x++)
            data[y * stride + x] = luma(frame, x, y);
    memset(data + stride * height, 128, size - (size_t)stride * height);
}

/* An integer of a format, or a default value. */
static int get(AMediaFormat *f, const char *key, int fallback)
{
    int32_t value;

    return AMediaFormat_getInt32(f, key, &value) ? value : fallback;
}

/* Print the name of the component, the rate, and the mean delay of a frame in the codec. */
static void report(const char *what, AMediaCodec *codec, int count, double start)
{
    char *name = NULL;
    double sum = 0;

    for (int i = 0; i < count; i++)
        sum += out_time[i] - in_time[i];
    AMediaCodec_getName(codec, &name);
    printf("%s  %-28s %d frames, %.0f frames/s, delay %.1f ms\n", what, name ? name : "?", count,
           count / (now() - start), sum / count * 1000);
    if (name)
        AMediaCodec_releaseName(codec, name);
}

/* Encode the frames to an MP4 file. */
static void encode(const char *mime, const char *name, int bitrate, int fd)
{
    AMediaFormat *f = AMediaFormat_new();
    AMediaCodec *codec = name ? AMediaCodec_createCodecByName(name) : AMediaCodec_createEncoderByType(mime);
    AMediaMuxer *muxer = AMediaMuxer_new(fd, AMEDIAMUXER_OUTPUT_FORMAT_MPEG_4);
    ssize_t track = -1;
    int sent = 0, got = 0, stride;
    double start = now();

    if (!codec || !muxer)
        check(AMEDIA_ERROR_UNKNOWN, "no encoder");
    AMediaFormat_setString(f, AMEDIAFORMAT_KEY_MIME, mime);
    AMediaFormat_setInt32(f, AMEDIAFORMAT_KEY_WIDTH, width);
    AMediaFormat_setInt32(f, AMEDIAFORMAT_KEY_HEIGHT, height);
    AMediaFormat_setInt32(f, AMEDIAFORMAT_KEY_COLOR_FORMAT, YUV420_FLEXIBLE);
    AMediaFormat_setInt32(f, AMEDIAFORMAT_KEY_BIT_RATE, bitrate);
    AMediaFormat_setInt32(f, AMEDIAFORMAT_KEY_FRAME_RATE, FPS);
    AMediaFormat_setInt32(f, AMEDIAFORMAT_KEY_I_FRAME_INTERVAL, 1);
    check(AMediaCodec_configure(codec, f, NULL, NULL, AMEDIACODEC_CONFIGURE_FLAG_ENCODE), "configure");
    AMediaFormat_delete(f);
    f = AMediaCodec_getInputFormat(codec);
    stride = get(f, AMEDIAFORMAT_KEY_STRIDE, width);
    AMediaFormat_delete(f);
    check(AMediaCodec_start(codec), "start");

    /* [snippet:loop] */
    for (int end = 0; !end;) {
        /* the client owns an input buffer between dequeue and queue */
        ssize_t i = sent <= frames ? AMediaCodec_dequeueInputBuffer(codec, 0) : -1;
        if (i >= 0) {
            size_t size = 0;
            uint8_t *data = AMediaCodec_getInputBuffer(codec, i, &size);
            if (sent < frames) {
                draw(data, size, stride, sent);
                in_time[sent] = now();
                AMediaCodec_queueInputBuffer(codec, i, 0, size, sent * 1000000LL / FPS, 0);
            } else {
                AMediaCodec_queueInputBuffer(codec, i, 0, 0, 0,
                                             AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM);
            }
            sent++;
        }
        /* and an output buffer between dequeue and release */
        AMediaCodecBufferInfo info;
        ssize_t o = AMediaCodec_dequeueOutputBuffer(codec, &info, 5000);
        if (o == AMEDIACODEC_INFO_OUTPUT_FORMAT_CHANGED) {
            f = AMediaCodec_getOutputFormat(codec);     /* contains the headers (csd-0, csd-1) */
            track = AMediaMuxer_addTrack(muxer, f);
            AMediaFormat_delete(f);
            check(AMediaMuxer_start(muxer), "muxer");
        } else if (o >= 0) {
            uint8_t *data = AMediaCodec_getOutputBuffer(codec, o, NULL);
            if (info.size && !(info.flags & AMEDIACODEC_BUFFER_FLAG_CODEC_CONFIG)) {
                out_time[got++] = now();
                AMediaMuxer_writeSampleData(muxer, track, data, &info);
            }
            end = info.flags & AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM;
            AMediaCodec_releaseOutputBuffer(codec, o, false);
        }
    }
    /* [/snippet] */
    report("encode", codec, got, start);
    AMediaCodec_stop(codec);
    AMediaCodec_delete(codec);
    AMediaMuxer_stop(muxer);
    AMediaMuxer_delete(muxer);
}

/* Peak signal to noise ratio of a decoded luminance plane, in dB. */
static double psnr(const uint8_t *data, int stride, int frame)
{
    double sum = 0;

    for (int y = 0; y < height; y++)
        for (int x = 0; x < width; x++) {
            int d = data[y * stride + x] - luma(frame, x, y);
            sum += d * d;
        }
    return sum == 0 ? 99 : 10 * log10(255.0 * 255.0 * width * height / sum);
}

/* Decode the file and compare its frames with the originals. */
static void decode(const char *name, int fd, off64_t size)
{
    AMediaExtractor *ex = AMediaExtractor_new();
    AMediaFormat *f;
    AMediaCodec *codec;
    const char *mime;
    int sent = 0, got = 0, stride = width, eos = 0;
    double start = now(), worst = 99;

    check(AMediaExtractor_setDataSourceFd(ex, fd, 0, size), "extractor");
    f = AMediaExtractor_getTrackFormat(ex, 0);
    AMediaFormat_getString(f, AMEDIAFORMAT_KEY_MIME, &mime);
    codec = name ? AMediaCodec_createCodecByName(name) : AMediaCodec_createDecoderByType(mime);
    if (!codec)
        check(AMEDIA_ERROR_UNKNOWN, "no decoder");
    check(AMediaCodec_configure(codec, f, NULL, NULL, 0), "configure the decoder");
    printf("file    %s\n", AMediaFormat_toString(f));
    AMediaFormat_delete(f);
    check(AMediaExtractor_selectTrack(ex, 0), "selectTrack");
    check(AMediaCodec_start(codec), "start the decoder");
    for (int end = 0; !end;) {
        ssize_t i = eos ? -1 : AMediaCodec_dequeueInputBuffer(codec, 0);
        if (i >= 0) {
            size_t room;
            uint8_t *data = AMediaCodec_getInputBuffer(codec, i, &room);
            ssize_t n = AMediaExtractor_readSampleData(ex, data, room);
            int64_t pts = AMediaExtractor_getSampleTime(ex);
            eos = n < 0;
            if (!eos && sent < MAX_FRAMES)
                in_time[sent++] = now();
            AMediaCodec_queueInputBuffer(codec, i, 0, eos ? 0 : (size_t)n, eos ? 0 : pts,
                                         eos ? AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM : 0);
            AMediaExtractor_advance(ex);
        }
        AMediaCodecBufferInfo info;
        ssize_t o = AMediaCodec_dequeueOutputBuffer(codec, &info, 5000);
        if (o == AMEDIACODEC_INFO_OUTPUT_FORMAT_CHANGED) {
            f = AMediaCodec_getOutputFormat(codec);
            stride = get(f, AMEDIAFORMAT_KEY_STRIDE, width);
            AMediaFormat_delete(f);
        } else if (o >= 0) {
            if (info.size && got < MAX_FRAMES) {
                double q = psnr(AMediaCodec_getOutputBuffer(codec, o, NULL), stride, got);
                worst = q < worst ? q : worst;
                out_time[got++] = now();
            }
            end = info.flags & AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM;
            AMediaCodec_releaseOutputBuffer(codec, o, false);
        }
    }
    report("decode", codec, got, start);
    printf("quality at least %.1f dB on %d frames of %d bytes\n", worst, got, width * height * 3 / 2);
    AMediaCodec_stop(codec);
    AMediaCodec_delete(codec);
    AMediaExtractor_delete(ex);
}

int main(int argc, char **argv)
{
    const char *mime = "video/avc", *encoder = NULL, *decoder = NULL;
    int bitrate = 1000000, opt, fd;
    off64_t size;

    while ((opt = getopt(argc, argv, "m:e:d:s:n:b:")) != -1) {
        switch (opt) {
        case 'm': mime = optarg; break;
        case 'e': encoder = optarg; break;
        case 'd': decoder = optarg; break;
        case 's': sscanf(optarg, "%dx%d", &width, &height); break;
        case 'n': frames = atoi(optarg) < MAX_FRAMES ? atoi(optarg) : MAX_FRAMES; break;
        case 'b': bitrate = atoi(optarg); break;
        default: return 2;
        }
    }
    if (optind >= argc) {
        fprintf(stderr, "usage: clip [options] FILE\n");
        return 2;
    }
    fd = open(argv[optind], O_RDWR | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) {
        perror(argv[optind]);
        return 1;
    }
    start_binder_threads();
    encode(mime, encoder, bitrate, fd);
    fflush(stdout);
    size = lseek64(fd, 0, SEEK_END);
    printf("mp4     %lld bytes, %.0f times smaller than the frames\n", (long long)size,
           width * height * 1.5 * frames / size);
    decode(decoder, fd, size);
    close(fd);
    return 0;
}
