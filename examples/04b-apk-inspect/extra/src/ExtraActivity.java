/* ExtraActivity.java - the only class of the feature module. */
package org.example.sample.extra;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;

/** Shows which loader has the class: that of the base, to which the split adds its DEX. */
public class ExtraActivity extends Activity {
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        Log.i("extra", "loaded by " + getClass().getClassLoader());
        finish();
    }
}
