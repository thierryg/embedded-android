/*
 * Reconciler.java - bring the device to the state of the policy: load, compare, act, report.
 */
package org.example.opal.apps;

import android.content.Context;
import android.content.Intent;
import android.util.Log;
import java.io.IOException;
import java.util.List;
import org.json.JSONException;

final class Reconciler {
    static final String TAG = "OpalApps";
    private final Context context;
    private volatile String report = "never executed";

    Reconciler(Context context) { this.context = context; }

    /* [snippet:run] */
    /**
     * Apply the policy. Return false if a step failed and may succeed later (no network, for example).
     * "synchronized": the job, the button, and a script may ask at the same moment.
     */
    synchronized boolean run() {
        int done = 0, failed = 0;
        try {
            List<Plan.Step> steps = Plan.build(Policy.load(context), Inventory.read(context));
            Actions actions = new Actions(context);
            for (Plan.Step step : steps) {
                try {
                    actions.run(step);
                    Log.i(TAG, "done: " + step);
                    done++;
                } catch (IOException | RuntimeException e) {    // one failure does not stop the others
                    Log.w(TAG, "failed: " + step + ": " + e.getMessage());
                    failed++;
                }
            }
        } catch (IOException | JSONException e) {
            Log.e(TAG, "policy refused: " + e.getMessage());
            report = "policy refused";
            return true;        // a new attempt would give the same result
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return false;
        }
        report = "done=" + done + " failed=" + failed;
        Log.i(TAG, "reconciled: " + report);
        return failed == 0;
    }
    /* [/snippet] */

    /** Start the applications that the policy wants at boot. */
    void autostart() {
        try {
            for (Policy.Rule rule : Policy.load(context).rules()) {
                Intent start = rule.autostart()
                        ? context.getPackageManager().getLaunchIntentForPackage(rule.name()) : null;
                if (start == null) continue;
                context.startActivity(start.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                Log.i(TAG, "started: " + rule.name());
            }
        } catch (IOException | JSONException e) {
            Log.e(TAG, "policy refused: " + e.getMessage());
        }
    }

    /** The result of the last execution. */
    String report() { return report; }
}
