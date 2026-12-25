/*
 * UpdateController.java - the heart of the updater: a state machine in front of update_engine.
 *
 * update_engine is a daemon. It downloads, writes, and verifies without us, and goes on if this process
 * is killed. Two rules follow from this:
 *
 *   1. The daemon is the source of truth. When we connect, it sends its state at once, and we
 *      adopt it. We only store what it does not know: the offer, and the slot that we came from.
 *   2. All the fields are read and written on the main thread. The callbacks of the daemon arrive there
 *      (bind() receives a Handler), and the network thread posts its result there. No lock is needed.
 */
package org.example.opal.updater;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.BatteryManager;
import android.os.Handler;
import android.os.Looper;
import android.os.PersistableBundle;
import android.os.PowerManager;
import android.os.SystemProperties;
import android.os.SystemUpdateManager;
import android.os.UpdateEngine;
import android.os.UpdateEngine.ErrorCodeConstants;
import android.os.UpdateEngine.UpdateStatusConstants;
import android.os.UpdateEngineCallback;
import android.util.Log;
import java.io.IOException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONException;

final class UpdateController extends UpdateEngineCallback {
    static final String TAG = "OpalUpdater";

    /** Where we are, from the point of view of the user. */
    enum State { IDLE, CHECKING, AVAILABLE, INSTALLING, PAUSED, REBOOT_NEEDED, FAILED }

    /** Somebody who draws the state: the activity, when it is visible. */
    interface Listener { void onChanged(); }

    private static final int USER_CANCELED = 48;        // ErrorCode::kUserCanceled, not in the API
    private static final int MIN_BATTERY = 30;          // percent, to restart without a charger

    private final Context context;
    private final SharedPreferences saved;
    private final Handler main = new Handler(Looper.getMainLooper());
    private final ExecutorService network = Executors.newSingleThreadExecutor();
    private final UpdateEngine engine = new UpdateEngine();

    private State state;
    private String message;     // the detail shown under the state
    private int percent;
    private Release release;    // the offer, or null
    private Listener listener;

    /** Restore what the previous process knew. */
    UpdateController(Context application) {
        // Storage available before the first unlock (Direct Boot).
        context = application.createDeviceProtectedStorageContext();
        saved = context.getSharedPreferences("updater", Context.MODE_PRIVATE);
        state = State.valueOf(saved.getString("state", State.IDLE.name()));
        message = saved.getString("message", "");
        if (state == State.CHECKING) state = State.IDLE;        // that request died with the process
        String json = saved.getString("release", null);
        try {
            if (json != null) release = new Release(json);
        } catch (JSONException e) {
            state = State.IDLE;
        }
    }

    /** Connect to the daemon: from now on it calls onStatusUpdate() at each change, and once now. */
    void connect() {
        if (!engine.bind(this, main)) Log.e(TAG, "update_engine does not answer");
    }

    /* [snippet:check] */
    /** Ask the server for an update. "done" runs at the end, whatever the result. */
    void check(String url, Runnable done) {
        if (state == State.CHECKING || state == State.INSTALLING || state == State.REBOOT_NEEDED) {
            done.run();
            return;
        }
        set(State.CHECKING, url);
        network.execute(() -> {
            Release found = null;
            String problem;
            try {
                found = Release.download(url);
                problem = found.reject();
            } catch (IOException | JSONException e) {
                problem = "no answer: " + e.getMessage();
            }
            Release offer = problem == null ? found : null;
            String text = problem;
            main.post(() -> {       // back to the thread that owns the fields
                release = offer;
                if (offer == null) set(State.IDLE, text);
                else set(State.AVAILABLE, "version " + offer.version + ", " + (offer.size >> 20) + " MB");
                done.run();
            });
        });
    }
    /* [/snippet] */

    /* [snippet:apply] */
    /** Start the installation, or continue it: update_engine remembers the last complete operation. */
    void apply() {
        if (release == null || state == State.INSTALLING || state == State.REBOOT_NEEDED) return;
        saved.edit().putString("fromSlot", currentSlot()).apply();
        set(State.INSTALLING, "starting");
        try {
            engine.applyPayload(release.url, release.offset, release.size, release.headers);
        } catch (RuntimeException e) {      // the errors of the daemon: busy, or waiting for a restart
            set(State.FAILED, "update_engine refuses: " + e.getMessage());
        }
    }

