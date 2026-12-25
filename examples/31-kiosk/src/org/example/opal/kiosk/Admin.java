/*
 * Admin.java - the device policy controller: it turns an ordinary device into a kiosk.
 */
package org.example.opal.kiosk;

import android.app.admin.DeviceAdminReceiver;
import android.app.admin.DevicePolicyManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.os.UserManager;
import android.util.Log;

/** The component that the command "dpm set-device-owner" names. */
public class Admin extends DeviceAdminReceiver {
    static final String TAG = "OpalKiosk";

    // [snippet:policy]
    /** Applies the policy; does nothing when we do not own the device. */
    static boolean apply(Context context) {
        DevicePolicyManager dpm = context.getSystemService(DevicePolicyManager.class);
        ComponentName admin = new ComponentName(context, Admin.class);
        String self = context.getPackageName();
        if (!dpm.isDeviceOwnerApp(self)) return false;

        // Which packages may enter lock task mode, and what stays visible in it.
        dpm.setLockTaskPackages(admin, new String[] {self});
        dpm.setLockTaskFeatures(admin, DevicePolicyManager.LOCK_TASK_FEATURE_SYSTEM_INFO);

        // We are the home screen, without a question to the user.
        IntentFilter home = new IntentFilter(Intent.ACTION_MAIN);
        home.addCategory(Intent.CATEGORY_HOME);
        home.addCategory(Intent.CATEGORY_DEFAULT);
        dpm.addPersistentPreferredActivity(admin, home, new ComponentName(context, KioskActivity.class));

        // No lock screen, no way out by the notification shade or a restart.
        dpm.setKeyguardDisabled(admin, true);
        dpm.setStatusBarDisabled(admin, true);
        for (String restriction : new String[] {
                UserManager.DISALLOW_SAFE_BOOT, UserManager.DISALLOW_FACTORY_RESET,
                UserManager.DISALLOW_ADD_USER, UserManager.DISALLOW_MOUNT_PHYSICAL_MEDIA}) {
            dpm.addUserRestriction(admin, restriction);
        }
        return true;
    }
    // [/snippet]

    /** We became an administrator or the owner. */
    @Override
    public void onEnabled(Context context, Intent intent) {
        Log.i(TAG, "enabled, owner " + apply(context));
    }
}
