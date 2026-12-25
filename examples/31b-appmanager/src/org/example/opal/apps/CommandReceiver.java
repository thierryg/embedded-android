/*
 * CommandReceiver.java - drive the manager from a script:
 *
 *   adb shell am broadcast -n org.example.opal.apps/.CommandReceiver -a PLAN
 *   actions: PLAN (what would be done), RECONCILE (start doing it), REPORT (result of the last execution)
 */
package org.example.opal.apps;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

public class CommandReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        AppsApplication app = AppsApplication.of(context);
        if ("REPORT".equals(intent.getAction())) {
            setResultData(app.reconciler().report());
            return;
        }
        // Do not wait for the end here: a process receives its broadcasts one after the other, and the
        // answer of PackageInstaller is one. It would wait for us while we wait for it.
        if ("RECONCILE".equals(intent.getAction())) {
            ReconcileJob.now(context, false);
            setResultData("started");
            return;
        }
        PendingResult pending = goAsync();      // the answer will come from the other thread
        app.worker.execute(() -> {
            String answer;
            try {
                answer = Plan.build(Policy.load(context), Inventory.read(context)).toString();
            } catch (Exception e) {
                answer = e.toString();
            }
            pending.setResultData(answer);
            pending.finish();
        });
    }
}
