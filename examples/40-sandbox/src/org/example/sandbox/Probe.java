/*
 * Probe.java - loads the native probe and writes its report in the log, tag "sandbox".
 */
package org.example.sandbox;

import android.util.Log;

final class Probe {
    static {
        System.loadLibrary("sandbox-app");
    }

    /** Implemented in jni/library.cpp. */
    private static native String run(String directory);

    /** Run the probe in this process and log the lines, each with the kind of the process. */
    static void log(String kind, String directory) {
        for (String line : run(directory).split("\n")) {
            Log.i("sandbox", kind + "| " + line);
        }
        Log.i("sandbox", kind + "| end");
    }
}
