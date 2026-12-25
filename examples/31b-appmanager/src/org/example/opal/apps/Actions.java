/*
 * Actions.java - execute one step. Every method blocks: call them from a background thread.
 */
package org.example.opal.apps;

import android.app.ActivityManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.IntentSender;
import android.content.pm.PackageInstaller;
import android.content.pm.PackageManager;
import android.content.pm.SuspendDialogInfo;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.URL;
import java.security.DigestInputStream;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import java.util.UUID;
import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.TimeUnit;

final class Actions {
    private static final File PRODUCT_REPOSITORY = new File("/product/opal/apps");

    private final Context context;
    private final PackageManager packages;
    private final PackageInstaller installer;

    Actions(Context context) {
        this.context = context;
        packages = context.getPackageManager();
        installer = packages.getPackageInstaller();
    }

    /** Execute a step, or throw an exception that says why it failed. */
    void run(Plan.Step step) throws IOException, InterruptedException {
        String name = step.rule().name();
        switch (step.kind()) {
            case INSTALL, UPDATE -> install(step.rule());
            case UNINSTALL -> uninstall(name);
            case ENABLE -> enable(name, true);
            case DISABLE -> enable(name, false);
            case SUSPEND -> suspend(name, true);
            case RESUME -> suspend(name, false);
        }
    }

    /* [snippet:install] */
    /** Install a package without any question to the user (permission INSTALL_PACKAGES). */
    private void install(Policy.Rule rule) throws IOException, InterruptedException {
        PackageInstaller.SessionParams params =
                new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL);
        params.setAppPackageName(rule.name());      // the session fails if the APK is another one
        params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED);
        params.setInstallReason(PackageManager.INSTALL_REASON_POLICY);
        int id = installer.createSession(params);
        try (PackageInstaller.Session session = installer.openSession(id)) {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            try (InputStream in = new DigestInputStream(open(rule.source()), digest);
                 OutputStream out = session.openWrite("base.apk", 0, -1)) {
                in.transferTo(out);
                session.fsync(out);
            }
            // The signature of the APK proves who made it, this value proves that it is the file we want.
            String found = HexFormat.of().formatHex(digest.digest());
            if (!rule.sha256().isEmpty() && !rule.sha256().equalsIgnoreCase(found))
                throw new IOException("SHA-256 is " + found);
            await(session::commit);
        } catch (IOException | RuntimeException e) {
            abandon(id);
            throw e;
        } catch (NoSuchAlgorithmException e) {
            throw new AssertionError(e);        // SHA-256 is mandatory on Android
        }
    }
    /* [/snippet] */

    /** Give up a session that was not committed; one that was is already closed. */
    private void abandon(int id) {
        try {
            installer.abandonSession(id);
        } catch (RuntimeException e) {
            // already gone
        }
    }

    /** Open the APK: from the network, from our files, or from the image. */
    private InputStream open(String source) throws IOException {
        if (source.startsWith("https://") || source.startsWith("http://")) return new URL(source).openStream();
        if (source.isEmpty() || source.contains("/")) throw new IOException("bad source: " + source);
        File file = new File(context.getFilesDir(), "repository/" + source);
        return new FileInputStream(file.exists() ? file : new File(PRODUCT_REPOSITORY, source));
    }

    /** Remove a package and its data. */
    void uninstall(String name) throws IOException, InterruptedException {
        await(sender -> installer.uninstall(name, sender));
    }

    /* [snippet:await] */
    /** An operation of PackageInstaller, which announces its end to an IntentSender. */
    interface Operation { void start(IntentSender sender) throws IOException; }

    /**
     * Start an operation and wait for its end. The answer is a broadcast: a receiver with a unique
     * action, closed to other applications, passes it from the main thread to this one.
     */
    private void await(Operation operation) throws IOException, InterruptedException {
        String action = context.getPackageName() + ".DONE." + UUID.randomUUID();
        BlockingQueue<Intent> answer = new ArrayBlockingQueue<>(1);
        BroadcastReceiver receiver = new BroadcastReceiver() {
            @Override
            public void onReceive(Context c, Intent intent) { answer.offer(intent); }
        };
        context.registerReceiver(receiver, new IntentFilter(action), Context.RECEIVER_NOT_EXPORTED);
        try {
            // MUTABLE: the installer adds the status. Explicit package: nobody else can receive it.
            PendingIntent pending = PendingIntent.getBroadcast(context, 0,
                    new Intent(action).setPackage(context.getPackageName()),
                    PendingIntent.FLAG_MUTABLE | PendingIntent.FLAG_ONE_SHOT);
            operation.start(pending.getIntentSender());
            Intent result = answer.poll(120, TimeUnit.SECONDS);
            if (result == null) throw new IOException("no answer from the installer");
            int status = result.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE);
            if (status == PackageInstaller.STATUS_PENDING_USER_ACTION)
                throw new IOException("the system wants to ask the user: a permission is missing");
            if (status != PackageInstaller.STATUS_SUCCESS)
                throw new IOException(result.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE));
        } finally {
            context.unregisterReceiver(receiver);
        }
    }
    /* [/snippet] */

    /** Disable a package: it disappears from the launcher and cannot run; its data stay. */
    void enable(String name, boolean enabled) {
        packages.setApplicationEnabledSetting(name, enabled
                ? PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
                : PackageManager.COMPONENT_ENABLED_STATE_DISABLED_USER, 0);
    }

    /** Suspend a package: it stays visible, gray, and a dialog explains why it does not open. */
    private void suspend(String name, boolean suspended) throws IOException {
        SuspendDialogInfo dialog = new SuspendDialogInfo.Builder()
                .setMessage("Not available on this device.").build();
        String[] failed = packages.setPackagesSuspended(new String[] {name}, suspended, null, null, dialog);
        if (failed.length > 0) throw new IOException("the system refuses to suspend it");
    }

    /** Kill all the processes of a package; it receives nothing more until the user opens it. */
    void forceStop(String name) {
        context.getSystemService(ActivityManager.class).forceStopPackage(name);
    }
}
