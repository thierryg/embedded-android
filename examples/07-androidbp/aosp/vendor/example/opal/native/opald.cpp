/* opald.cpp - a daemon that publishes the AIDL interface org.example.opal.ILed */
#include <aidl/org/example/opal/BnLed.h>
#include <android/binder_manager.h>
#include <android/binder_process.h>

#include "opal/opal.h"

namespace {

/* The object behind the interface: it remembers the color and writes nothing to a device. */
class Led : public aidl::org::example::opal::BnLed {
    /* Set the color of the LED; every channel is limited to 200. */
    ndk::ScopedAStatus setColor(int32_t rgb) override {
        color_ = static_cast<int32_t>(opal::clampColor(static_cast<uint32_t>(rgb), 200));
        return ndk::ScopedAStatus::ok();
    }
    /* Give back the color that is applied. */
    ndk::ScopedAStatus getColor(int32_t* rgb) override {
        *rgb = color_;
        return ndk::ScopedAStatus::ok();
    }
    int32_t color_ = 0;
};

}  // namespace

/* Register the service under its VINTF name, then wait for calls. */
int main() {
    auto led = ndk::SharedRefBase::make<Led>();
    if (AServiceManager_addService(led->asBinder().get(), "org.example.opal.ILed/default") != STATUS_OK) {
        return 1;
    }
    ABinderProcess_joinThreadPool();
    return 0;
}
