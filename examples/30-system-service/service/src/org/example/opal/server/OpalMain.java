/*
 * OpalMain.java - run the service in a process of its own, started with app_process: nothing to
 * install, for the first tests. "OpalMain client" plays the application.
 *
 *   CLASSPATH=opal.jar app_process /system/bin org.example.opal.server.OpalMain [client LEVEL]
 */
package org.example.opal.server;

import android.os.Binder;
import android.os.Looper;
import android.os.ServiceManager;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import org.example.opal.OpalManager;

/** Entry point of the tests without system_server. */
public final class OpalMain {
    /** An environment without Context: the level is not saved, only root and system may write. */
    private static final class TestInjector extends OpalServiceImpl.Injector {
        private int mSaved = 25;

        /** There is no Context in this process. */
        TestInjector() {
            super(null);
        }

        @Override
        void enforcePermission(String permission, String message) {
            int uid = Binder.getCallingUid();
            if (uid != 0 && uid != 1000) {
                throw new SecurityException(message + ": uid " + uid + " lacks " + permission);
            }
        }

        @Override
        int loadLevel(int defaultLevel) {
            return mSaved;
        }

        @Override
        void saveLevel(int level) {
            mSaved = level;
        }
    }

    /** Registers the service and waits for calls, or runs the client. */
    public static void main(String[] args) throws Exception {
        if (args.length == 2 && args[0].equals("client")) {
            client(Integer.parseInt(args[1]));
            System.exit(0);
        }
        Looper.prepareMainLooper();
        OpalServiceImpl service = new OpalServiceImpl(new TestInjector());
        service.restoreLevel();
        ServiceManager.addService(OpalManager.SERVICE, service);
        System.out.println("ready");
        Looper.loop();
    }

    /** Uses the public API: registers a listener, changes the level, waits for the event. */
    private static void client(int level) throws Exception {
        OpalManager opal = OpalManager.get();
        if (opal == null) {
            System.out.println("no opal service");
            return;
        }
        CountDownLatch done = new CountDownLatch(1);
        opal.addOnLevelChangedListener(Runnable::run, value -> {
            System.out.println("event: level " + value);
            done.countDown();
        });
        System.out.println("level " + opal.getLevel());
        opal.setLevel(level);
        System.out.println(done.await(5, TimeUnit.SECONDS) ? "event received" : "NO EVENT");
        System.out.println("level " + opal.getLevel());
    }
}
