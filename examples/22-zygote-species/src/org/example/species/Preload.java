// Preload.java - runs once, in the zygote of the application, before any service exists.
package org.example.species;

import android.app.ZygotePreload;
import android.content.pm.ApplicationInfo;
import android.os.Process;

public class Preload implements ZygotePreload {
    /** The process that did the preload; 0 in a process that does not come from that zygote. */
    static int pid;

    /** Called by AppZygoteInit. A real program loads its big library or its tables here. */
    @Override
    public void doPreload(ApplicationInfo appInfo) {
        pid = Process.myPid();
    }
}
