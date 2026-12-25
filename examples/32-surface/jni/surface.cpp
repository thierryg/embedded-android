/*
 * surface.cpp - what BLASTBufferQueue and HWUI do for every window, by hand and with public API
 * only: three buffers, a transaction per frame, fences, and the frame timeline of Choreographer.
 *
 * Two layers under the SurfaceView: "opal-buffer" receives a new image at each vsync;
 * "opal-color" has no buffer, only a color, and is moved by the same transactions.
 */
#include <android/choreographer.h>
#include <android/hardware_buffer.h>
#include <android/log.h>
#include <android/looper.h>
#include <android/native_window_jni.h>
#include <android/surface_control.h>
#include <android/sync.h>
#include <jni.h>
#include <poll.h>
#include <unistd.h>

#include <algorithm>
#include <atomic>
#include <cstdint>
#include <mutex>
#include <thread>

#define LOG(...) __android_log_print(ANDROID_LOG_INFO, "OpalSurface", __VA_ARGS__)

static constexpr int kBuffers = 3, kWidth = 256, kHeight = 256;

/* One image. The display reads it from the transaction until its release fence is signaled. */
struct Buffer {
    AHardwareBuffer* hardware = nullptr;
    bool busy = false;     // given to SurfaceFlinger
    int releaseFence = -1; // signaled when the display has finished with it
};

/* The state of the example: one instance, used by the drawing thread and by the callbacks. */
struct Scene {
    ASurfaceControl *image = nullptr, *color = nullptr;
    Buffer buffers[kBuffers];
    int current = -1;  // the buffer on the screen, or about to be
    int frames = 0, wanted = 0, noBuffer = 0, completed = 0, latched = 0, presented = 0;
    int64_t latchDelay = 0, presentDelay = 0;
    std::mutex lock;
    std::atomic<bool> stop{false};
    ALooper* looper = nullptr;
};
static Scene* gScene;
static std::thread gThread;

/* What the callback of a transaction needs. */
struct Frame {
    Scene* scene;
    int previous;          // the buffer that this frame replaces
    int64_t expected;      // when Choreographer predicted that it would be visible
    int64_t started;
};

/* Paints a vertical bar at X on a dark background, with the processor. */
static void paint(uint32_t* pixels, uint32_t stride, int x) {
    for (int row = 0; row < kHeight; row++) {
        for (int column = 0; column < kWidth; column++) {
            bool bar = column >= x && column < x + 32;
            pixels[row * stride + column] = bar ? 0xff40c0ff : 0xff402010; // ABGR
        }
    }
}

/* The time when a fence was signaled, or 0 (it takes ownership of FD). */
static int64_t signalTime(int fd) {
    int64_t time = 0;
    if (fd < 0) return 0;
    pollfd p{fd, POLLIN, 0};
    poll(&p, 1, 100);
    if (struct sync_file_info* info = sync_file_info(fd)) {
        time = static_cast<int64_t>(sync_get_fence_info(info)->timestamp_ns);
        sync_file_info_free(info);
    }
    close(fd);
    return time;
}

/* [snippet:complete] */
/* SurfaceFlinger has presented the transaction: the previous buffer comes back, with a fence. */
static void onComplete(void* context, ASurfaceTransactionStats* stats) {
    Frame* frame = static_cast<Frame*>(context);
    Scene* scene = frame->scene;
    int64_t latch = ASurfaceTransactionStats_getLatchTime(stats);
    int64_t present = signalTime(ASurfaceTransactionStats_getPresentFenceFd(stats));
    std::lock_guard<std::mutex> guard(scene->lock);
    if (frame->previous >= 0) {
        Buffer& previous = scene->buffers[frame->previous];
        previous.releaseFence =
                ASurfaceTransactionStats_getPreviousReleaseFenceFd(stats, scene->image);
        previous.busy = false;
    }
    scene->completed++;
    if (latch > 0) { // otherwise a newer buffer replaced this one before it was displayed
        scene->latched++;
        scene->latchDelay += latch - frame->started;
    }
    if (present > 0) {
        scene->presented++;
        scene->presentDelay += present - frame->expected;
    }
    delete frame;
}
/* [/snippet] */

