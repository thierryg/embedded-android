/*
 * Inventory.java - what is on the device: one entry per package, read from PackageManager.
 */
package org.example.opal.apps;

import android.content.Context;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import java.util.HashMap;
import java.util.Map;

final class Inventory {
    /** The facts that the plan needs, and those that the screen shows. */
    record App(String name, String label, long version, String versionName,
               boolean system, boolean enabled, boolean suspended, boolean launchable) { }

    private Inventory() { }

    /* [snippet:read] */
    /** Read all the packages of the current user, disabled ones included. */
    static Map<String, App> read(Context context) {
        PackageManager manager = context.getPackageManager();
        Map<String, App> apps = new HashMap<>();
        for (PackageInfo info : manager.getInstalledPackages(PackageManager.MATCH_DISABLED_COMPONENTS)) {
            ApplicationInfo app = info.applicationInfo;
            if (app == null) continue;      // an APEX without code
            boolean system = (app.flags & ApplicationInfo.FLAG_SYSTEM) != 0;
            boolean suspended = (app.flags & ApplicationInfo.FLAG_SUSPENDED) != 0;
            apps.put(info.packageName, new App(info.packageName, app.loadLabel(manager).toString(),
                    info.getLongVersionCode(), info.versionName, system, app.enabled, suspended,
                    manager.getLaunchIntentForPackage(info.packageName) != null));
        }
        return apps;
    }
    /* [/snippet] */
}
