/*
 * MainActivity.java - an activity that writes each callback of its lifecycle in the journal.
 */
package org.example.journal;

import android.app.Activity;
import android.os.Bundle;
import android.widget.TextView;

public class MainActivity extends Activity {
    private int count;

    /* [snippet:state] */
    /** Build the views. The bundle is not null when the system creates the activity again. */
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        setContentView(R.layout.main);
        count = state != null ? state.getInt("count") : getIntent().getIntExtra("count", 0);
        JournalProvider.log(this, "Activity.onCreate title=" + getTitle()
                + (state != null ? " restored=" + count : ""));
        findViewById(R.id.button).setOnClickListener(view -> {
            count++;
            show();
        });
        show();
    }

    /** Give the system the values to keep if it destroys the activity, or the whole process. */
    @Override
    protected void onSaveInstanceState(Bundle state) {
        super.onSaveInstanceState(state);
        state.putInt("count", count);
    }
    /* [/snippet] */

    /** Write the number of touches in the text view. */
    private void show() {
        TextView text = findViewById(R.id.count);
        text.setText(getString(R.string.count, count));
    }

    /** Visible. */
    @Override
    protected void onStart() {
        super.onStart();
        JournalProvider.log(this, "Activity.onStart");
    }

    /** In front, with the focus. */
    @Override
    protected void onResume() {
        super.onResume();
        JournalProvider.log(this, "Activity.onResume");
    }

    /** No longer in front, maybe still visible. */
    @Override
    protected void onPause() {
        super.onPause();
        JournalProvider.log(this, "Activity.onPause");
    }

    /** No longer visible: from now on, the process may be killed without any other call. */
    @Override
    protected void onStop() {
        super.onStop();
        JournalProvider.log(this, "Activity.onStop");
    }

    /** Finished, or destroyed because the configuration changed. */
    @Override
    protected void onDestroy() {
        super.onDestroy();
        JournalProvider.log(this, "Activity.onDestroy"
                + (isChangingConfigurations() ? " for a new configuration" : ""));
    }
}
