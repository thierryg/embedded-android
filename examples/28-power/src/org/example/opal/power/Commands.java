/*
 * Commands.java - schedule a job, or an alarm of each kind; log when an alarm arrives.
 */
package org.example.opal.power;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.os.SystemClock;
import android.util.Log;

/** Receives the commands of the test, and the alarms themselves. */
public class Commands extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        if (intent.getAction().endsWith(".ALARM")) {
            long late = SystemClock.elapsedRealtime() - intent.getLongExtra("due", 0);
            Log.i(ReportJob.TAG, intent.getStringExtra("kind") + " alarm, late by " + late + " ms");
        } else {
            ReportJob.schedule(context);
            alarms(context, intent.getIntExtra("seconds", 60));
        }
    }

    // [snippet:alarms]
    /** The same time asked in three ways; see "dumpsys alarm" for what each one becomes. */
    private void alarms(Context context, int seconds) {
        AlarmManager alarms = context.getSystemService(AlarmManager.class);
        long due = SystemClock.elapsedRealtime() + seconds * 1000L;
        int type = AlarmManager.ELAPSED_REALTIME_WAKEUP;

        alarms.set(type, due, pending(context, "inexact", due)); // may move, for batching
        alarms.setAndAllowWhileIdle(type, due, pending(context, "idle", due)); // passes Doze
        if (alarms.canScheduleExactAlarms())
            alarms.setExactAndAllowWhileIdle(type, due, pending(context, "exact", due));
        else
            Log.i(ReportJob.TAG, "exact alarms are not allowed");
    }
    // [/snippet]

    /** The broadcast that AlarmManager sends to us; "kind" makes the three intents different. */
    private PendingIntent pending(Context context, String kind, long due) {
        Intent intent = new Intent(context, Commands.class)
                .setAction("org.example.opal.power.ALARM").addCategory(kind)
                .putExtra("kind", kind).putExtra("due", due);
        return PendingIntent.getBroadcast(context, 0, intent,
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
    }
}
