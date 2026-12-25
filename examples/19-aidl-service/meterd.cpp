/*
 * meterd.cpp - a native AIDL service, "opal.meter", with the NDK backend.
 *
 * Usage: meterd [-t THREADS] [-r PORT]
 *
 *   -t THREADS   threads that the kernel may ask for (default 3), in addition to the main one
 *   -r PORT      serve RPC Binder on 127.0.0.1:PORT, without the Binder driver
 *
 * It shows: the class that implements the interface, errors, a callback with a notification of
 * death, a file descriptor in a reply, dump(), and the identity and the priority of the caller.
 */
#include <aidl/org/example/opal/BnMeter.h>
#include <android/binder_manager.h>
#include <android/binder_process.h>
#include <dlfcn.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <unistd.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

using aidl::org::example::opal::BnMeter;
using aidl::org::example::opal::ISampleListener;
using aidl::org::example::opal::Sample;
using aidl::org::example::opal::Unit;
using ndk::ScopedAStatus;

/* One client that asked for samples. The recipient of its death lives as long as it does. */
struct Subscription {
    std::shared_ptr<ISampleListener> listener;
    ndk::ScopedAIBinder_DeathRecipient recipient;
    std::atomic<bool> dead = false;

    /* Called by a Binder thread when the process of the listener dies. */
    static void onDeath(void* cookie) { static_cast<Subscription*>(cookie)->dead = true; }
};

/* True if the clients come through a TCP socket and not through the driver. */
static bool overSocket = false;

/* [snippet:class] */
/* The service: one virtual method for each method of IMeter.aidl. Any thread of the pool may
 * call them, at the same time: the state needs a lock. */
class Meter : public BnMeter {
 public:
    /* Measure one channel. The error reaches the client as an exception or as a status. */
    ScopedAStatus read(int32_t channel, Sample* sample) override {
        if (channel < 0 || channel >= CHANNELS)
            return ScopedAStatus::fromServiceSpecificErrorWithMessage(ERROR_BAD_CHANNEL,
                                                                      "no such channel");
        note("read", channel);
        *sample = measure(channel);
        return ScopedAStatus::ok();
    }
    /* [/snippet] */

    /* [snippet:subscribe] */
    /* Call the client back from a thread of ours, until COUNT samples or its death. */
    ScopedAStatus subscribe(const std::shared_ptr<ISampleListener>& listener, int32_t periodMs,
                            int32_t count) override {
        if (!listener || periodMs < 1 || count < 1 || count > 1000)
            return ScopedAStatus::fromExceptionCode(EX_ILLEGAL_ARGUMENT);
        note("subscribe", count);
        auto subscription = std::make_shared<Subscription>();
        subscription->listener = listener;
        subscription->recipient.set(AIBinder_DeathRecipient_new(Subscription::onDeath));
        /* With RPC Binder, the client must also have a pool of threads for this. */
        AIBinder_linkToDeath(listener->asBinder().get(), subscription->recipient.get(),
                             subscription.get());
        std::thread([this, subscription, periodMs, count] {
            for (int i = 0; i < count && !subscription->dead; i++) {
                std::this_thread::sleep_for(std::chrono::milliseconds(periodMs));
                /* One-way: this thread never waits for a slow client. */
                if (!subscription->listener->onSample(measure(i % CHANNELS)).isOk()) break;
            }
            add(subscription->dead ? "listener died" : "subscription finished");
            AIBinder_unlinkToDeath(subscription->listener->asBinder().get(),
                                   subscription->recipient.get(), subscription.get());
        }).detach();
        return ScopedAStatus::ok();
    }
    /* [/snippet] */

    /* One-way method: nothing can be returned, not even an error. */
    ScopedAStatus setLabel(const std::string& label) override {
        note("setLabel", static_cast<int>(label.size()));
        std::lock_guard lock(mutex_);
        label_ = label;
        return ScopedAStatus::ok();
    }

    /* [snippet:fd] */
    /* Put the log in an anonymous file and return its descriptor: the driver installs a
     * duplicate of it in the client. This is how to return more than a few kilobytes. */
    ScopedAStatus openLog(ndk::ScopedFileDescriptor* fd) override {
        std::lock_guard lock(mutex_);
        fd->set(memfd_create("opal-log", MFD_CLOEXEC));
        if (fd->get() < 0 || write(fd->get(), log_.data(), log_.size()) < 0 ||
            lseek(fd->get(), 0, SEEK_SET) < 0)
            return ScopedAStatus::fromExceptionCode(EX_ILLEGAL_STATE);
        return ScopedAStatus::ok();
    }
    /* [/snippet] */

