/*
 * IProcessObserver.aidl - the hidden interface of ActivityManager that reports the processes of
 * applications (frameworks/base/core/java/android/app/IProcessObserver.aidl). This copy only
 * serves the compiler: at run time the class of the framework, in the boot class path, is found
 * first, with its own transaction numbers.
 */
package android.app;

oneway interface IProcessObserver {
    void onProcessStarted(int pid, int processUid, int packageUid, String packageName, String processName);
    void onForegroundActivitiesChanged(int pid, int uid, boolean foregroundActivities);
    void onForegroundServicesChanged(int pid, int uid, int serviceTypes);
    void onProcessDied(int pid, int uid);
}
