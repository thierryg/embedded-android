/*
 * opal_jni.cpp - the native half of OpalDevice: JNI functions registered in one table, and a
 * simulated device. The handle that Java keeps in a long is the address of the C++ object.
 */
#include <android/log.h>
#include <jni.h>

#include <atomic>
#include <string>

/* What the service needs from the device. */
class Device {
 public:
    virtual ~Device() = default;
    virtual int read() = 0;
    virtual void write(int level) = 0;
    virtual std::string describe() const = 0;
};

/* A device in memory, for the products and the tests without hardware. */
class SimulatedDevice : public Device {
 public:
    /* Returns the level. */
    int read() override { return level_; }
    /* Stores the level. */
    void write(int level) override { level_ = level; }
    /* Names this kind of device. */
    std::string describe() const override { return "simulated"; }

 private:
    std::atomic<int> level_{50};
};

/* [snippet:jni] */
/* Creates the device; Java keeps its address. */
static jlong nativeOpen(JNIEnv*, jclass) {
    return reinterpret_cast<jlong>(new SimulatedDevice());
}

/* Reads the level. */
static jint nativeRead(JNIEnv*, jclass, jlong device) {
    return reinterpret_cast<Device*>(device)->read();
}

/* Writes the level. */
static void nativeWrite(JNIEnv*, jclass, jlong device, jint level) {
    reinterpret_cast<Device*>(device)->write(level);
}

/* Returns a description, for dumpsys. */
static jstring nativeDescribe(JNIEnv* env, jclass, jlong device) {
    return env->NewStringUTF(reinterpret_cast<Device*>(device)->describe().c_str());
}

static const JNINativeMethod kMethods[] = {
        {"nativeOpen", "()J", (void*)nativeOpen},
        {"nativeRead", "(J)I", (void*)nativeRead},
        {"nativeWrite", "(JI)V", (void*)nativeWrite},
        {"nativeDescribe", "(J)Ljava/lang/String;", (void*)nativeDescribe},
};

/* Called by System.loadLibrary(): binds the native methods of OpalDevice to the functions. */
extern "C" JNIEXPORT jint JNI_OnLoad(JavaVM* vm, void*) {
    JNIEnv* env = nullptr;
    if (vm->GetEnv(reinterpret_cast<void**>(&env), JNI_VERSION_1_6) != JNI_OK) return JNI_ERR;
    jclass clazz = env->FindClass("org/example/opal/server/OpalDevice");
    if (clazz == nullptr ||
        env->RegisterNatives(clazz, kMethods, sizeof(kMethods) / sizeof(kMethods[0])) != JNI_OK) {
        __android_log_print(ANDROID_LOG_ERROR, "OpalService", "JNI registration failed");
        return JNI_ERR;
    }
    return JNI_VERSION_1_6;
}
/* [/snippet] */
