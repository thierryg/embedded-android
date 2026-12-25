/*
 * OpalServiceImpl.java - the implementation of IOpalManager: checks, state, listeners, dump and
 * shell commands. Everything that depends on the environment is in the Injector, so that the
 * same class runs in system_server, in a test, or in a process of its own (OpalMain).
 */
package org.example.opal.server;

import android.content.Context;
import android.os.Binder;
import android.os.ParcelFileDescriptor;
import android.os.RemoteCallbackList;
import android.os.RemoteException;
import android.provider.Settings;
import android.util.Log;
import java.io.FileDescriptor;
import java.io.FileOutputStream;
import java.io.PrintWriter;
import java.util.ArrayDeque;
import org.example.opal.IOpalListener;
import org.example.opal.IOpalManager;

/** The Binder object registered with the name "opal". */
final class OpalServiceImpl extends IOpalManager.Stub {
    static final String TAG = "OpalService";
    static final String PERMISSION_CONTROL = "org.example.opal.permission.CONTROL";
    private static final String SETTING = "opal_level";
    private static final int MAX_HISTORY = 10;

    /** What the service needs from its environment. A test gives another one. */
    static class Injector {
        private final Context mContext;

        /** Keeps the context of system_server. */
        Injector(Context context) {
            mContext = context;
        }

        /** Throws a SecurityException if the caller of the current transaction lacks it. */
        void enforcePermission(String permission, String message) {
            mContext.enforceCallingOrSelfPermission(permission, message);
        }

        /** Reads the saved level from the settings. */
        int loadLevel(int defaultLevel) {
            return Settings.Global.getInt(mContext.getContentResolver(), SETTING, defaultLevel);
        }

        /** Saves the level. */
        void saveLevel(int level) {
            Settings.Global.putInt(mContext.getContentResolver(), SETTING, level);
        }
    }

    private final Injector mInjector;
    private final OpalDevice mDevice = new OpalDevice();
    /** The listeners. A frozen application receives only the last event, when it wakes up. */
    private final RemoteCallbackList<IOpalListener> mListeners =
            new RemoteCallbackList.Builder<IOpalListener>(
                    RemoteCallbackList.FROZEN_CALLEE_POLICY_ENQUEUE_MOST_RECENT).build();
    /** Serializes the writes, so that the device and mLevel agree. Taken before mLock. */
    private final Object mWriteLock = new Object();
    /** Protects mLevel and mHistory. Never held during a call to the device or to a client. */
    private final Object mLock = new Object();
    private int mLevel;                                             // guarded by mLock
    private final ArrayDeque<String> mHistory = new ArrayDeque<>(); // guarded by mLock

    /** Opens the device. */
    OpalServiceImpl(Injector injector) {
        mInjector = injector;
        mLevel = mDevice.read();
    }

    /** Puts back the level saved before the last reboot. */
    void restoreLevel() {
        apply(mInjector.loadLevel(mDevice.read()), "restored");
    }

    @Override
    public int getLevel() {
        synchronized (mLock) {
            return mLevel;
        }
    }

    /* [snippet:setlevel] */
    /** Runs on a Binder thread of system_server, with the identity of the caller. */
    @Override
    public void setLevel(int level) {
        mInjector.enforcePermission(PERMISSION_CONTROL, "setLevel");
        if (level < 0 || level > 100) {
            throw new IllegalArgumentException("level " + level + " is not in 0..100");
        }
        String who = "uid " + Binder.getCallingUid() + " pid " + Binder.getCallingPid();
        final long token = Binder.clearCallingIdentity(); // from here, act as system_server
        try {
            apply(level, who);
            mInjector.saveLevel(level);
        } finally {
            Binder.restoreCallingIdentity(token);
        }
    }

    /** Writes to the device, then tells the listeners if the level is new. */
    private void apply(int level, String who) {
        synchronized (mWriteLock) {
            mDevice.write(level);
            synchronized (mLock) {
                if (mHistory.size() == MAX_HISTORY) mHistory.removeFirst();
                mHistory.addLast(mLevel + " -> " + level + " by " + who);
                if (level == mLevel) return;
                mLevel = level;
            }
            mListeners.broadcast(listener -> {
                try {
                    listener.onLevelChanged(level); // oneway: returns at once
                } catch (RemoteException e) {
                    Log.w(TAG, "a client died, RemoteCallbackList removes it");
                }
            });
        }
    }
    /* [/snippet] */

    @Override
    public void addListener(IOpalListener listener) {
        mListeners.register(listener, "uid " + Binder.getCallingUid());
    }

    @Override
    public void removeListener(IOpalListener listener) {
        mListeners.unregister(listener);
    }

    /* [snippet:dump] */
    /** "dumpsys opal": the state of the service, for people and for bug reports. */
    @Override
    protected void dump(FileDescriptor fd, PrintWriter pw, String[] args) {
        mInjector.enforcePermission("android.permission.DUMP", "dump");
        synchronized (mLock) {
            pw.println("OPAL SERVICE (dumpsys opal)");
            pw.println("  level=" + mLevel + " device=" + mDevice.describe()
                    + " listeners=" + mListeners.getRegisteredCallbackCount());
            for (String line : mHistory) pw.println("  " + line);
        }
    }

    /** "cmd opal ...": the same operations as the API, with the same checks. */
    @Override
    public int handleShellCommand(ParcelFileDescriptor in, ParcelFileDescriptor out,
            ParcelFileDescriptor err, String[] args) {
        PrintWriter pw = new PrintWriter(new FileOutputStream(out.getFileDescriptor()), true);
        try {
            if (args.length == 1 && args[0].equals("get")) {
                pw.println(getLevel());
                return 0;
            } else if (args.length == 2 && args[0].equals("set")) {
                setLevel(Integer.parseInt(args[1]));
                return 0;
            }
            pw.println("usage: cmd opal get | set LEVEL");
        } catch (RuntimeException e) { // no permission, bad number...
            pw.println("Error: " + e.getMessage());
        }
        return 1;
    }
    /* [/snippet] */
}
