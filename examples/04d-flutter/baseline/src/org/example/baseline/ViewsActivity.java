// ViewsActivity.java: the screen of lib/main.dart, made with the views of Android.
package org.example.baseline;

import android.app.Activity;
import android.os.Build;
import android.os.Bundle;
import android.view.Gravity;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

/** A text and a button, in Java, without a layout file. */
public class ViewsActivity extends Activity {
    private int count;

    /** Builds the tree of views; HWUI draws it. */
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        TextView text = new TextView(this);
        text.setText(Build.MODEL + ", Android " + Build.VERSION.RELEASE + "\ncount: 0");
        text.setTextSize(18);
        Button add = new Button(this);
        add.setText("Add");
        add.setOnClickListener(v -> text.setText("count: " + ++count));
        LinearLayout column = new LinearLayout(this);
        column.setOrientation(LinearLayout.VERTICAL);
        column.setGravity(Gravity.CENTER);
        column.addView(text);
        column.addView(add);
        setContentView(column);
    }
}
