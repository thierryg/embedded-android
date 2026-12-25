/*
 * Remote.java - the library used through a service: one bound connection, one call.
 */
package org.example.greeting.app;

import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.ServiceConnection;
import android.os.IBinder;
import android.os.Process;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;
import org.example.greeting.IGreeting;

/** Keeps a connection to the service, and tells what happens to it. */
final class Remote implements ServiceConnection {
    private static Remote sConnection;
    private static final StringBuffer sEvents = new StringBuffer();
    private final LinkedBlockingQueue<IBinder> mBinder = new LinkedBlockingQueue<>();

    // [snippet:remote]
    /** Binds if needed, then calls the service from this Binder thread. */
    static synchronized String report(Context context) throws Exception {
        if (sConnection == null) {
            Remote connection = new Remote();
            Intent service = new Intent().setClassName("org.example.greeting.service",
                    "org.example.greeting.service.GreetingService");
            if (!context.bindService(
                    service, Context.BIND_AUTO_CREATE, Runnable::run, connection)) {
                context.unbindService(connection);  // needed even when the answer is false
                return "failure: the service is not installed";
            }
            sConnection = connection;
        }
        IBinder binder = sConnection.mBinder.poll(5, TimeUnit.SECONDS);
        if (binder == null) {
            return "failure: no connection\nevents" + sEvents;
        }
        sConnection.mBinder.add(binder);            // for the next call
        IGreeting greeting = IGreeting.Stub.asInterface(binder);
        return greeting.hello("client") + "\nruns version " + greeting.version()
                + "\nclient in process " + Process.myPid() + ", code in " + greeting.where()
                + "\nevents" + sEvents;
    }
    // [/snippet]

    /** The service is ready. */
    @Override
    public void onServiceConnected(ComponentName name, IBinder binder) {
        sEvents.append(" connected");
        mBinder.add(binder);
    }

    /** The process of the service died; the system will start it again. */
    @Override
    public void onServiceDisconnected(ComponentName name) {
        sEvents.append(" disconnected");
        mBinder.clear();
    }

    /** The connection is lost for good, for example because the package was replaced: bind again. */
    @Override
    public void onBindingDied(ComponentName name) {
        sEvents.append(" died");
        mBinder.clear();
        sConnection = null;
    }
}
