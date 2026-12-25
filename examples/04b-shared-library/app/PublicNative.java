/*
 * PublicNative.java - a native library of the system that a manufacturer makes public, with
 * /system/etc/public.libraries-example.txt, and that the manifest requests.
 */
package org.example.greeting.app;

/** Loads /system/lib64/libgreeting.example.so. */
final class PublicNative {
    /** No instance. */
    private PublicNative() {}

    /** Without <uses-native-library>, loadLibrary() does not find the library. */
    static String report() {
        System.loadLibrary("greeting.example");
        return "native library: " + nativeHello();
    }

    /** Implemented in system/public.c. */
    private static native String nativeHello();
}
