/*
 * OpalHal.java - the connection between a service of system_server and a HAL (here the one of
 * examples/20-opal-hal): find it, notice its death, connect again.
 */
package org.example.opal.server;

import android.os.IBinder;
import android.os.RemoteException;
import android.os.ServiceManager;
import android.util.Log;
import org.example.hardware.opal.IOpal;

/** Gives the HAL, or null while it is absent. */
final class OpalHal implements IBinder.DeathRecipient {
    private static final String INSTANCE = IOpal.DESCRIPTOR + "/default";
    private final Object mLock = new Object();
    private IOpal mHal; // guarded by mLock

    /** True when the VINTF manifest of the device names the HAL; it may not run yet. */
    static boolean isSupported() {
        return ServiceManager.isDeclared(INSTANCE);
    }

    /* [snippet:hal] */
    /** Connects at the first use, and again after the death of the HAL. */
    IOpal get() {
        synchronized (mLock) {
            if (mHal != null || !isSupported()) return mHal;
            IBinder binder = ServiceManager.waitForDeclaredService(INSTANCE); // may start it
            try {
                binder.linkToDeath(this, 0);
                mHal = IOpal.Stub.asInterface(binder);
            } catch (RemoteException e) {
                Log.w("OpalHal", "the HAL died during the connection");
            }
            return mHal;
        }
    }

    /** Runs on a Binder thread: init is already starting the HAL again. */
    @Override
    public void binderDied() {
        synchronized (mLock) {
            mHal = null; // the state of the hardware is lost: the service must write it again
        }
    }
    /* [/snippet] */
}
