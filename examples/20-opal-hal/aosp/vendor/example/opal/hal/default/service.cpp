/*
 * service.cpp - the opal HAL: a process that registers org.example.hardware.opal.IOpal/default.
 *
 * Soong compiles this file for /vendor/bin/hw (see ../Android.bp). The Makefile of the example
 * compiles it with the NDK, for the version 1 and for the version 2 of the interface.
 */
#include <aidl/org.example.hardware.opal.h>
#include <aidl/org/example/hardware/opal/BnOpal.h>
#include <android/binder_manager.h>
#include <android/binder_process.h>
#include <unistd.h>

#include <algorithm>
#include <cstdio>
#include <mutex>
#include <string>
#include <vector>

namespace aidl::org::example::hardware::opal {

using ndk::ScopedAStatus;

/* [snippet:class] */
/* The only class that knows the hardware. Here, a file replaces the driver of the kernel. */
class OpalService : public BnOpal {
 public:
    explicit OpalService(std::string path) : path_(std::move(path)) {}

    /* What the board has. */
    ScopedAStatus getInfo(OpalInfo* info) override {
        *info = {.model = "opal-sim", .firmware = 7, .modes = modes_};
        return ScopedAStatus::ok();
    }

    /* Refuse a mode that is not in OpalInfo.modes: a newer client may send an unknown value. */
    ScopedAStatus setMode(OpalMode mode) override {
        if (std::find(modes_.begin(), modes_.end(), mode) == modes_.end())
            return ScopedAStatus::fromExceptionCode(EX_UNSUPPORTED_OPERATION);
        std::lock_guard lock(mutex_);
        mode_ = mode;
        return ScopedAStatus::ok();
    }

    /* Return the current mode. */
    ScopedAStatus getMode(OpalMode* mode) override {
        std::lock_guard lock(mutex_);
        *mode = mode_;
        return ScopedAStatus::ok();
    }

    /* One measurement. */
    ScopedAStatus readTemperature(int32_t* temperature) override {
        std::lock_guard lock(mutex_);
        return measure(temperature);
    }
/* [/snippet] */

/* [snippet:version] */
#if AIDL_VERSION_ORG_EXAMPLE_HARDWARE_OPAL >= 2
    /* Several measurements, in the version 2 of the interface only. */
    ScopedAStatus readTemperatures(int32_t count, std::vector<int32_t>* temperatures) override {
        if (count < 1 || count > 100)
            return ScopedAStatus::fromExceptionCode(EX_ILLEGAL_ARGUMENT);
        std::lock_guard lock(mutex_);
        temperatures->resize(count);
        for (int32_t& temperature : *temperatures) {
            ScopedAStatus status = measure(&temperature);
            if (!status.isOk()) return status;
        }
        return ScopedAStatus::ok();
    }
#endif
/* [/snippet] */

    /* "dumpsys org.example.hardware.opal.IOpal/default", also in bug reports. */
    binder_status_t dump(int fd, const char**, uint32_t) override {
        std::lock_guard lock(mutex_);
        dprintf(fd, "opal: mode %s, %u measurements\n", toString(mode_).c_str(), measurements_);
        return STATUS_OK;
    }

 private:
    const std::vector<OpalMode> modes_ = {OpalMode::OFF, OpalMode::FULL};
    const std::string path_;
    std::mutex mutex_;
    OpalMode mode_ = OpalMode::OFF;
    unsigned measurements_ = 0;

    /* Read the driver. The caller holds the mutex. */
    ScopedAStatus measure(int32_t* temperature) {
        if (mode_ == OpalMode::OFF) return ScopedAStatus::fromExceptionCode(EX_ILLEGAL_STATE);
        FILE* file = fopen(path_.c_str(), "re");
        bool ok = file && fscanf(file, "%d", temperature) == 1;
        if (file) fclose(file);
        if (!ok) return ScopedAStatus::fromServiceSpecificError(ERROR_HARDWARE);
        measurements_++;
        return ScopedAStatus::ok();
    }
};

} // namespace aidl::org::example::hardware::opal

/* [snippet:main] */
/* Usage: service [FILE], where FILE contains a temperature in thousandths of a degree. */
int main(int argc, char** argv) {
    using aidl::org::example::hardware::opal::OpalService;

    std::string file = argc > 1 ? argv[1] : "/sys/class/opal/opal0/temperature";
    auto opal = ndk::SharedRefBase::make<OpalService>(file);
    std::string instance = std::string(OpalService::descriptor) + "/default";

    ABinderProcess_setThreadPoolMaxThreadCount(0); /* this HAL needs one thread: the main one */
    binder_exception_t result =
            AServiceManager_addService(opal->asBinder().get(), instance.c_str());
    if (result != EX_NONE) {
        fprintf(stderr, "opal: %s: addService: exception %d\n", instance.c_str(), result);
        return 1; /* init starts the service again, and "adb logcat" shows a loop */
    }
    ABinderProcess_joinThreadPool();
    return 1;
}
/* [/snippet] */
