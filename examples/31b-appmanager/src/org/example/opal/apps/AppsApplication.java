/*
 * AppsApplication.java - the object of the process: the reconciler, a worker thread, and a watcher.
 */
package org.example.opal.apps;

import android.app.Application;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public class AppsApplication extends Application {
    /** One thread: package operations are never executed in parallel. */
    final ExecutorService worker = Executors.newSingleThreadExecutor();
    private Reconciler reconciler;
    private Runnable listener;

    @Override
    public void onCreate() {
        super.onCreate();
        reconciler = new Reconciler(this);
        watch();
    }

    /* [snippet:watch] */
    /**
     * React to the packages that come and go while this process lives. The manifest cannot ask for these
     * broadcasts (they would wake up every application); the daily job covers the rest of the time.
     */
    private void watch() {
        IntentFilter filter = new IntentFilter(Intent.ACTION_PACKAGE_ADDED);
        filter.addAction(Intent.ACTION_PACKAGE_REMOVED);
        filter.addAction(Intent.ACTION_PACKAGE_CHANGED);
        filter.addDataScheme("package");
        registerReceiver(new BroadcastReceiver() {
            @Override
            public void onReceive(Context context, Intent intent) {
                if (Intent.ACTION_PACKAGE_ADDED.equals(intent.getAction())) worker.execute(reconciler::run);
                if (listener != null) listener.run();
            }
        }, filter, Context.RECEIVER_EXPORTED);
    }
    /* [/snippet] */

    /** The activity asks to be informed of the changes while it is visible. */
    void setListener(Runnable l) { listener = l; }

    Reconciler reconciler() { return reconciler; }

    /** Return the object of the process, from any component. */
    static AppsApplication of(Context context) {
        return (AppsApplication) context.getApplicationContext();
    }
}
