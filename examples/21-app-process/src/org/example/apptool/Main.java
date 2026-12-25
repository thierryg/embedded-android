/*
 * Main.java - a command line tool in Java that runs without any application.
 *
 *   CLASSPATH=/data/local/tmp/apptool.apk app_process /system/bin org.example.apptool.Main COMMAND
 *
 *   runtime          what the process is: user, class loaders, garbage collector, heap
 *   procs            processes of applications, asked to ActivityManager through Binder
 *   packages         number of packages, through a Context created without an application
 *   watch SECONDS    print each start, state change and end of a process: a small daemon
 *
 * app_process starts the same runtime as zygote does, then calls main() of the class. The
 * tool has the identity of its caller (the user "shell" from adb), hence its permissions, and the
 * restrictions on hidden interfaces, which zygote enables for applications, are not active.
 */
package org.example.apptool;

import android.app.ActivityManager;
import android.app.IProcessObserver;
import android.content.Context;
import android.os.Debug;
import android.os.IBinder;
import android.os.Looper;
import android.os.Process;
import android.os.SystemClock;
import android.util.SparseArray;
import java.lang.reflect.Method;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

/** The commands of the tool, one static method each. */
public class Main {
    private static long sStart;

    /** Call METHOD of the object or class TARGET: the hidden classes are not in android.jar. */
    private static Object call(Object target, String method, Object... args) throws Exception {
        Class<?> type = target instanceof Class ? (Class<?>) target : target.getClass();
        for (Method m : type.getMethods()) {
            if (m.getName().equals(method) && m.getParameterCount() == args.length) {
                return m.invoke(target, args);
            }
        }
        throw new NoSuchMethodException(type.getName() + "." + method);
    }

    // [snippet:binder]
    /** Return the proxy of the service ActivityManager: IActivityManager.Stub.asInterface(). */
    private static Object activityManager() throws Exception {
        IBinder binder = (IBinder) call(Class.forName("android.os.ServiceManager"),
                "getService", "activity");
        return call(Class.forName("android.app.IActivityManager$Stub"), "asInterface", binder);
    }

    /** Print the processes of the applications and their importance. */
    private static void procs() throws Exception {
        List<?> list = (List<?>) call(activityManager(), "getRunningAppProcesses");
        for (Object item : list) {
            var info = (ActivityManager.RunningAppProcessInfo) item;
            System.out.printf("%6d %7d %4d %s%n", info.pid, info.uid, info.importance, info.processName);
        }
        System.out.println(list.size() + " processes");
    }
    // [/snippet]

    // [snippet:context]
    /** Count the packages. ActivityThread.systemMain() gives a Context without an application. */
    private static void packages() throws Exception {
        Looper.prepareMainLooper();
        Object thread = call(Class.forName("android.app.ActivityThread"), "systemMain");
        Context context = (Context) call(thread, "getSystemContext");
        System.out.println(context.getPackageName() + ": "
                + context.getPackageManager().getInstalledPackages(0).size() + " packages");
    }
    // [/snippet]

    /** Time since the start of the process, from field 22 of /proc/self/stat (ticks of 10 ms). */
    private static long processAge() throws Exception {
        String stat = Files.readString(Path.of("/proc/self/stat"));
        String[] fields = stat.substring(stat.lastIndexOf(')') + 2).split(" ");
        return SystemClock.elapsedRealtime() - Long.parseLong(fields[19]) * 10;
    }

    /** Print the identity of the process and the state of its runtime. */
    private static void runtime() throws Exception {
        long age = processAge();
        String[] boot = System.getProperty("java.boot.class.path").split(":");
        Runtime rt = Runtime.getRuntime();
        System.out.println("uid " + Process.myUid() + ", pid " + Process.myPid()
                + ", main() about " + age + " ms after exec()");
        System.out.println("vm " + System.getProperty("java.vm.name") + " "
                + System.getProperty("java.vm.version") + ", java " + System.getProperty("java.version"));
        System.out.println("boot class path: " + boot.length + " jars, first " + boot[0]);
        System.out.println("class loader: " + Main.class.getClassLoader().getClass().getName());
        System.gc();
        System.out.println("heap: " + (rt.totalMemory() - rt.freeMemory()) / 1024 + " KB used, max "
                + rt.maxMemory() / (1024 * 1024) + " MB, collections " + Debug.getRuntimeStat("art.gc.gc-count"));
    }

    // [snippet:watch]
    /** Receives the calls of system_server, on a thread of the Binder pool of this process. */
    private static class Observer extends IProcessObserver.Stub {
        private final SparseArray<String> names = new SparseArray<>();

        /** Print one event with the time since the start of the tool. */
        private synchronized void event(int pid, String what) {
            System.out.printf("%6d ms  %6d %-28s %s%n", SystemClock.uptimeMillis() - sStart, pid,
                    names.get(pid, "?"), what);
        }

        @Override
        public void onProcessStarted(int pid, int processUid, int packageUid, String packageName,
                String processName) {
            names.put(pid, processName);
            event(pid, "started, uid " + processUid);
        }

        @Override
        public void onForegroundActivitiesChanged(int pid, int uid, boolean foreground) {
            event(pid, foreground ? "has the foreground" : "left the foreground");
        }

        @Override
        public void onForegroundServicesChanged(int pid, int uid, int types) {
            event(pid, "foreground services: types 0x" + Integer.toHexString(types));
        }

        @Override
        public void onProcessDied(int pid, int uid) {
            event(pid, "died");
        }
    }

    /** Observe the processes for SECONDS. The permission SET_ACTIVITY_WATCHER is one of the shell's. */
    private static void watch(int seconds) throws Exception {
        Observer observer = new Observer();
        call(activityManager(), "registerProcessObserver", observer);
        System.out.println("watching");
        Thread.sleep(seconds * 1000L);
        call(activityManager(), "unregisterProcessObserver", observer);
    }
    // [/snippet]

    /** Entry point: RuntimeInit.main() calls it once Binder is ready. */
    public static void main(String[] args) throws Exception {
        sStart = SystemClock.uptimeMillis();
        switch (args.length == 0 ? "" : args[0]) {
            case "runtime" -> runtime();
            case "procs" -> procs();
            case "packages" -> packages();
            case "watch" -> watch(Integer.parseInt(args[1]));
            default -> {
                System.err.println("usage: apptool runtime | procs | packages | watch SECONDS");
                System.exit(2);
            }
        }
        System.exit(0);         // the threads of Binder would keep the process alive
    }
}
