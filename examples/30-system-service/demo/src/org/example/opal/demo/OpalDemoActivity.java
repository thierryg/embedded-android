/*
 * OpalDemoActivity.java - an application that uses the opal service through its public API. The
 * extra "level" of the intent is the level to set; everything shown is also written to the log.
 */
package org.example.opal.demo;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import android.widget.TextView;
import org.example.opal.OpalManager;

/** Shows the level, changes it, and follows its changes. */
public final class OpalDemoActivity extends Activity {
    private static final String TAG = "OpalDemo";
    private TextView mText;
    private OpalManager mOpal;
    private final OpalManager.OnLevelChangedListener mListener = level -> show("event " + level);

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        mText = new TextView(this);
        mText.setTextSize(20);
        setContentView(mText);
        mOpal = OpalManager.get();
        if (mOpal == null) {
            show("no opal service on this product");
            return;
        }
        mOpal.addOnLevelChangedListener(getMainExecutor(), mListener);
        show("level " + mOpal.getLevel());
        try {
            mOpal.setLevel(getIntent().getIntExtra("level", 42));
            show("now " + mOpal.getLevel());
        } catch (SecurityException e) {
            show("refused: " + e.getMessage());
        }
    }

    @Override
    protected void onDestroy() {
        if (mOpal != null) mOpal.removeOnLevelChangedListener(mListener);
        super.onDestroy();
    }

    /** Adds a line to the screen and to the log. */
    private void show(String line) {
        Log.i(TAG, line);
        mText.append(line + "\n");
    }
}
