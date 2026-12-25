// species.cpp - the service of Managed.java without Java: the process has no virtual machine.
// The system loads this library, then calls ANativeService_onCreate().
#include <android/binder_ibinder.h>
#include <android/binder_parcel.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#include <string>

#include "native_service.h"

static int preload_pid;  // set in the zygote of the application, inherited by its children

// Reads the first number of a line of /proc/self/status.
static long status(const char* name) {
    char line[256];
    long value = -1;
    FILE* f = fopen("/proc/self/status", "re");
    if (!f) return value;
    while (fgets(line, sizeof line, f)) {
        size_t n = strlen(name);
        if (!strncmp(line, name, n) && line[n] == ':') {
            sscanf(line + n + 1, "%ld", &value);
            break;
        }
    }
    fclose(f);
    return value;
}

// A callback of the binder class: the object has no state.
static void* on_create(void*) { return nullptr; }
// Nothing to free.
static void on_destroy(void*) {}
// The only transaction returns the identity of the process, as Managed.java does.
static binder_status_t on_transact(AIBinder*, transaction_code_t code, const AParcel*, AParcel* reply) {
    if (code != FIRST_CALL_TRANSACTION) return STATUS_UNKNOWN_TRANSACTION;
    std::string s = std::to_string(status("Pid")) + " " + std::to_string(status("PPid")) + " " +
                    std::to_string(status("Uid")) + " " + std::to_string(status("VmRSS")) + " " +
                    std::to_string(preload_pid);
    return AParcel_writeString(reply, s.c_str(), s.size());
}

// Called when a client binds: gives a new binder, whose ownership goes to the system.
static AIBinder* on_bind(ANativeService*, uint64_t, const char*, const char*) {
    static AIBinder_Class* who =
            AIBinder_Class_define("org.example.species.IWho", on_create, on_destroy, on_transact);
    return AIBinder_new(who, nullptr);
}

// [snippet:entry]
// The entry point of the service, on the main thread of the new process.
extern "C" __attribute__((visibility("default"))) void ANativeService_onCreate(ANativeService* s) {
    ANativeService_setOnBindCallback(s, on_bind);
}

// The function named by android:zygotePreloadNativeFunc, called once in the native zygote.
extern "C" __attribute__((visibility("default"))) void species_preload() {
    preload_pid = getpid();
}
// [/snippet]
