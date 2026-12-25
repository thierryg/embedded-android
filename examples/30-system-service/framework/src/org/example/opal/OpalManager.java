/*
 * OpalManager.java - the public API of the service: the class that applications call. It hides
 * Binder: the interface, the exceptions and the threads. In a full tree this file goes to
 * frameworks/base and applications get the object from Context.getSystemService(); here it is
 * a shared library, org.example.opal.jar, and applications call OpalManager.get().
 */
package org.example.opal;

import android.os.IBinder;
import android.os.RemoteException;
import android.os.ServiceManager;
import java.util.HashMap;
import java.util.Map;
import java.util.Objects;
import java.util.concurrent.Executor;

/** Controls the opal device: a level between {@link #MIN_LEVEL} and {@link #MAX_LEVEL}. */
public final class OpalManager {
    /** Name of the service in the service manager: the value of Context.OPAL_SERVICE. */
    public static final String SERVICE = "opal";
    /** Permission needed to change the level. */
    public static final String PERMISSION_CONTROL = "org.example.opal.permission.CONTROL";
    public static final int MIN_LEVEL = 0;
    public static final int MAX_LEVEL = 100;

    /** Receives the changes of the level. */
    public interface OnLevelChangedListener {
        /** Called on the executor given with the listener. */
        void onLevelChanged(int level);
    }

    private final IOpalManager mService;
    private final Map<OnLevelChangedListener, IOpalListener> mListeners = new HashMap<>();

    /** Used by get() and, in a full tree, by SystemServiceRegistry. */
    OpalManager(IOpalManager service) {
        mService = Objects.requireNonNull(service);
    }

    /** Returns the manager, or null when this product has no opal service. */
    public static OpalManager get() {
        IBinder binder = ServiceManager.getService(SERVICE);
        return binder == null ? null : new OpalManager(IOpalManager.Stub.asInterface(binder));
    }

    /* [snippet:manager] */
    /** Returns the current level. */
    public int getLevel() {
        try {
            return mService.getLevel();
        } catch (RemoteException e) {
            throw e.rethrowFromSystemServer();
        }
    }

    /**
     * Changes the level. Requires the permission {@link #PERMISSION_CONTROL}.
     *
     * @throws IllegalArgumentException if the level is out of range
     * @throws SecurityException if the caller does not hold the permission
     */
    public void setLevel(int level) {
        try {
            mService.setLevel(level);
        } catch (RemoteException e) {
            throw e.rethrowFromSystemServer();
        }
    }
    /* [/snippet] */

    /** Registers a listener; its method runs on the executor, never on a Binder thread. */
    public void addOnLevelChangedListener(Executor executor, OnLevelChangedListener listener) {
        Objects.requireNonNull(executor);
        Objects.requireNonNull(listener);
        IOpalListener transport = new IOpalListener.Stub() {
            /** Leaves the Binder thread at once. */
            @Override
            public void onLevelChanged(int level) {
                executor.execute(() -> listener.onLevelChanged(level));
            }
        };
        synchronized (mListeners) {
            if (mListeners.containsKey(listener)) return;
            try {
                mService.addListener(transport);
            } catch (RemoteException e) {
                throw e.rethrowFromSystemServer();
            }
            mListeners.put(listener, transport);
        }
    }

    /** Removes a listener. */
    public void removeOnLevelChangedListener(OnLevelChangedListener listener) {
        synchronized (mListeners) {
            IOpalListener transport = mListeners.remove(listener);
            if (transport == null) return;
            try {
                mService.removeListener(transport);
            } catch (RemoteException e) {
                throw e.rethrowFromSystemServer();
            }
        }
    }
}
