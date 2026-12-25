/*
 * burst.c - list the cameras, then prove the request model of the camera HAL with the NDK.
 *
 * The program sends a burst of requests whose exposure time changes at each frame, and prints
 * what comes back: the start of each exposure, the result metadata, and the mean brightness of
 * the picture. The settings travel with the request, so each picture shows its own exposure,
 * although several requests are in the pipeline at the same time.
 *
 * Usage: burst [-c CAMERA] [-n FRAMES] [-s WIDTHxHEIGHT] [-j FILE.jpg] [-l]
 *        -l only lists the cameras, -j also takes a JPEG picture
 */
#include <camera/NdkCameraCaptureSession.h>
#include <camera/NdkCameraDevice.h>
#include <camera/NdkCameraManager.h>
#include <dlfcn.h>
#include <media/NdkImageReader.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

enum { MAX_FRAMES = 32, BUFFERS = 6 };

/* What is known of each frame of the burst; the index is the position in the burst. */
static struct frame {
    int64_t exposure, start_ns, result_ns, image_ns, sensor_ns, got_exposure;
    double brightness;
    int sensitivity, done;
} frames[MAX_FRAMES];

static int count = 8, first_number = -1, images, results, failures;
static size_t jpeg_size;
static const char *jpeg_file;
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t changed = PTHREAD_COND_INITIALIZER;

/* Nanoseconds of the monotonic clock. */
static int64_t now(void)
{
    struct timespec t;

    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1000000000LL + t.tv_nsec;
}

/* Stop with a message when a call of the camera library fails. */
static void check(int status, const char *what)
{
    if (status == 0)
        return;
    fprintf(stderr, "burst: %s: error %d\n", what, status);
    exit(1);
}

/* Start the Binder threads: the camera service calls this process for every event. */
static void start_binder_threads(void)
{
    void (*start)(void) = (void (*)(void))
        dlsym(dlopen("libbinder_ndk.so", RTLD_NOW), "ABinderProcess_startThreadPool");

    if (start)
        start();
}

/* The first integer of a characteristic, or -1. */
static int first(const ACameraMetadata *m, uint32_t tag)
{
    ACameraMetadata_const_entry e;

    if (ACameraMetadata_getConstEntry(m, tag, &e) != ACAMERA_OK || !e.count)
        return -1;
    return e.type == ACAMERA_TYPE_BYTE ? e.data.u8[0] : e.data.i32[0];
}

/* Print one line for each camera. */
static void list(ACameraManager *manager)
{
    static const char *facing[] = { "front", "back", "external" };
    static const char *level[] = { "LIMITED", "FULL", "LEGACY", "LEVEL_3", "EXTERNAL" };
    ACameraIdList *ids;

    check(ACameraManager_getCameraIdList(manager, &ids), "getCameraIdList");
    for (int i = 0; i < ids->numCameras; i++) {
        ACameraMetadata *m;
        ACameraMetadata_const_entry e;
        int f, l;

        check(ACameraManager_getCameraCharacteristics(manager, ids->cameraIds[i], &m), "characteristics");
        f = first(m, ACAMERA_LENS_FACING);
        l = first(m, ACAMERA_INFO_SUPPORTED_HARDWARE_LEVEL);
        ACameraMetadata_getConstEntry(m, ACAMERA_SENSOR_INFO_PIXEL_ARRAY_SIZE, &e);
        printf("camera %s  %-8s %-8s sensor %dx%d, rotated by %d, pipeline of %d frames\n",
               ids->cameraIds[i], f >= 0 && f < 3 ? facing[f] : "?", l >= 0 && l < 5 ? level[l] : "?",
               e.data.i32[0], e.data.i32[1], first(m, ACAMERA_SENSOR_ORIENTATION),
               first(m, ACAMERA_REQUEST_PIPELINE_MAX_DEPTH));
        ACameraMetadata_free(m);
    }
    ACameraManager_deleteCameraIdList(ids);
}

/* Callback of the image reader: a buffer of the YUV stream is full. Measure its brightness. */
static void on_image(void *context, AImageReader *reader)
{
    AImage *image;
    uint8_t *data;
    int size, width, height, stride;
    int64_t sum = 0, stamp;

    (void)context;
    if (AImageReader_acquireNextImage(reader, &image) != AMEDIA_OK)
        return;
    AImage_getWidth(image, &width);
    AImage_getHeight(image, &height);
    AImage_getPlaneRowStride(image, 0, &stride);
    AImage_getPlaneData(image, 0, &data, &size);
    AImage_getTimestamp(image, &stamp);
    for (int y = 0; y < height; y += 4)
        for (int x = 0; x < width; x += 4)
            sum += data[y * stride + x];
    pthread_mutex_lock(&lock);
    if (images < count) {
        frames[images].brightness = (double)sum / ((height + 3) / 4) / ((width + 3) / 4);
        frames[images].image_ns = now();
    }
    images++;
    pthread_cond_signal(&changed);
    pthread_mutex_unlock(&lock);
    AImage_delete(image);
}

