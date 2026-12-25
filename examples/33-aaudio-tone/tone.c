/*
 * tone.c - play a tone with AAudio and measure the latency of the path that was obtained.
 *
 * The program asks for a kind of stream (performance mode, sharing mode), prints what the
 * audio server really gave, writes a sine wave, and compares two clocks: the number of the
 * frame that it writes, and the frame that is at the output of the device at a known time
 * (AAudioStream_getTimestamp). The difference is the output latency, without any microphone.
 *
 * Usage: tone [-m none|low|saving] [-s shared|exclusive] [-b BURSTS] [-t SECONDS]
 *             [-f HERTZ] [-v PERCENT] [-c]
 *   -b  size of the buffer in bursts (default: what the stream proposes)
 *   -c  let AAudio call the program (data callback) instead of blocking writes
 */
#include <aaudio/AAudio.h>
#include <dlfcn.h>
#include <math.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#define NANOS 1000000000LL

/* The generator, and the statistics that it collects while it plays. */
struct tone {
    AAudioStream *stream;
    double phase, step;         /* radians, radians per frame */
    float volume;
    int channels, rate;
    int64_t left;               /* frames still to produce */
    double min, max, sum;       /* latency in ms */
    int samples;
    _Atomic int done;
};

/* Return the time of CLOCK_MONOTONIC in nanoseconds. */
static int64_t now_ns(void)
{
    struct timespec t;

    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * NANOS + t.tv_nsec;
}

/* Fill a buffer with interleaved float samples of the sine wave. */
static void fill(struct tone *t, float *out, int frames)
{
    for (int i = 0; i < frames; i++) {
        float value = t->volume * (float)sin(t->phase);

        t->phase = fmod(t->phase + t->step, 2 * M_PI);
        for (int c = 0; c < t->channels; c++)
            *out++ = value;
    }
}

/* [snippet:latency] */
/* Latency of the next frame that will be written: when will it be heard, minus now. */
static void measure(struct tone *t)
{
    int64_t frame, time;
    double ms;

    /* "frame" left the device at "time": known for a stream that has been running a while */
    if (AAudioStream_getTimestamp(t->stream, CLOCK_MONOTONIC, &frame, &time) != AAUDIO_OK
        || frame < t->rate / 20)    /* the first 50 ms are not representative */
        return;
    int64_t next = AAudioStream_getFramesWritten(t->stream);
    int64_t heard = time + (next - frame) * NANOS / t->rate;

    ms = (heard - now_ns()) / 1e6;
    if (t->samples == 0 || ms < t->min)
        t->min = ms;
    if (t->samples == 0 || ms > t->max)
        t->max = ms;
    t->sum += ms;
    t->samples++;
}
/* [/snippet] */

/* Data callback: called by a thread of AAudio each time that it needs frames. */
static aaudio_data_callback_result_t on_data(AAudioStream *stream, void *arg, void *data,
                                             int32_t frames)
{
    struct tone *t = arg;

    (void)stream;
    measure(t);
    fill(t, data, frames);
    t->left -= frames;
    if (t->left > 0)
        return AAUDIO_CALLBACK_RESULT_CONTINUE;
    t->done = 1;
    return AAUDIO_CALLBACK_RESULT_STOP;
}

/* The name of the data path. The function appeared in API level 36: look for it at run time. */
static const char *path_name(AAudioStream *stream)
{
    bool (*is_mmap)(AAudioStream *) = (bool (*)(AAudioStream *))
        dlsym(dlopen("libaaudio.so", RTLD_NOW), "AAudioStream_isMMapUsed");

    if (!is_mmap)
        return "unknown";
    return is_mmap(stream) ? "MMAP" : "AudioTrack (AudioFlinger)";
}

/* Stop if a call failed. */
static void check(aaudio_result_t result, const char *what)
{
    if (result >= 0)
        return;
    fprintf(stderr, "tone: %s: %s\n", what, AAudio_convertResultToText(result));
    exit(1);
}

