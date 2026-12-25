/*
 * greeting.c - the native code of the AAR: one function, found by its name.
 */
#include <jni.h>
#include <unistd.h>

/* GreetingUi.nativePageSize(): the size of a page of memory. */
JNIEXPORT jint JNICALL Java_org_example_greeting_ui_GreetingUi_nativePageSize(JNIEnv *env, jclass type)
{
    (void)env, (void)type;
    return (jint)sysconf(_SC_PAGESIZE);
}
