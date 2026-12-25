// ISystemSuspend.aidl - version 1, frozen, of the interface of the suspend service, without its comments.
// From system/hardware/interfaces/suspend/aidl/aidl_api in AOSP (Apache License 2.0).
package android.system.suspend;
@VintfStability
interface ISystemSuspend {
  android.system.suspend.IWakeLock acquireWakeLock(android.system.suspend.WakeLockType type, @utf8InCpp String name);
}
