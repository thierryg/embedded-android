// library.cpp - entry point of the JNI library of the application: org.example.sandbox.Probe.run().
#include <jni.h>

#include "probe.h"

// Run the probe and give its text to Java.
extern "C" JNIEXPORT jstring JNICALL
Java_org_example_sandbox_Probe_run(JNIEnv *env, jclass, jstring directory) {
    const char *path = env->GetStringUTFChars(directory, nullptr);
    std::string report = probe(path);
    env->ReleaseStringUTFChars(directory, path);
    return env->NewStringUTF(report.c_str());
}
