/*
 * MainActivity.java - the list of applications, with the rule of the policy and the possible actions.
 */
package org.example.opal.apps;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;
import android.util.Log;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ArrayAdapter;
import android.widget.ImageView;
import android.widget.ListView;
import android.widget.TextView;
import android.widget.Toast;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.concurrent.Callable;

public class MainActivity extends Activity {
    private AppsApplication app;
    private Policy policy;
    private final List<Inventory.App> rows = new ArrayList<>();
    private ArrayAdapter<Inventory.App> adapter;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        setContentView(R.layout.main);
        app = AppsApplication.of(this);
        adapter = new ArrayAdapter<>(this, R.layout.row, R.id.label, rows) {
            @Override
            public View getView(int position, View old, ViewGroup parent) {
                return fill(super.getView(position, old, parent), rows.get(position));
            }
        };
        ListView list = findViewById(R.id.list);
        list.setAdapter(adapter);
        list.setOnItemClickListener((parent, view, position, id) -> choose(rows.get(position)));
        findViewById(R.id.apply).setOnClickListener(v -> background(app.reconciler()::run));
    }

    @Override
    protected void onStart() {
        super.onStart();
        app.setListener(this::reload);
        reload();
    }

    @Override
    protected void onStop() {
        app.setListener(null);
        super.onStop();
    }

    /* [snippet:reload] */
    /** Read the inventory on the worker thread, then draw on the main thread. */
    private void reload() {
        app.worker.execute(() -> {
            List<Inventory.App> found = new ArrayList<>(Inventory.read(this).values());
            Policy read = null;
            try {
                read = Policy.load(this);
            } catch (Exception e) {
                Log.e(Reconciler.TAG, "policy refused: " + e.getMessage());
            }
            Policy now = read;
            // Those that the policy or the user knows; the rest is the machinery of the system.
            found.removeIf(a -> !a.launchable() && a.system() && (now == null || now.ruleOf(a.name()) == null));
            found.sort(Comparator.comparing(a -> a.label().toLowerCase()));
            runOnUiThread(() -> {
                policy = now;
                rows.clear();
                rows.addAll(found);
                adapter.notifyDataSetChanged();
                ((TextView) findViewById(R.id.summary)).setText(
                        found.size() + " applications. Policy: " + app.reconciler().report());
            });
        });
    }
    /* [/snippet] */

    /** Fill one row of the list. */
    private View fill(View row, Inventory.App a) {
        ((TextView) row.findViewById(R.id.label)).setText(a.label());
        Policy.Rule rule = policy == null ? null : policy.ruleOf(a.name());
        String details = a.name() + "  " + a.versionName();
        if (a.system()) details += ", system";
        if (!a.enabled()) details += ", disabled";
        if (a.suspended()) details += ", suspended";
        if (rule != null) details += "  [" + rule.wish().name().toLowerCase() + "]";
        ((TextView) row.findViewById(R.id.details)).setText(details);
        try {
            ((ImageView) row.findViewById(R.id.icon)).setImageDrawable(
                    getPackageManager().getApplicationIcon(a.name()));
        } catch (android.content.pm.PackageManager.NameNotFoundException e) {
            ((ImageView) row.findViewById(R.id.icon)).setImageDrawable(null);   // removed just now
        }
        return row;
    }

    /** Offer the actions that make sense for this application. */
    private void choose(Inventory.App a) {
        Actions actions = new Actions(this);
        List<String> labels = new ArrayList<>();
        List<Callable<?>> work = new ArrayList<>();
        if (a.launchable()) {
            labels.add(getString(R.string.open));
            work.add(() -> { startActivity(getPackageManager().getLaunchIntentForPackage(a.name())); return null; });
        }
        labels.add(getString(R.string.stop));
        work.add(() -> { actions.forceStop(a.name()); return null; });
        labels.add(getString(a.enabled() ? R.string.disable : R.string.enable));
        work.add(() -> { actions.enable(a.name(), !a.enabled()); return null; });
        if (!a.system()) {
            labels.add(getString(R.string.uninstall));
            work.add(() -> { actions.uninstall(a.name()); return null; });
        }
        new AlertDialog.Builder(this).setTitle(a.label())
                .setItems(labels.toArray(new String[0]), (dialog, which) -> background(work.get(which)))
                .show();
    }

    /** Execute an action without blocking the screen; show its error, if any. */
    private void background(Callable<?> action) {
        app.worker.execute(() -> {
            try {
                action.call();
            } catch (Exception e) {
                runOnUiThread(() -> Toast.makeText(this, e.getMessage(), Toast.LENGTH_LONG).show());
            }
            reload();
        });
    }
}
