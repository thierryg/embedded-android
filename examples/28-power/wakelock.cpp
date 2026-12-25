/*
 * wakelock.cpp - keep the system awake from a native program, in the two ways that exist.
 *
 *   wakelock service NAME SECONDS   ask the suspend service (android.system.suspend)
 *   wakelock kernel  NAME SECONDS   write to /sys/power/wake_lock, as Android 2 did
 *
 * The suspend service releases the lock when the process dies: it holds a reference to a Binder
 * object. A lock of the kernel stays until somebody writes its name to wake_unlock.
 */
#include <aidl/android/system/suspend/ISystemSuspend.h>
#include <android/binder_manager.h>
#include <stdlib.h>
#include <unistd.h>

#include <fstream>
#include <iostream>
#include <string>

using namespace aidl::android::system::suspend;

/* [snippet:service] */
/* Holds a wake lock of the suspend service for some seconds. */
static int hold_with_service(const std::string& name, int seconds)
{
    ndk::SpAIBinder binder(AServiceManager_waitForService("android.system.suspend.ISystemSuspend/default"));
    std::shared_ptr<ISystemSuspend> suspend = ISystemSuspend::fromBinder(binder);
    std::shared_ptr<IWakeLock> lock;

    if (!suspend)
        return 1;
    ndk::ScopedAStatus status = suspend->acquireWakeLock(WakeLockType::PARTIAL, name, &lock);
    if (!status.isOk() || !lock) {
        std::cerr << "acquireWakeLock: " << status.getDescription() << "\n";
        return 1;
    }
    std::cout << "holding " << name << " with the suspend service" << std::endl;
    sleep(seconds);
    lock->release(); /* oneway; the end of the process would do the same */
    return 0;
}
/* [/snippet] */

/* Holds a wake lock of the kernel for some seconds. */
static int hold_with_kernel(const std::string& name, int seconds)
{
    std::ofstream acquire("/sys/power/wake_lock"), release("/sys/power/wake_unlock");

    if (!acquire || !release) {
        std::cerr << "/sys/power/wake_lock: " << strerror(errno) << "\n";
        return 1;
    }
    acquire << name << std::flush;
    std::cout << "holding " << name << " with the kernel" << std::endl;
    sleep(seconds);
    release << name << std::flush;
    return 0;
}

int main(int argc, char** argv)
{
    const std::string mode = argc == 4 ? argv[1] : "";

    if (mode == "service")
        return hold_with_service(argv[2], atoi(argv[3]));
    if (mode == "kernel")
        return hold_with_kernel(argv[2], atoi(argv[3]));
    std::cerr << "usage: wakelock service|kernel NAME SECONDS\n";
    return 2;
}
