/*
 * JournalApplication.java - the object that lives as long as the process, one per process.
 */
package org.example.journal;

import android.app.Application;

public class JournalApplication extends Application {
    /** The first code of the application in a process, except for the providers. */
    @Override
    public void onCreate() {
        super.onCreate();
        JournalProvider.log(this, "Application.onCreate");
    }
}
