/*
 * SumService.java - a started service: work without a user interface, here in its own process.
 */
package org.example.journal;

import android.app.Service;
import android.content.Intent;
import android.os.IBinder;

public class SumService extends Service {
    /** Called in the main thread of the process: the work goes to another thread. */
    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        int n = intent.getIntExtra("n", 0);
        new Thread(() -> {
            long sum = 0;
            for (int i = 1; i <= n; i++) {
                sum += i;
            }
            JournalProvider.log(this, "Service.onStartCommand sum(" + n + ")=" + sum);
            stopSelf(startId);
        }, "sum").start();
        return START_NOT_STICKY;
    }

    /** The end of the service, not of the process: the system keeps it as a cached process. */
    @Override
    public void onDestroy() {
        JournalProvider.log(this, "Service.onDestroy");
        super.onDestroy();
    }

    /** Nobody binds to this service. */
    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }
}
