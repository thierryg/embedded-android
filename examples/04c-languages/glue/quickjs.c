/* quickjs.c: a small JavaScript engine inside the process: no WebView, no page, no DOM. */
#include <jni.h>
#include <string.h>
#include "quickjs.h"

static JSContext *js; /* created at the first call, then kept */

/* Run longest(limit) of the script, given as text at each call and compiled at the first one. */
JNIEXPORT jlong JNICALL
Java_org_example_polyglot_Natives_quickjs(JNIEnv *env, jclass cls, jint limit, jstring script)
{
    (void)cls;
    if (!js) {
        const char *text = (*env)->GetStringUTFChars(env, script, NULL);
        js = JS_NewContext(JS_NewRuntime());
        JSValue unit = JS_Eval(js, text, strlen(text), "longest.js", JS_EVAL_TYPE_GLOBAL);
        (*env)->ReleaseStringUTFChars(env, script, text);
        if (JS_IsException(unit))
            return -1;
        JS_FreeValue(js, unit);
    }
    JS_UpdateStackTop(JS_GetRuntime(js)); /* the calling thread may have changed */
    JSValue global = JS_GetGlobalObject(js), result = JS_UNDEFINED, argument = JS_NewInt32(js, limit);
    JSValue function = JS_GetPropertyStr(js, global, "longest");
    int64_t value = -1;
    result = JS_Call(js, function, global, 1, &argument);
    JS_ToInt64(js, &value, result);
    JS_FreeValue(js, result);
    JS_FreeValue(js, function);
    JS_FreeValue(js, global);
    return value;
}
