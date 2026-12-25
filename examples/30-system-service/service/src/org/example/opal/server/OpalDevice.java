/*
 * OpalDevice.java - the Java side of the JNI bridge. The C++ side is service/jni/opal_jni.cpp.
 */
package org.example.opal.server;

/** Access to the device, through native code. */
final class OpalDevice {
    static {
        System.loadLibrary("opal_service_jni");
    }

    private final long mNative = nativeOpen();

    /** Reads the level of the device. */
    int read() {
        return nativeRead(mNative);
    }

    /** Writes the level of the device. */
    void write(int level) {
        nativeWrite(mNative, level);
    }

    /** Says what is behind the bridge: the HAL or a simulation. */
    String describe() {
        return nativeDescribe(mNative);
    }

    private static native long nativeOpen();
    private static native int nativeRead(long device);
    private static native void nativeWrite(long device, int level);
    private static native String nativeDescribe(long device);
}