/* Callback of the JPEG reader: write the picture in the file. */
static void on_jpeg(void *context, AImageReader *reader)
{
    AImage *image;
    uint8_t *data;
    int size;
    FILE *f = fopen(jpeg_file, "wb");

    (void)context;
    if (AImageReader_acquireNextImage(reader, &image) == AMEDIA_OK) {
        AImage_getPlaneData(image, 0, &data, &size);
        if (f)
            fwrite(data, 1, size, f);
        AImage_delete(image);
        pthread_mutex_lock(&lock);
        jpeg_size = size;
        pthread_cond_signal(&changed);
        pthread_mutex_unlock(&lock);
    }
    if (f)
        fclose(f);
}

/* [snippet:callbacks] */
/* The exposure of a frame begins: the "shutter" notification of the HAL. */
static void on_start(void *context, ACameraCaptureSession *session, const ACaptureRequest *request,
                     int64_t timestamp)
{
    int i = 0;

    (void)context; (void)session; (void)request;
    pthread_mutex_lock(&lock);
    while (i < count && frames[i].start_ns)
        i++;
    if (i < count) {
        frames[i].start_ns = now();
        frames[i].sensor_ns = timestamp;
    }
    pthread_mutex_unlock(&lock);
}

/* The metadata of a frame are complete: read the exposure that the sensor really used. */
static void on_result(void *context, ACameraCaptureSession *session, ACaptureRequest *request,
                      const ACameraMetadata *result)
{
    ACameraMetadata_const_entry e;

    (void)context; (void)session; (void)request;
    pthread_mutex_lock(&lock);
    if (results < count) {
        struct frame *f = &frames[results];
        if (ACameraMetadata_getConstEntry(result, ACAMERA_SENSOR_EXPOSURE_TIME, &e) == ACAMERA_OK)
            f->got_exposure = e.data.i64[0];
        f->result_ns = now();
        f->done = 1;
    }
    results++;
    pthread_cond_signal(&changed);
    pthread_mutex_unlock(&lock);
}
/* [/snippet] */

/* A request was lost: count it, or the program would wait forever. */
static void on_failure(void *context, ACameraCaptureSession *session, ACaptureRequest *request,
                       ACameraCaptureFailure *failure)
{
    (void)context; (void)session; (void)request; (void)failure;
    pthread_mutex_lock(&lock);
    failures++;
    pthread_cond_signal(&changed);
    pthread_mutex_unlock(&lock);
}

/* Another client took the camera: this program does nothing. */
static void on_disconnect(void *context, ACameraDevice *device) { (void)context; (void)device; }
/* The device reports a fatal error: stop. */
static void on_error(void *context, ACameraDevice *device, int error)
{
    (void)context; (void)device;
    fprintf(stderr, "burst: error %d of the camera\n", error);
    exit(1);
}
/* The session changed its state: not used. */
static void on_session(void *context, ACameraCaptureSession *session) { (void)context; (void)session; }

/* Create an image reader; its window will be one output stream of the camera. */
static AImageReader *reader(int width, int height, int format, AImageReader_ImageCallback callback,
                            ANativeWindow **window)
{
    AImageReader *r;
    AImageReader_ImageListener listener = { NULL, callback };

    check(AImageReader_new(width, height, format, BUFFERS, &r), "AImageReader_new");
    AImageReader_setImageListener(r, &listener);
    AImageReader_getWindow(r, window);
    return r;
}

/* Wait until a condition on the counters is true, at most 15 seconds. */
static void wait_for(int want_images, int want_jpeg)
{
    struct timespec limit;

    clock_gettime(CLOCK_REALTIME, &limit);
    limit.tv_sec += 15;
    pthread_mutex_lock(&lock);
    while ((images < want_images || results < want_images || (want_jpeg && !jpeg_size)) && !failures)
        if (pthread_cond_timedwait(&changed, &lock, &limit))
            break;
    pthread_mutex_unlock(&lock);
}

