/*
 * client.c - a native library of the application itself, almost empty.
 *
 * It is only in the package that uses the library installed as a package. The system adds
 * "library.apk!/lib/x86_64" to the search path of the application only if the application has
 * an ABI (primaryCpuAbi), and an application without native code has none.
 */
#include <jni.h>

/* JNI_OnLoad: nothing to register. */
JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM *vm, void *reserved)
{
    (void)vm, (void)reserved;
    return JNI_VERSION_1_6;
}
