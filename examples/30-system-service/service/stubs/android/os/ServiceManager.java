/*
 * ServiceManager.java - declarations of two hidden methods of the framework, which are not in
 * the android.jar of any SDK. Given to javac only. Applications must never call them.
 */
package android.os;

/** Stub of the client of servicemanager. */
public final class ServiceManager {
    /** Stub: returns the service, or null if it does not exist. */
    public static IBinder getService(String name) {
        throw new RuntimeException("stub");
    }

    /** Stub: registers a service. */
    public static void addService(String name, IBinder service) {
        throw new RuntimeException("stub");
    }
}
