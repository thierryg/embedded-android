/*
 * SlowActivity.java - an application that starts slowly for three different reasons.
 */
package org.example.opal.trace;

import android.app.Activity;
import android.os.Bundle;
import android.os.SystemClock;
import android.os.Trace;
import android.provider.Settings;
import android.widget.TextView;

public class SlowActivity extends Activity {
    // [snippet:sections]
    /** Work: the processor calculates. */
    private int decode() {
        Trace.beginSection("opal:decode");
        int sum = 0;
        for (int i = 0; i < 60_000_000; i++) sum = sum * 31 + (i ^ (sum >>> 7));
        Trace.endSection();
        return sum;
    }

    /** Wait: the thread sleeps, as it would for a slow device. */
    private void waitForDevice() {
        Trace.beginSection("opal:waitForDevice");
        SystemClock.sleep(Settings.Global.getInt(getContentResolver(), "opal_wait_ms", 150));
        Trace.endSection();
    }

    /** Ask: many small requests to another process. */
    private int readSettings() {
        Trace.beginSection("opal:readSettings");
        int found = 0;
        for (int i = 0; i < 100; i++) {
            if (getPackageManager().hasSystemFeature("org.example.feature" + i)) found++;
            if (Settings.Global.getString(getContentResolver(), "opal_missing_" + i) != null) found++;
        }
        Trace.endSection();
        return found;
    }
    // [/snippet]

    /** Create the screen after the three slow operations, all in the main thread. */
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        int sum = decode();
        waitForDevice();
        int found = readSettings();
        TextView view = new TextView(this);
        view.setText("decoded " + sum + ", settings " + found);
        setContentView(view);
        reportFullyDrawn();
    }
}
