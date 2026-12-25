/*
 * sensors.c - list the sensors of the device, and read one with the NDK.
 *
 *   sensors                        list the sensors
 *   sensors -t TYPE [-r HZ] [-l MS] [-n EVENTS] [-v]
 *                                  read the default sensor of this type (1 accelerometer,
 *                                  4 gyroscope, 5 light, 6 pressure, 11 rotation vector...)
 *     -r HZ      wanted number of events per second (default: 50)
 *     -l MS      accept that the events are delivered in groups, MS milliseconds late at most
 *     -n EVENTS  stop after this number of events (default: 50)
 *     -v         print each event
 *
 * The program needs no Java and no permission below 200 Hz.
 */
#include <android/looper.h>
#include <android/sensor.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

/* Time since the boot, sleep included: the clock of the timestamps of the events. */
static int64_t now_ns(void) {
    struct timespec t;
    clock_gettime(CLOCK_BOOTTIME, &t);
    return t.tv_sec * 1000000000LL + t.tv_nsec;
}

/* The name of a reporting mode: how the sensor decides to send an event. */
static const char *mode_name(int mode) {
    static const char *const names[] = {"continuous", "on-change", "one-shot", "special"};
    return mode >= 0 && mode < 4 ? names[mode] : "?";
}

/* Print one line per sensor. */
static int list(ASensorManager *manager) {
    ASensorList sensors;
    int count = ASensorManager_getSensorList(manager, &sensors);
    printf("TYPE MODE        MAX-HZ FIFO WAKE DIRECT NAME\n");
    for (int i = 0; i < count; i++) {
        const ASensor *s = sensors[i];
        int min_delay = ASensor_getMinDelay(s); /* microseconds; 0: not continuous */
        char rate[16] = "-";
        if (min_delay > 0) snprintf(rate, sizeof(rate), "%d", 1000000 / min_delay);
        printf("%4d %-11s %6s %4d %-4s %6d %s\n", ASensor_getType(s),
               mode_name(ASensor_getReportingMode(s)), rate, ASensor_getFifoMaxEventCount(s),
               ASensor_isWakeUpSensor(s) ? "yes" : "no",
               ASensor_getHighestDirectReportRateLevel(s), ASensor_getName(s));
    }
    printf("%d sensors\n", count);
    return count > 0 ? 0 : 1;
}

/* What the program measures while it reads. */
struct stats {
    int events, wakeups;       /* events received, times that poll() returned */
    int64_t first, last;       /* timestamps of the sensor */
    int64_t delay, max_delay;  /* between the timestamp and the delivery */
};

/* Count an event, and print it if asked. */
static void take(struct stats *st, const ASensorEvent *e, int verbose) {
    int64_t delay = now_ns() - e->timestamp;
    if (verbose)
        printf("%+8.1f ms  %8.3f %8.3f %8.3f\n",
               st->events ? (e->timestamp - st->last) / 1e6 : 0.0, e->data[0], e->data[1],
               e->data[2]);
    if (!st->events) st->first = e->timestamp;
    st->last = e->timestamp;
    st->delay += delay;
    if (delay > st->max_delay) st->max_delay = delay;
    st->events++;
}

/* Enable the sensor, read the events, disable it, and print the statistics. */
/* [snippet:read] */
static int read_sensor(ASensorManager *manager, int type, int hz, int latency_ms, int wanted,
                       int verbose) {
    const ASensor *sensor = ASensorManager_getDefaultSensor(manager, type);
    if (!sensor) return fprintf(stderr, "sensors: no sensor of type %d\n", type), 1;

    ALooper *looper = ALooper_prepare(ALOOPER_PREPARE_ALLOW_NON_CALLBACKS);
    ASensorEventQueue *queue = ASensorManager_createEventQueue(manager, looper, 1, NULL, NULL);
    int err = ASensorEventQueue_registerSensor(queue, sensor, 1000000 / hz, latency_ms * 1000);
    if (err) return fprintf(stderr, "sensors: register: %s\n", strerror(-err)), 1;

    struct stats st = {0};
    while (st.events < wanted) {
        if (ALooper_pollOnce(3000, NULL, NULL, NULL) != 1) break; /* nothing for 3 s */
        ASensorEvent events[64];
        ssize_t n;
        st.wakeups++;
        while ((n = ASensorEventQueue_getEvents(queue, events, 64)) > 0)
            for (ssize_t i = 0; i < n; i++)
                if (events[i].type == type) take(&st, &events[i], verbose);
    }
    ASensorEventQueue_disableSensor(queue, sensor);
    ASensorManager_destroyEventQueue(manager, queue);
    /* [/snippet] */

    if (!st.events) return fprintf(stderr, "sensors: no event in 3 s\n"), 1;
    printf("%s: %d events, %d wakeups", ASensor_getName(sensor), st.events, st.wakeups);
    if (st.events > 1)
        printf(", period %.1f ms", (st.last - st.first) / 1e6 / (st.events - 1));
    printf(", delay %.1f ms (max %.1f)\n", st.delay / 1e6 / st.events, st.max_delay / 1e6);
    return 0;
}

/* Read the options. */
int main(int argc, char **argv) {
    int opt, type = 0, hz = 50, latency_ms = 0, events = 50, verbose = 0;
    while ((opt = getopt(argc, argv, "t:r:l:n:v")) != -1) {
        switch (opt) {
        case 't': type = atoi(optarg); break;
        case 'r': hz = atoi(optarg); break;
        case 'l': latency_ms = atoi(optarg); break;
        case 'n': events = atoi(optarg); break;
        case 'v': verbose = 1; break;
        default: return fprintf(stderr, "usage: %s [-t TYPE [-r HZ] [-l MS] [-n EVENTS] [-v]]\n",
                                argv[0]), 2;
        }
    }
    if (hz < 1) hz = 1;
    ASensorManager *manager = ASensorManager_getInstanceForPackage("com.android.shell");
    if (!manager) return fprintf(stderr, "sensors: no sensor service\n"), 1;
    return type ? read_sensor(manager, type, hz, latency_ms, events, verbose) : list(manager);
}
