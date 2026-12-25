/* longest.c: C, compiled by the NDK to liblongest_c.so. The name of the function tells the
 * runtime which method of which class it implements. */
#include <jni.h>

/* [snippet:c] */
/* Returns start * 1000 + steps for the longest chain that starts below limit. */
JNIEXPORT jlong JNICALL
Java_org_example_polyglot_Natives_c(JNIEnv *env, jclass cls, jint limit)
{
    jlong best = 0, most = 0;
    (void)env, (void)cls;
    for (jlong start = 1; start < limit; start++) {
        jlong n = start, steps = 0;
        for (; n != 1; steps++)
            n = n % 2 == 0 ? n / 2 : 3 * n + 1;
        if (steps > most)
            best = start, most = steps;
    }
    return best * 1000 + most;
}
/* [/snippet] */
