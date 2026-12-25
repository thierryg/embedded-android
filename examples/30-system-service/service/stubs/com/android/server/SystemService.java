/*
 * SystemService.java - declarations needed to compile OpalService outside the tree. The real
 * class is in services.jar (frameworks/base/services/core/java/com/android/server); this file
 * is given to javac only and never goes to the device.
 */
package com.android.server;

import android.content.Context;
import android.os.IBinder;

/** Stub of the base class of the services of system_server. */
public abstract class SystemService {
    public static final int PHASE_DEVICE_SPECIFIC_SERVICES_READY = 520;
    public static final int PHASE_BOOT_COMPLETED = 1000;

    /** Stub. */
    public SystemService(Context context) {
        throw new RuntimeException("stub");
    }

    /** Stub. */
    public final Context getContext() {
        throw new RuntimeException("stub");
    }

    /** Stub. */
    public abstract void onStart();

    /** Stub. */
    public void onBootPhase(int phase) {
        throw new RuntimeException("stub");
    }

    /** Stub. */
    protected final void publishBinderService(String name, IBinder service) {
        throw new RuntimeException("stub");
    }
}