/* [snippet:draw] */
/* Called at each vsync: draws in a free buffer, and sends it with a transaction. */
static void onVsync(const AChoreographerFrameCallbackData* data, void* context) {
    Scene* scene = static_cast<Scene*>(context);
    size_t best = AChoreographerFrameCallbackData_getPreferredFrameTimelineIndex(data);
    int next = -1, fence = -1;
    {
        std::lock_guard<std::mutex> guard(scene->lock);
        for (int i = 0; i < kBuffers; i++) {
            if (!scene->buffers[i].busy) next = i;
        }
        if (next >= 0) {
            scene->buffers[next].busy = true;
            fence = scene->buffers[next].releaseFence;
            scene->buffers[next].releaseFence = -1;
        }
    }
    if (next < 0) {
        scene->noBuffer++; // the display is late: this vsync is lost
    } else {
        void* pixels = nullptr;
        AHardwareBuffer_Desc desc;
        AHardwareBuffer* hardware = scene->buffers[next].hardware;
        AHardwareBuffer_describe(hardware, &desc);
        // Waits for the release fence: the display may still read this buffer.
        AHardwareBuffer_lock(hardware, AHARDWAREBUFFER_USAGE_CPU_WRITE_OFTEN, fence, nullptr,
                             &pixels);
        paint(static_cast<uint32_t*>(pixels), desc.stride, scene->frames * 4 % (kWidth - 32));
        int acquire = -1; // signaled when the image is complete
        AHardwareBuffer_unlock(hardware, &acquire);

        ASurfaceTransaction* t = ASurfaceTransaction_create();
        ASurfaceTransaction_setBuffer(t, scene->image, hardware, acquire);
        ASurfaceTransaction_setPosition(t, scene->color, 40 + scene->frames * 2 % 200, 400);
        ASurfaceTransaction_setFrameTimeline(t,
                AChoreographerFrameCallbackData_getFrameTimelineVsyncId(data, best));
        auto expectedTime =
                AChoreographerFrameCallbackData_getFrameTimelineExpectedPresentationTimeNanos;
        Frame* frame = new Frame{scene, scene->current, expectedTime(data, best),
                AChoreographerFrameCallbackData_getFrameTimeNanos(data)};
        ASurfaceTransaction_setOnComplete(t, frame, onComplete);
        ASurfaceTransaction_apply(t); // the two layers change in the same frame, or not at all
        ASurfaceTransaction_delete(t);
        scene->current = next;
        scene->frames++;
    }
    if (!scene->stop && scene->frames < scene->wanted) {
        AChoreographer_postVsyncCallback(AChoreographer_getInstance(), onVsync, scene);
    }
}
/* [/snippet] */

/* The drawing thread: creates the layers and the buffers, then lets the vsync drive it. */
static void run(ANativeWindow* window, Scene* scene) {
    scene->looper = ALooper_prepare(0);
    scene->image = ASurfaceControl_createFromWindow(window, "opal-buffer");
    scene->color = ASurfaceControl_createFromWindow(window, "opal-color");
    AHardwareBuffer_Desc desc = {kWidth, kHeight, 1, AHARDWAREBUFFER_FORMAT_R8G8B8A8_UNORM,
            AHARDWAREBUFFER_USAGE_CPU_WRITE_OFTEN | AHARDWAREBUFFER_USAGE_GPU_SAMPLED_IMAGE |
                    AHARDWAREBUFFER_USAGE_COMPOSER_OVERLAY, 0, 0, 0};
    for (Buffer& buffer : scene->buffers) AHardwareBuffer_allocate(&desc, &buffer.hardware);

    ASurfaceTransaction* t = ASurfaceTransaction_create();
    ASurfaceTransaction_setPosition(t, scene->image, 40, 100);
    ASurfaceTransaction_setBufferTransparency(t, scene->image,
                                              ASURFACE_TRANSACTION_TRANSPARENCY_OPAQUE);
    ASurfaceTransaction_setZOrder(t, scene->image, 1);
    ASurfaceTransaction_setColor(t, scene->color, 1.0f, 0.6f, 0.0f, 1.0f, ADATASPACE_SRGB);
    ASurfaceTransaction_setCrop(t, scene->color, ARect{0, 0, 120, 120});
    ASurfaceTransaction_setZOrder(t, scene->color, 2);
    ASurfaceTransaction_apply(t);
    ASurfaceTransaction_delete(t);

    AChoreographer_postVsyncCallback(AChoreographer_getInstance(), onVsync, scene);
    while (!scene->stop) {
        ALooper_pollOnce(100, nullptr, nullptr, nullptr);
        std::lock_guard<std::mutex> guard(scene->lock);
        if (scene->wanted > 0 && scene->completed == scene->wanted) {
            LOG("%d frames, %d vsync without a free buffer, %d never displayed", scene->frames,
                scene->noBuffer, scene->completed - scene->latched);
            LOG("vsync to latch: %.1f ms",
                scene->latchDelay / 1e6 / std::max(scene->latched, 1));
            if (scene->presented > 0) {
                LOG("present, compared with the prediction: %+.1f ms (%d fences)",
                    scene->presentDelay / 1e6 / scene->presented, scene->presented);
            } else {
                LOG("present: no fence");
            }
            scene->wanted = 0; // reported
        }
    }
    ASurfaceControl_release(scene->image);
    ASurfaceControl_release(scene->color);
    ANativeWindow_release(window);
}

/* Starts the thread on the surface of the activity. */
extern "C" JNIEXPORT void JNICALL Java_org_example_opal_surface_SurfaceActivity_nativeStart(
        JNIEnv* env, jclass, jobject surface, jint frames) {
    gScene = new Scene(); // never freed: a late callback may still use it
    gScene->wanted = frames;
    gThread = std::thread(run, ANativeWindow_fromSurface(env, surface), gScene);
}

/* Stops it and waits: after this function the surface does not exist any more. */
extern "C" JNIEXPORT void JNICALL Java_org_example_opal_surface_SurfaceActivity_nativeStop(
        JNIEnv*, jclass) {
    gScene->stop = true;
    if (gScene->looper) ALooper_wake(gScene->looper);
    gThread.join();
}
