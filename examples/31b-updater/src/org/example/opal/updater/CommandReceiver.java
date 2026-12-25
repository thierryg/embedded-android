/*
 * CommandReceiver.java - drive the updater from a script:
 *
 *   adb shell am broadcast -n org.example.opal.updater/.CommandReceiver -a STATE
 *   adb shell am broadcast -n org.example.opal.updater/.CommandReceiver -a CHECK --es url http://...
 *   actions: STATE CHECK APPLY PAUSE DISCARD REBOOT
 *
 * "am broadcast" prints the result of the receiver, which is the state after the command.
 */
package org.example.opal.updater;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

public class CommandReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        UpdateController controller = UpdaterApplication.controller(context);
        String url = intent.getStringExtra("url");
        switch (String.valueOf(intent.getAction())) {
            case "CHECK" -> controller.check(url != null ? url : context.getString(R.string.server), () -> { });
            case "APPLY" -> controller.apply();
            case "PAUSE" -> controller.pause();
            case "DISCARD" -> controller.discard();
            case "REBOOT" -> controller.reboot();
            default -> { }
        }
        setResultData(controller.toString());
    }
}
