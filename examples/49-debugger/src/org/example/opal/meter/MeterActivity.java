/*
 * MeterActivity.java - shows the average of a few measurements, with an error in the calculation.
 */
package org.example.opal.meter;

import android.app.Activity;
import android.os.Bundle;
import android.widget.TextView;

public class MeterActivity extends Activity {
    private final int[] samples = {100, 120, 140, 160};
    private int sum;
    private int count;

    /** Add one measurement. */
    private void add(int value) {
        sum += value;
        count++;
    }

    /** Return the average of the measurements: 130 is expected. */
    private int average() {
        for (int i = 1; i < samples.length; i++) {      // the error: the first one is forgotten
            add(samples[i]);
        }
        return sum / count;
    }

    /** Create the screen and calculate. */
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        TextView view = new TextView(this);
        view.setText("average " + average());
        setContentView(view);
    }
}
