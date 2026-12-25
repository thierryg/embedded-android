// Report.java - binds to the four services and prints one line for each. Start it with:
//   am instrument -w org.example.species/.Report
package org.example.species;

import android.app.Instrumentation;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.ServiceConnection;
import android.os.Bundle;
import android.os.IBinder;
import android.os.Parcel;
import android.os.RemoteException;
import android.os.SystemClock;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;

public class Report extends Instrumentation {
    private static final String[] SERVICES = {
        "Managed", "ManagedPreloaded", "Native", "NativePreloaded"
    };

    /** Entry point of the instrumentation; the work happens in its own thread. */
    @Override
    public void onCreate(Bundle arguments) {
        super.onCreate(arguments);
        start();
    }

    /** Asks each service in turn, twice, and stays long enough for "adb shell ps". */
    @Override
    public void onStart() {
        StringBuilder out = new StringBuilder("\nservice pid ppid uid rss_kb preload_pid bind_ms\n");
        for (String name : SERVICES) {
            String line;
            try {
                line = ask(name);
            } catch (Exception e) {
                line = "error " + e;
            }
            out.append(name).append(' ').append(line).append('\n');
        }
        Bundle results = new Bundle();
        results.putString(REPORT_KEY_STREAMRESULT, out.toString());
        SystemClock.sleep(3000);
        finish(0, results);
    }

    /** Binds to a service, sends the transaction, and measures the time from bind to connection. */
    private String ask(String name) throws Exception {
        Context context = getTargetContext();
        Intent intent = new Intent().setClassName(context, "org.example.species." + name);
        CompletableFuture<IBinder> connected = new CompletableFuture<>();
        ServiceConnection connection = new ServiceConnection() {
            /** Receives the binder of the service. */
            @Override
            public void onServiceConnected(ComponentName component, IBinder service) {
                connected.complete(service);
            }

            /** Nothing to do: the connection is used once. */
            @Override
            public void onServiceDisconnected(ComponentName component) {}
        };
        long start = SystemClock.elapsedRealtime();
        context.bindService(intent, Context.BIND_AUTO_CREATE, Runnable::run, connection);
        IBinder service = connected.get(10, TimeUnit.SECONDS);
        return who(service) + " " + (SystemClock.elapsedRealtime() - start);
    }

    /** Sends the only transaction of the protocol. */
    private static String who(IBinder service) throws RemoteException {
        Parcel data = Parcel.obtain();
        Parcel reply = Parcel.obtain();
        try {
            data.writeInterfaceToken(Managed.DESCRIPTOR);
            service.transact(Managed.WHO, data, reply, 0);
            return reply.readString();
        } finally {
            data.recycle();
            reply.recycle();
        }
    }
}