int main(int argc, char **argv)
{
    static const char *const modes[] = { "none", "saving", "low" };     /* 10, 11, 12 */
    struct tone t = { .volume = 0.1f };
    aaudio_performance_mode_t mode = AAUDIO_PERFORMANCE_MODE_LOW_LATENCY;
    aaudio_sharing_mode_t sharing = AAUDIO_SHARING_MODE_SHARED;
    double seconds = 1, hertz = 440;
    int bursts = 0, callback = 0, opt;
    AAudioStreamBuilder *b;

    while ((opt = getopt(argc, argv, "m:s:b:t:f:v:c")) != -1) {
        switch (opt) {
        case 'm':
            for (int i = 0; i < 3; i++)
                if (!strcmp(optarg, modes[i]))
                    mode = AAUDIO_PERFORMANCE_MODE_NONE + i;
            break;
        case 's':
            sharing = *optarg == 'e' ? AAUDIO_SHARING_MODE_EXCLUSIVE
                                     : AAUDIO_SHARING_MODE_SHARED;
            break;
        case 'b': bursts = atoi(optarg); break;
        case 't': seconds = atof(optarg); break;
        case 'f': hertz = atof(optarg); break;
        case 'v': t.volume = (float)atof(optarg) / 100; break;
        case 'c': callback = 1; break;
        default: return 2;
        }
    }
    /* [snippet:open] */
    check(AAudio_createStreamBuilder(&b), "createStreamBuilder");
    AAudioStreamBuilder_setPerformanceMode(b, mode);        /* a wish */
    AAudioStreamBuilder_setSharingMode(b, sharing);         /* a wish */
    AAudioStreamBuilder_setFormat(b, AAUDIO_FORMAT_PCM_FLOAT);
    AAudioStreamBuilder_setUsage(b, AAUDIO_USAGE_MEDIA);    /* selects route and volume */
    if (callback)
        AAudioStreamBuilder_setDataCallback(b, on_data, &t);
    check(AAudioStreamBuilder_openStream(b, &t.stream), "openStream");
    /* [/snippet] */
    AAudioStreamBuilder_delete(b);

    t.rate = AAudioStream_getSampleRate(t.stream);
    t.channels = AAudioStream_getChannelCount(t.stream);
    t.step = 2 * M_PI * hertz / t.rate;
    t.left = (int64_t)(seconds * t.rate);
    int burst = AAudioStream_getFramesPerBurst(t.stream);

    if (bursts)
        check(AAudioStream_setBufferSizeInFrames(t.stream, bursts * burst), "setBufferSize");
    printf("path         %s\n", path_name(t.stream));
    printf("granted      performance %s, sharing %s\n",
           modes[AAudioStream_getPerformanceMode(t.stream) - AAUDIO_PERFORMANCE_MODE_NONE],
           AAudioStream_getSharingMode(t.stream) == AAUDIO_SHARING_MODE_EXCLUSIVE ? "exclusive"
                                                                                  : "shared");
    printf("format       %d Hz, %d channels\n", t.rate, t.channels);
    printf("burst        %d frames (%.1f ms)\n", burst, burst * 1000.0 / t.rate);
    printf("buffer       %d frames of %d\n", AAudioStream_getBufferSizeInFrames(t.stream),
           AAudioStream_getBufferCapacityInFrames(t.stream));

    check(AAudioStream_requestStart(t.stream), "requestStart");
    if (callback) {
        while (!t.done)
            usleep(20000);
    } else {
        float *data = calloc((size_t)burst * t.channels, sizeof(float));

        for (; t.left > 0; t.left -= burst) {
            fill(&t, data, burst);
            check(AAudioStream_write(t.stream, data, burst, NANOS), "write");
            measure(&t);
        }
        free(data);
    }
    check(AAudioStream_requestStop(t.stream), "requestStop");
    if (t.samples)
        printf("latency      %.1f ms (min %.1f, max %.1f, %d measures)\n",
               t.sum / t.samples, t.min, t.max, t.samples);
    /* The buffer is full after each write, less one burst at most: nothing can be faster. */
    int frames = AAudioStream_getBufferSizeInFrames(t.stream) - burst;
    if (t.samples && t.sum / t.samples < frames * 1000.0 / t.rate)
        printf("impossible   less than the content of the buffer: ignore this measure\n");
    printf("underruns    %d\n", AAudioStream_getXRunCount(t.stream));
    AAudioStream_close(t.stream);
    return 0;
}