int main(int argc, char **argv)
{
    const char *id = "0";
    int width = 640, height = 480, only_list = 0, opt;
    ACameraManager *manager = ACameraManager_create();
    ACameraDevice *device;
    ACameraDevice_StateCallbacks device_callbacks = { NULL, on_disconnect, on_error };
    ACameraCaptureSession_stateCallbacks session_callbacks = { NULL, on_session, on_session, on_session };
    ACameraCaptureSession_captureCallbacks capture = { .onCaptureStarted = on_start,
        .onCaptureCompleted = on_result, .onCaptureFailed = on_failure };
    ACaptureSessionOutputContainer *outputs;
    ACaptureSessionOutput *output, *jpeg_output;
    ACameraCaptureSession *session;
    ACaptureRequest *request[MAX_FRAMES], *still;
    ACameraOutputTarget *target, *jpeg_target;
    ANativeWindow *window, *jpeg_window;
    AImageReader *yuv, *jpeg = NULL;
    int64_t begin;

    while ((opt = getopt(argc, argv, "c:n:s:j:l")) != -1) {
        switch (opt) {
        case 'c': id = optarg; break;
        case 'n': count = atoi(optarg) < MAX_FRAMES ? atoi(optarg) : MAX_FRAMES; break;
        case 's': sscanf(optarg, "%dx%d", &width, &height); break;
        case 'j': jpeg_file = optarg; break;
        case 'l': only_list = 1; break;
        default: return 2;
        }
    }
    start_binder_threads();
    list(manager);
    if (only_list)
        return 0;

    /* [snippet:session] */
    check(ACameraManager_openCamera(manager, id, &device_callbacks, &device), "openCamera");
    yuv = reader(width, height, AIMAGE_FORMAT_YUV_420_888, on_image, &window);
    ACaptureSessionOutputContainer_create(&outputs);
    ACaptureSessionOutput_create(window, &output);
    ACaptureSessionOutputContainer_add(outputs, output);
    if (jpeg_file) {
        jpeg = reader(width, height, AIMAGE_FORMAT_JPEG, on_jpeg, &jpeg_window);
        ACaptureSessionOutput_create(jpeg_window, &jpeg_output);
        ACaptureSessionOutputContainer_add(outputs, jpeg_output);
    }
    check(ACameraDevice_createCaptureSession(device, outputs, &session_callbacks, &session),
          "session");
    ACameraOutputTarget_create(window, &target);

    for (int i = 0; i < count; i++) {
        uint8_t off = ACAMERA_CONTROL_AE_MODE_OFF;
        int32_t sensitivity = 100;

        frames[i].exposure = 1000000LL << (i % 5);         /* 1, 2, 4, 8, 16 ms, again */
        check(ACameraDevice_createCaptureRequest(device, TEMPLATE_PREVIEW, &request[i]),
              "request");
        ACaptureRequest_addTarget(request[i], target);
        ACaptureRequest_setEntry_u8(request[i], ACAMERA_CONTROL_AE_MODE, 1, &off);
        ACaptureRequest_setEntry_i64(request[i], ACAMERA_SENSOR_EXPOSURE_TIME, 1,
                                     &frames[i].exposure);
        ACaptureRequest_setEntry_i32(request[i], ACAMERA_SENSOR_SENSITIVITY, 1, &sensitivity);
    }
    begin = now();
    check(ACameraCaptureSession_capture(session, &capture, count, request, &first_number),
          "capture");
    /* [/snippet] */
    wait_for(count, 0);

    printf("%5s %9s %9s %10s %9s %9s %9s\n", "frame", "asked ms", "used ms", "brightness",
           "start ms", "result ms", "image ms");
    for (int i = 0; i < count; i++) {
        struct frame *f = &frames[i];
        printf("%5d %9.1f %9.1f %10.1f %9.1f %9.1f %9.1f\n", i, f->exposure / 1e6, f->got_exposure / 1e6,
               f->brightness, (f->start_ns - begin) / 1e6, (f->result_ns - begin) / 1e6,
               (f->image_ns - begin) / 1e6);
    }
    printf("%d images, %d results, %d failures\n", images, results, failures);

    if (jpeg_file) {
        check(ACameraDevice_createCaptureRequest(device, TEMPLATE_STILL_CAPTURE, &still), "still");
        ACameraOutputTarget_create(jpeg_window, &jpeg_target);
        ACaptureRequest_addTarget(still, jpeg_target);
        check(ACameraCaptureSession_capture(session, NULL, 1, &still, NULL), "JPEG capture");
        wait_for(0, 1);
        printf("%s: %zu bytes\n", jpeg_file, jpeg_size);
        ACaptureRequest_free(still);
    }
    ACameraCaptureSession_close(session);
    ACameraDevice_close(device);
    AImageReader_delete(yuv);
    if (jpeg)
        AImageReader_delete(jpeg);
    ACameraManager_delete(manager);
    return failures > 0;
}