    /* Give the data back. */
    ScopedAStatus echo(const std::vector<uint8_t>& data, std::vector<uint8_t>* result) override {
        *result = data;
        return ScopedAStatus::ok();
    }

    /* [snippet:dump] */
    /* "dumpsys opal.meter": the driver gives us a descriptor of the terminal of the caller. */
    binder_status_t dump(int fd, const char** args, uint32_t count) override {
        std::lock_guard lock(mutex_);
        dprintf(fd, "opal.meter: %d calls, label \"%s\"\n", calls_, label_.c_str());
        if (count == 0 || strcmp(args[0], "--short") != 0) dprintf(fd, "%s", log_.c_str());
        return STATUS_OK;
    }
    /* [/snippet] */

 private:
    std::mutex mutex_;
    std::string label_, log_;
    int calls_ = 0;

    /* A fictional measurement. */
    Sample measure(int channel) {
        Sample sample;
        timespec now;

        clock_gettime(CLOCK_BOOTTIME, &now);
        sample.channel = channel;
        sample.unit = channel == 0 ? Unit::CELSIUS : Unit::PERCENT;
        sample.value = 20.0f + channel * 1.5f;
        sample.timeNs = now.tv_sec * 1000000000LL + now.tv_nsec;
        std::lock_guard lock(mutex_);
        if (!label_.empty()) sample.label = label_;
        return sample;
    }

    /* [snippet:identity] */
    /* Keep who called what. The driver changed the priority of this thread for the time of the
     * transaction: it is the one of the caller. On a socket, the caller has no pid and no uid, and
     * libbinder aborts a process that asks for them. */
    void note(const char* method, int value) {
        char line[160];
        int pid = overSocket ? -1 : AIBinder_getCallingPid();
        int uid = overSocket ? -1 : static_cast<int>(AIBinder_getCallingUid());

        snprintf(line, sizeof(line), "%s(%d) from pid %d uid %d, thread %d, nice %d", method,
                 value, pid, uid, gettid(), getpriority(PRIO_PROCESS, 0));
        add(line);
        std::lock_guard lock(mutex_);
        calls_++;
    }
    /* [/snippet] */

    /* Append a line to the log. */
    void add(const std::string& line) {
        std::lock_guard lock(mutex_);
        log_ += line + "\n";
    }
};

/* [snippet:rpc] */
/* Serve the same object on a TCP socket. libbinder_rpc_unstable is not an API of the NDK. */
static int serveRpc(const std::shared_ptr<Meter>& meter, unsigned port) {
    void* library = dlopen("libbinder_rpc_unstable.so", RTLD_NOW);
    if (!library) {
        fprintf(stderr, "meterd: %s\n", dlerror());
        return 1;
    }
    auto newInet = reinterpret_cast<void* (*)(AIBinder*, const char*, unsigned)>(
            dlsym(library, "ARpcServer_newInet"));
    auto setThreads = reinterpret_cast<void (*)(void*, size_t)>(
            dlsym(library, "ARpcServer_setMaxThreads"));
    auto join = reinterpret_cast<void (*)(void*)>(dlsym(library, "ARpcServer_join"));
    void* server = newInet(meter->asBinder().get(), "127.0.0.1", port);
    if (!server) return 1;
    setThreads(server, 4);
    printf("meterd: RPC Binder on 127.0.0.1:%u\n", port);
    join(server);
    return 0;
}
/* [/snippet] */

/* [snippet:main] */
/* Publish the service, then give the main thread to the pool. */
int main(int argc, char** argv) {
    int option, threads = 3, port = 0;

    while ((option = getopt(argc, argv, "t:r:")) != -1) {
        if (option == 't') threads = atoi(optarg);
        else if (option == 'r') port = atoi(optarg);
        else return 2;
    }
    setvbuf(stdout, nullptr, _IOLBF, 0);
    auto meter = ndk::SharedRefBase::make<Meter>();
    if (port) {
        overSocket = true;
        return serveRpc(meter, port);
    }

    ABinderProcess_setThreadPoolMaxThreadCount(threads);
    ABinderProcess_startThreadPool();
    binder_exception_t result =
            AServiceManager_addService(meter->asBinder().get(), "opal.meter");
    if (result != EX_NONE) {
        fprintf(stderr, "meterd: addService: exception %d (SELinux? see logcat)\n", result);
        return 1;
    }
    printf("meterd: opal.meter is registered, pid %d\n", getpid());
    ABinderProcess_joinThreadPool();
    return 1; /* never reached */
}
/* [/snippet] */
