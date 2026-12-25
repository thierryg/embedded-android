/*
 * PokeReceiver.java - a broadcast receiver of the manifest: the system starts the process for it.
 */
package org.example.journal;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

public class PokeReceiver extends BroadcastReceiver {
    /** Runs in the main thread, and must return quickly: the object does not live longer. */
    @Override
    public void onReceive(Context context, Intent intent) {
        JournalProvider.log(context, "Receiver.onReceive " + intent.getStringExtra("text"));
    }
}
