// Managed.java - a bound service that answers one transaction: who am I?
package org.example.species;

import android.app.Service;
import android.content.Intent;
import android.os.Binder;
import android.os.IBinder;
import android.os.Parcel;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

public class Managed extends Service {
    static final String DESCRIPTOR = "org.example.species.IWho";
    static final int WHO = IBinder.FIRST_CALL_TRANSACTION;

    /** Gives the binder that answers the transaction. */
    @Override
    public IBinder onBind(Intent intent) {
        return new Binder() {
            /** Writes "pid ppid uid rss preload" in the reply. */
            @Override
            protected boolean onTransact(int code, Parcel data, Parcel reply, int flags) {
                if (code != WHO) return false;
                data.enforceInterface(DESCRIPTOR);
                reply.writeString(status("Pid") + " " + status("PPid") + " " + status("Uid") + " "
                        + status("VmRSS") + " " + Preload.pid);
                return true;
            }
        };
    }

    /** Returns the first number of a line of /proc/self/status. */
    static String status(String name) {
        try {
            for (String line : Files.readAllLines(Path.of("/proc/self/status")))
                if (line.startsWith(name + ":")) return line.split("\\s+")[1];
        } catch (IOException e) {
            return "-1";
        }
        return "-1";
    }
}
