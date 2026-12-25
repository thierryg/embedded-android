/*
 * KioskActivity.java - the only screen of the product.
 */
package org.example.opal.kiosk;

import android.app.Activity;
import android.app.ActivityManager;
import android.graphics.Color;
import android.os.Bundle;
import android.util.Log;
import android.view.Gravity;
import android.view.WindowInsets;
import android.widget.TextView;

/** Fills the screen and locks the device on itself. */
public class KioskActivity extends Activity {
    private TextView text;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        text = new TextView(this);
        text.setTextSize(28);
        text.setGravity(Gravity.CENTER);
        text.setTextColor(Color.WHITE);
        text.setBackgroundColor(Color.rgb(0x1f, 0x4e, 0x79));
        setContentView(text);
        text.getWindowInsetsController().hide(WindowInsets.Type.systemBars());
    }

    // [snippet:lock]
    /** Each time the activity is in front: apply the policy and pin the task. */
    @Override
    protected void onResume() {
        super.onResume();
        boolean owner = Admin.apply(this);
        if (owner && mode() == ActivityManager.LOCK_TASK_MODE_NONE) startLockTask();
        text.setText(owner ? "Opal kiosk" : "Opal kiosk\n(not the device owner)");
        Log.i(Admin.TAG, "resumed, owner " + owner);
    }

    /** NONE, PINNED (the user can leave) or LOCKED (they cannot). */
    private int mode() {
        return getSystemService(ActivityManager.class).getLockTaskModeState();
    }
    // [/snippet]
}
