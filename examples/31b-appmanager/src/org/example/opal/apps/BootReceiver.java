/*
 * BootReceiver.java - the start with Android.
 *
 * onReceive() has a few seconds, on the main thread, at the moment when the device is most loaded. It
 * only shows the screen and plans the work; the job does it.
 */
package org.example.opal.apps;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.util.Log;
import java.io.IOException;
import org.json.JSONException;

public class BootReceiver extends BroadcastReceiver {
    /* [snippet:boot] */
    @Override
    public void onReceive(Context context, Intent intent) {
        boolean boot = Intent.ACTION_BOOT_COMPLETED.equals(intent.getAction());
        if (!boot && !Intent.ACTION_MY_PACKAGE_REPLACED.equals(intent.getAction())) return;
        ReconcileJob.now(context, boot);
        ReconcileJob.daily(context);
        try {
            if (boot && Policy.load(context).showAtBoot()) {
                // Allowed in the background by START_ACTIVITIES_FROM_BACKGROUND only.
                context.startActivity(new Intent(context, MainActivity.class)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                Log.i(Reconciler.TAG, "shown at boot");
            }
        } catch (IOException | JSONException e) {
            Log.e(Reconciler.TAG, "policy refused: " + e.getMessage());
        }
    }
    /* [/snippet] */
}
