/*
 * MainActivity.java - runs the probe in the ordinary process of the application, then starts a
 * service whose manifest entry says android:isolatedProcess="true".
 */
package org.example.sandbox;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;

public class MainActivity extends Activity {
    /** Called when the activity starts: "am start -n org.example.sandbox/.MainActivity". */
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        new Thread(() -> Probe.log("app", getFilesDir().getPath())).start();
        startService(new Intent(this, IsolatedService.class));
    }
}