    /** Stop writing. The daemon remembers the last complete operation, even across a restart of the device. */
    void pause() {
        if (state != State.INSTALLING) return;
        set(State.PAUSED, "stopped at " + percent + "%");
        engine.cancel();
    }
    /* [/snippet] */

    /** Forget the offer, and what has been written of it. */
    void discard() {
        try {
            if (state == State.INSTALLING) engine.cancel();
            else engine.resetStatus();      // after REBOOT_NEEDED, the active slot becomes ours again
        } catch (RuntimeException e) {
            Log.w(TAG, "nothing to discard: " + e.getMessage());
        }
        release = null;
        saved.edit().remove("fromSlot").apply();
        set(State.IDLE, "discarded");
    }

    /* [snippet:callbacks] */
    /** The daemon reports its status: when we connect, then at each step. */
    @Override
    public void onStatusUpdate(int status, float fraction) {
        percent = Math.round(fraction * 100);
        switch (status) {
            case UpdateStatusConstants.UPDATED_NEED_REBOOT -> set(State.REBOOT_NEEDED, "restart to finish");
            case UpdateStatusConstants.DOWNLOADING -> working("downloading and writing");
            case UpdateStatusConstants.VERIFYING -> working("verifying the partitions");
            case UpdateStatusConstants.FINALIZING -> working("finalizing");
            case UpdateStatusConstants.IDLE -> {
                // We believed that it was working: the device has restarted in the middle.
                if (state == State.INSTALLING && !message.equals("starting"))
                    set(State.PAUSED, "interrupted");
                // The update has booted, or has been forgotten by somebody else.
                if (state == State.REBOOT_NEEDED) finishUpdate();
            }
            default -> { }      // checking, reporting: short steps without interest for the user
        }
    }

    /**
     * The daemon has finished: well, badly, or because we asked for it. After a restart, the end of the
     * merge of the snapshots arrives here too, with the same SUCCESS: it does not concern an installation.
     */
    @Override
    public void onPayloadApplicationComplete(int error) {
        if (state != State.INSTALLING) return;
        switch (error) {
            case ErrorCodeConstants.SUCCESS, ErrorCodeConstants.UPDATED_BUT_NOT_ACTIVE ->
                set(State.REBOOT_NEEDED, "restart to finish");
            case USER_CANCELED -> { }       // pause() or discard() have already set the state
            default -> set(State.FAILED, explain(error));
        }
    }
    /* [/snippet] */

    /** Record progress, unless the user has just asked for a pause. */
    private void working(String step) {
        if (state != State.PAUSED && state != State.IDLE) set(State.INSTALLING, step);
        else if (state == State.IDLE) engineBusyWithoutUs();
    }

    /** Somebody else (adb, another client) has started an update: show it, but do not own it. */
    private void engineBusyWithoutUs() {
        Log.i(TAG, "update_engine works for another client");
    }

    /* [snippet:finish] */
    /**
     * Decide whether the update has worked, after a restart. The bootloader returns to the old slot when
     * the new one does not start: the only proof of success is that the running slot has changed.
     */
    void finishUpdate() {
        String from = saved.getString("fromSlot", null);
        if (state != State.REBOOT_NEEDED || from == null) return;
        boolean moved = !from.equals(currentSlot());
        String version = release == null ? "?" : release.version;
        saved.edit().remove("fromSlot").apply();
        if (moved) release = null;      // else keep the offer, to try again
        set(moved ? State.IDLE : State.FAILED, moved
                ? "version " + version + " installed, now running from slot " + currentSlot()
                : "version " + version + " did not start: the device returned to slot " + from);
    }
    /* [/snippet] */

