/*
 * IsolatedService.java - the same probe in an isolated process: another UID, no permission, no
 * file of its own. This is what a renderer of a browser or a parser of unknown files should use.
 */
package org.example.sandbox;

import android.app.Service;
import android.content.Intent;
import android.os.IBinder;

public class IsolatedService extends Service {
    /** Run the probe once, with the data directory of the application: it is refused. */
    @Override
    public int onStartCommand(Intent intent, int flags, int id) {
        new Thread(() -> {
            Probe.log("isolated", getApplicationInfo().dataDir);
            stopSelf();
        }).start();
        return START_NOT_STICKY;
    }

    /** This service is started, never bound. */
    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }
}
