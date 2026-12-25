/*
 * BootReceiver.java - after each start of Android: judge the last update, and plan the checks.
 *
 * LOCKED_BOOT_COMPLETED arrives even if nobody unlocks the device.
 */
package org.example.opal.updater;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

public class BootReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        if (!Intent.ACTION_LOCKED_BOOT_COMPLETED.equals(intent.getAction())) return;
        UpdaterApplication.controller(context).finishUpdate();
        CheckJob.schedule(context);
    }
}
