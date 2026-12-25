/*
 * public.c - a native library for all the applications, in the system image. Its name ends with
 * the name of the company: libgreeting.example.so, listed in public.libraries-example.txt.
 */
#include <jni.h>

/* PublicNative.nativeHello(): a fixed text. */
JNIEXPORT jstring JNICALL Java_org_example_greeting_app_PublicNative_nativeHello(JNIEnv *env, jclass type)
{
    (void)type;
    return (*env)->NewStringUTF(env, "Hello from libgreeting.example.so");
}
