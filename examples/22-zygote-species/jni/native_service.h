// native_service.h - the declarations that this example uses from <android/native_service.h>
// (frameworks/native/include/android/native_service.h, API level 37). Remove this file when
// the NDK that you use has them.
#pragma once
#include <android/binder_ibinder.h>
#include <stdint.h>

extern "C" {
typedef struct ANativeService ANativeService;
typedef AIBinder* (*ANativeService_onBindCallback)(ANativeService* service, uint64_t bindToken,
                                                   const char* action, const char* data);
void ANativeService_setOnBindCallback(ANativeService* service, ANativeService_onBindCallback cb);
}