    /* [snippet:reboot] */
    /** Restart into the new slot, if the battery can support it. */
    void reboot() {
        if (state != State.REBOOT_NEEDED) return;
        BatteryManager battery = context.getSystemService(BatteryManager.class);
        int level = battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY);
        if (level < MIN_BATTERY && !battery.isCharging()) {
            set(state, "connect the charger first: battery at " + level + "%");
            return;
        }
        context.getSystemService(PowerManager.class).reboot("ota");     // sys.boot.reason=reboot,ota
    }
    /* [/snippet] */

    /** Change the state: save it, publish it, draw it. */
    private void set(State next, String text) {
        boolean changed = next != state;
        if (changed || !text.equals(message)) Log.i(TAG, state + " -> " + next + ": " + text);
        state = next;
        message = text;
        saved.edit().putString("state", state.name()).putString("message", message)
                .putString("release", release == null ? null : release.json).apply();
        if (changed) {
            publish();
            announce();
        }
        if (listener != null) listener.onChanged();
    }

    /** Tell the framework: a device policy controller may be waiting for the update. */
    private void publish() {
        PersistableBundle info = new PersistableBundle();
        info.putInt(SystemUpdateManager.KEY_STATUS, switch (state) {
            case AVAILABLE, PAUSED -> SystemUpdateManager.STATUS_WAITING_DOWNLOAD;
            case INSTALLING -> SystemUpdateManager.STATUS_IN_PROGRESS;
            case REBOOT_NEEDED -> SystemUpdateManager.STATUS_WAITING_REBOOT;
            default -> SystemUpdateManager.STATUS_IDLE;
        });
        if (release != null) {
            info.putString(SystemUpdateManager.KEY_TITLE, release.version);
            info.putString(SystemUpdateManager.KEY_TARGET_SECURITY_PATCH_LEVEL, release.securityPatch);
        }
        SystemUpdateManager manager = context.getSystemService(SystemUpdateManager.class);
        if (manager != null) manager.updateSystemUpdateInfo(info);
    }

    /** A notification, only when the user has something to decide. */
    private void announce() {
        NotificationManager manager = context.getSystemService(NotificationManager.class);
        if (state != State.AVAILABLE && state != State.REBOOT_NEEDED) {
            manager.cancel(1);
            return;
        }
        manager.createNotificationChannel(new NotificationChannel("updates",
                context.getText(R.string.channel), NotificationManager.IMPORTANCE_DEFAULT));
        PendingIntent open = PendingIntent.getActivity(context, 0,
                new Intent(context, MainActivity.class), PendingIntent.FLAG_IMMUTABLE);
        manager.notify(1, new Notification.Builder(context, "updates").setSmallIcon(R.drawable.icon)
                .setContentTitle(context.getText(R.string.app)).setContentText(message)
                .setContentIntent(open).setAutoCancel(true).build());
    }

    /** Translate the codes that a server or a factory can cause. */
    private static String explain(int error) {
        return switch (error) {
            case ErrorCodeConstants.DOWNLOAD_TRANSFER_ERROR -> "the download failed (network, address)";
            case ErrorCodeConstants.PAYLOAD_HASH_MISMATCH_ERROR,
                 ErrorCodeConstants.PAYLOAD_SIZE_MISMATCH_ERROR -> "the payload is not the one announced";
            case ErrorCodeConstants.DOWNLOAD_PAYLOAD_VERIFICATION_ERROR -> "the signature is not ours";
            case ErrorCodeConstants.PAYLOAD_TIMESTAMP_ERROR -> "the payload is older than the system";
            case ErrorCodeConstants.NOT_ENOUGH_SPACE -> "not enough space in /data for the snapshots";
            case ErrorCodeConstants.DEVICE_CORRUPTED -> "a partition of the device is damaged";
            default -> "update_engine";
        } + " (error " + error + ")";
    }

    /** Return the suffix of the running slot, "_a" or "_b". */
    static String currentSlot() {
        return SystemProperties.get("ro.boot.slot_suffix");
    }

    // What the activity needs to draw.
    void setListener(Listener l) { listener = l; }
    State state() { return state; }
    String message() { return message; }
    int percent() { return percent; }
    Release release() { return release; }

    /** One line for the scripts. */
    @Override
    public String toString() {
        return "state=" + state + " percent=" + percent + " slot=" + currentSlot()
                + " release=" + (release == null ? "none" : release.version) + " message=" + message;
    }
}
