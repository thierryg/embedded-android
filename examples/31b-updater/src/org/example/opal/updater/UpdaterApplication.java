/*
 * UpdaterApplication.java - the object of the process: it owns the only UpdateController.
 *
 * The system starts this process for a job, a broadcast, or the activity, and may kill it at any time.
 * Whatever the reason of the start, the controller connects to update_engine first, and learns
 * from it what is happening.
 */
package org.example.opal.updater;

import android.app.Application;
import android.content.Context;

public class UpdaterApplication extends Application {
    private UpdateController controller;

    @Override
    public void onCreate() {
        super.onCreate();
        controller = new UpdateController(this);
        controller.connect();
    }

    /** Return the controller, from any component. */
    static UpdateController controller(Context context) {
        return ((UpdaterApplication) context.getApplicationContext()).controller;
    }
}
