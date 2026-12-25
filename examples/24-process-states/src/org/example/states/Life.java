// Life.java - one component of each kind; each callback writes a line in the log.
package org.example.states;

import android.app.Activity;
import android.app.Application;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.Service;
import android.content.BroadcastReceiver;
import android.content.ContentProvider;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;
import android.os.IBinder;
import android.os.SystemClock;
import android.util.Log;
import android.widget.TextView;

public class Life {
    /** Writes the name of a callback, and the time since the fork of the process. */
    static void log(String what) {
        long age = SystemClock.uptimeMillis() - android.os.Process.getStartUptimeMillis();
        Log.i("States", what + " at " + age + " ms");
    }

    /** Blocks the main thread for "block" milliseconds, to cause an ANR on purpose. */
    static void block(Intent intent) {
        long ms = intent == null ? 0 : intent.getIntExtra("block", 0);
        if (ms > 0) {
            log("main thread blocked for " + ms + " ms");
            SystemClock.sleep(ms);
        }
    }

    public static class App extends Application {
        /** After the providers, before any other component. */
        @Override
        public void onCreate() {
            super.onCreate();
            log("Application.onCreate");
        }
    }

    public static class Data extends ContentProvider {
        /** The first code of the application that runs, even before Application.onCreate(). */
        @Override
        public boolean onCreate() {
            log("Provider.onCreate");
            return true;
        }

        /** "content call" of the shell ends here. */
        @Override
        public Bundle call(String method, String arg, Bundle extras) {
            log("Provider.call " + method);
            Bundle b = new Bundle();
            b.putInt("pid", android.os.Process.myPid());
            return b;
        }

        /** Not used. */
        @Override
        public Cursor query(Uri u, String[] p, String s, String[] a, String o) {
            return null;
        }

        /** Not used. */
        @Override
        public String getType(Uri u) {
            return null;
        }

        /** Not used. */
        @Override
        public Uri insert(Uri u, ContentValues v) {
            return null;
        }

        /** Not used. */
        @Override
        public int delete(Uri u, String s, String[] a) {
            return 0;
        }

        /** Not used. */
        @Override
        public int update(Uri u, ContentValues v, String s, String[] a) {
            return 0;
        }
    }

    public static class Screen extends Activity {
        /** Creates the only view. */
        @Override
        protected void onCreate(Bundle state) {
            super.onCreate(state);
            log("Activity.onCreate");
            TextView text = new TextView(this);
            text.setText("Process states");
            text.setPadding(40, 200, 40, 40);
            setContentView(text);
        }

        /** The activity is about to be visible. */
        @Override
        protected void onStart() {
            super.onStart();
            log("Activity.onStart");
        }

        /** The activity has the focus. */
        @Override
        protected void onResume() {
            super.onResume();
            log("Activity.onResume");
            getWindow().getDecorView().post(() -> block(getIntent()));
        }

        /** Another activity takes the focus. */
        @Override
        protected void onPause() {
            super.onPause();
            log("Activity.onPause");
        }

        /** The activity is not visible any more. */
        @Override
        protected void onStop() {
            super.onStop();
            log("Activity.onStop");
        }

        /** The activity is finished; this callback is not guaranteed. */
        @Override
        protected void onDestroy() {
            super.onDestroy();
            log("Activity.onDestroy");
        }
    }

    public static class Work extends Service {
        /** With the extra "foreground", the service shows a notification and becomes important. */
        @Override
        public int onStartCommand(Intent intent, int flags, int id) {
            boolean foreground = intent != null && intent.getBooleanExtra("foreground", false);
            log("Service.onStartCommand" + (foreground ? ", foreground" : ""));
            if (foreground) {
                getSystemService(NotificationManager.class).createNotificationChannel(
                        new NotificationChannel("work", "Work", NotificationManager.IMPORTANCE_LOW));
                startForeground(1, new Notification.Builder(this, "work").setContentTitle("Work")
                        .setSmallIcon(android.R.drawable.ic_popup_sync).build(),
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_SHORT_SERVICE);
            }
            return START_NOT_STICKY;
        }

        /** The end of the service. */
        @Override
        public void onDestroy() {
            log("Service.onDestroy");
        }

        /** This service is started, never bound. */
        @Override
        public IBinder onBind(Intent intent) {
            return null;
        }
    }

    public static class Beacon extends BroadcastReceiver {
        /** Receives "am broadcast"; with the extra "block", causes an ANR. */
        @Override
        public void onReceive(Context context, Intent intent) {
            log("Receiver.onReceive");
            block(intent);
        }
    }
}
