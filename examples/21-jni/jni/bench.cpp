/*
 * bench.cpp - the native half of the example: the same addition behind the three kinds of
 * native methods, and what references to Java objects are.
 */
#include <jni.h>

/* An ordinary native method: a JNIEnv, the class (the method is static), then the arguments. */
static jint add_normal(JNIEnv *, jclass, jint a, jint b)
{
    return a + b;
}

/* [snippet:critical] */
/* @CriticalNative: neither JNIEnv nor class, only primitive types. It cannot call Java. */
static jint add_critical(jint a, jint b)
{
    return a + b;
}
/* [/snippet] */

/* [snippet:refs] */
/* Create N strings. Without KEEP, each local reference is given back; with it, the table grows. */
static jint make_strings(JNIEnv *env, jclass, jint n, jboolean keep)
{
    for (jint i = 0; i < n; i++) {
        jstring s = env->NewStringUTF("text");
        if (s == nullptr)
            return i;               /* an OutOfMemoryError is pending */
        if (!keep)
            env->DeleteLocalRef(s);
    }
    return n;
}

static jobject global;
/* Keep OBJECT alive after the return: only a global reference may do that. Returns its kind. */
static jint keep_global(JNIEnv *env, jclass, jobject object)
{
    if (global)
        env->DeleteGlobalRef(global);
    global = env->NewGlobalRef(object);
    return env->GetObjectRefType(global);
}
/* [/snippet] */

/* Raise an exception and return: it is thrown when the control comes back to Java. */
static void fail(JNIEnv *env, jclass, jstring message)
{
    const char *text = env->GetStringUTFChars(message, nullptr);

    if (text == nullptr)
        return;
    env->ThrowNew(env->FindClass("java/lang/IllegalStateException"), text);
    env->ReleaseStringUTFChars(message, text);
}

/* [snippet:register] */
/* Called by System.load(). The table replaces the search of symbols named Java_org_example_... */
extern "C" JNIEXPORT jint JNI_OnLoad(JavaVM *vm, void *)
{
    static const JNINativeMethod methods[] = {
        {"addNormal", "(II)I", reinterpret_cast<void *>(add_normal)},
        {"addFast", "(II)I", reinterpret_cast<void *>(add_normal)},
        {"addCritical", "(II)I", reinterpret_cast<void *>(add_critical)},
        {"makeStrings", "(IZ)I", reinterpret_cast<void *>(make_strings)},
        {"keepGlobal", "(Ljava/lang/Object;)I", reinterpret_cast<void *>(keep_global)},
        {"fail", "(Ljava/lang/String;)V", reinterpret_cast<void *>(fail)},
    };
    JNIEnv *env;

    if (vm->GetEnv(reinterpret_cast<void **>(&env), JNI_VERSION_1_6) != JNI_OK)
        return JNI_ERR;
    jclass type = env->FindClass("org/example/jnibench/Main");
    if (type == nullptr ||
        env->RegisterNatives(type, methods, sizeof methods / sizeof methods[0]) != JNI_OK)
        return JNI_ERR;
    return JNI_VERSION_1_6;
}
/* [/snippet] */
