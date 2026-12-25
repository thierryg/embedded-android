/* OpalManager.java - the public face of the service for applications */
package org.example.opal.client;

import android.os.IBinder;
import android.os.RemoteException;

import org.example.opal.ILed;

/** Access to the LED. */
public final class OpalManager {
    private final ILed mLed;

    /** Wrap the binder of the service. */
    public OpalManager(IBinder binder) {
        mLed = ILed.Stub.asInterface(binder);
    }

    /** Set the color, 0xRRGGBB. */
    public void setColor(int rgb) {
        try {
            mLed.setColor(rgb);
        } catch (RemoteException e) {
            throw e.rethrowAsRuntimeException();
        }
    }
}
