/* python.c: starts the official CPython in the process of the application (PEP 738 calls this
 * the embedded mode; there is no program "python3" to run). */
#include <Python.h>
#include <android/log.h>
#include <jni.h>

static PyObject *function; /* longest() of the module longest */

/* Write the pending exception of Python to the log: there is no console. */
static void log_exception(void)
{
    PyObject *error = PyErr_GetRaisedException(), *text = error ? PyObject_Repr(error) : NULL;
    if (text)
        __android_log_print(ANDROID_LOG_ERROR, "polyglot", "Python: %s", PyUnicode_AsUTF8(text));
    Py_XDECREF(text);
    Py_XDECREF(error);
}

/* [snippet:start] */
/* Start the interpreter. ZIP is a file that contains the standard library and our module. */
static int start(const char *zip)
{
    PyConfig config;
    PyConfig_InitIsolatedConfig(&config); /* ignore the environment and the user's files */
    config.site_import = 0;
    config.module_search_paths_set = 1;
    wchar_t *path = Py_DecodeLocale(zip, NULL);
    PyWideStringList_Append(&config.module_search_paths, path);
    PyStatus status = Py_InitializeFromConfig(&config);
    PyConfig_Clear(&config);
    PyMem_RawFree(path);
    if (PyStatus_Exception(status)) {
        __android_log_print(ANDROID_LOG_ERROR, "polyglot", "Python: %s", status.err_msg);
        return -1;
    }
    PyObject *module = PyImport_ImportModule("longest");
    function = module ? PyObject_GetAttrString(module, "longest") : NULL;
    if (!function)
        log_exception();
    PyEval_SaveThread(); /* release the interpreter lock until the next call */
    return function ? 0 : -1;
}
/* [/snippet] */

/* Run longest(limit). Every call takes the interpreter lock, from any thread. */
JNIEXPORT jlong JNICALL
Java_org_example_polyglot_Natives_python(JNIEnv *env, jclass cls, jint limit, jstring zip)
{
    static int failed;
    (void)cls;
    if (!function && !failed) {
        const char *path = (*env)->GetStringUTFChars(env, zip, NULL);
        failed = start(path);
        (*env)->ReleaseStringUTFChars(env, zip, path);
    }
    if (failed) /* Python cannot be started twice in the same process */
        return -1;
    PyGILState_STATE lock = PyGILState_Ensure();
    PyObject *result = PyObject_CallFunction(function, "i", limit);
    jlong value = result ? PyLong_AsLongLong(result) : -1;
    Py_XDECREF(result);
    PyGILState_Release(lock);
    return value;
}
