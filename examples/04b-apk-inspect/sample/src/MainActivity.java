/*
 * MainActivity.java - the code of the sample: it shows one layout.
 */
package org.example.sample;

import android.app.Activity;
import android.os.Bundle;

/** The only component. */
public final class MainActivity extends Activity {
    /** The identifiers of R come from aapt2. */
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        setContentView(R.layout.main);
    }
}
