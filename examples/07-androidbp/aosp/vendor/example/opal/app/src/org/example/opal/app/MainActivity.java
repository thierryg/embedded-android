/* MainActivity.java - shows the default color of the product, which an overlay can replace */
package org.example.opal.app;

import android.app.Activity;
import android.os.Bundle;
import android.widget.TextView;

import org.example.opal.colors.Colors;
import org.example.opal.settings.R;

/** The only screen of the application. */
public class MainActivity extends Activity {
    /** Write the color as text, on a background of this color. */
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        int color = getResources().getColor(R.color.default_led, getTheme());
        TextView view = new TextView(this);
        view.setText(Colors.toHex(color));
        view.setBackgroundColor(color);
        setContentView(view);
    }
}
