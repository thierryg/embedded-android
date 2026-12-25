/*
 * GreetingService.java - the library behind an interface: its code runs in this process only.
 */
package org.example.greeting.service;

import android.app.Service;
import android.content.Intent;
import android.os.IBinder;
import android.os.Process;
import org.example.greeting.Greeting;
import org.example.greeting.IGreeting;

/** Gives the interface IGreeting to the applications that hold the permission. */
public final class GreetingService extends Service {
    /** The methods run on the Binder threads of this process. */
    private final IGreeting.Stub mBinder = new IGreeting.Stub() {
        /** The version of the class that is in this package. */
        @Override
        public int version() {
            return Greeting.version();
        }

        /** A call that costs one Binder transaction. */
        @Override
        public String hello(String name) {
            return Greeting.hello(name);
        }

        /** Shows that the code is not in the process of the client. */
        @Override
        public String where() {
            return "process " + Process.myPid() + " of " + getPackageName();
        }
    };

    /** Called for the first client. */
    @Override
    public IBinder onBind(Intent intent) {
        return mBinder;
    }
}
