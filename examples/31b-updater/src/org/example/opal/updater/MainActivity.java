/*
 * MainActivity.java - draw the state of the controller, and send it the wishes of the user.
 *
 * The activity decides nothing and keeps nothing: it can be destroyed at any time, by a rotation or by a
 * lack of memory, without any consequence for the update.
 */
package org.example.opal.updater;

import android.app.Activity;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.widget.Button;
import android.widget.ProgressBar;
import android.widget.TextView;

public class MainActivity extends Activity {
    private UpdateController controller;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        setContentView(R.layout.main);
        controller = UpdaterApplication.controller(this);
        findViewById(R.id.action).setOnClickListener(v -> act());
        findViewById(R.id.discard).setOnClickListener(v -> controller.discard());
    }

    /** Listen only while the screen is visible. */
    @Override
    protected void onStart() {
        super.onStart();
        controller.setListener(this::draw);
        draw();
    }

    @Override
    protected void onStop() {
        controller.setListener(null);
        super.onStop();
    }

    /* [snippet:draw] */
    /** The single button does the only thing that makes sense in the present state. */
    private void act() {
        switch (controller.state()) {
            case IDLE -> controller.check(getString(R.string.server), () -> { });
            case AVAILABLE, PAUSED, FAILED -> controller.apply();
            case INSTALLING -> controller.pause();
            case REBOOT_NEEDED -> controller.reboot();
            default -> { }
        }
    }

    /** Draw everything from the state: no other method touches the views. */
    private void draw() {
        UpdateController.State state = controller.state();
        Release offer = controller.release();
        text(R.id.installed, getString(R.string.installed, Build.VERSION.RELEASE,
                Build.VERSION.INCREMENTAL, Build.VERSION.SECURITY_PATCH, UpdateController.currentSlot()));
        text(R.id.state, state.name().replace('_', ' ').toLowerCase());
        text(R.id.message, controller.message());
        text(R.id.notes, offer == null ? "" : offer.notes);
        ProgressBar bar = findViewById(R.id.progress);
        bar.setVisibility(state == UpdateController.State.INSTALLING ? View.VISIBLE : View.INVISIBLE);
        bar.setProgress(controller.percent(), true);
        Button action = findViewById(R.id.action);
        action.setText(switch (state) {
            case IDLE, CHECKING -> R.string.check;
            case AVAILABLE, FAILED -> offer == null ? R.string.check : R.string.install;
            case INSTALLING -> R.string.pause;
            case PAUSED -> R.string.resume;
            case REBOOT_NEEDED -> R.string.restart;
        });
        action.setEnabled(state != UpdateController.State.CHECKING);
        findViewById(R.id.discard).setVisibility(offer == null ? View.GONE : View.VISIBLE);
    }
    /* [/snippet] */

    /** Set the text of a view. */
    private void text(int id, String value) {
        ((TextView) findViewById(id)).setText(value);
    }
}
