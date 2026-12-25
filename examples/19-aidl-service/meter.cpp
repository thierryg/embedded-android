/*
 * meter.cpp - the native client of meterd: calls, errors, a callback, death, and a benchmark.
 *
 * Usage: meter [-r PORT] read CHANNEL | label TEXT | watch COUNT | log | wait | bench [N]
 *
 *   -r PORT   use RPC Binder on 127.0.0.1:PORT in place of the driver
 *   wait      wait until the service dies
 *   bench     time of a call for several sizes, N calls for each (default 2000)
 */
#include <aidl/org/example/opal/BnSampleListener.h>
#include <aidl/org/example/opal/IMeter.h>
#include <android/binder_manager.h>
#include <android/binder_process.h>
#include <dlfcn.h>
#include <unistd.h>

#include <algorithm>
#include <chrono>
#include <condition_variable>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <string>
#include <vector>

using aidl::org::example::opal::BnSampleListener;
using aidl::org::example::opal::IMeter;
using aidl::org::example::opal::Sample;

/* Print a sample. */
static void show(const Sample& sample) { printf("%s\n", sample.toString().c_str()); }

/* Print why a call failed: status of the transport, or exception of the service. */
static int fail(const char* what, const ndk::ScopedAStatus& status) {
    printf("%s: %s\n", what, status.getDescription().c_str());
    return 1;
}

/* [snippet:listener] */
/* The callback is a small service of its own: the thread pool of this process executes it. */
class Listener : public BnSampleListener {
 public:
    explicit Listener(int count) : left_(count) {}

    /* Called by meterd, on a Binder thread. */
    ndk::ScopedAStatus onSample(const Sample& sample) override {
        show(sample);
        std::lock_guard lock(mutex_);
        if (--left_ == 0) done_.notify_one();
        return ndk::ScopedAStatus::ok();
    }
    /* Wait until all the samples have arrived. */
    bool wait() {
        std::unique_lock lock(mutex_);
        return done_.wait_for(lock, std::chrono::seconds(10), [this] { return left_ == 0; });
    }

 private:
    std::mutex mutex_;
    std::condition_variable done_;
    int left_;
};
/* [/snippet] */

/* Measure one kind of call N times and print the median and the 99th percentile. */
template <typename F>
static void measure(const char* name, int n, F&& call) {
    std::vector<double> times;

    for (int i = 0; i < n + 100; i++) {
        auto start = std::chrono::steady_clock::now();
        if (!call()) {
            printf("%-24s failed\n", name);
            return;
        }
        auto end = std::chrono::steady_clock::now();
        std::chrono::duration<double, std::micro> time = end - start;
        if (i >= 100) times.push_back(time.count()); /* the first calls fill the caches */
    }
    std::sort(times.begin(), times.end());
    printf("%-24s %8.1f %8.1f\n", name, times[n / 2], times[n * 99 / 100]);
}

/* Time of the calls: the same size in both directions. */
static int bench(const std::shared_ptr<IMeter>& meter, int n) {
    printf("%-24s %8s %8s\n", "microseconds", "median", "99%");
    measure("ping", n, [&] { return AIBinder_ping(meter->asBinder().get()) == STATUS_OK; });
    for (size_t size : {4, 1024, 16384, 262144}) {
        std::vector<uint8_t> data(size, 1), result;
        std::string name = "echo " + std::to_string(size) + " bytes";
        measure(name.c_str(), size > 100000 ? std::max(n / 4, 1) : n,
                [&] { return meter->echo(data, &result).isOk() && result.size() == size; });
    }
    measure("setLabel (one-way)", n, [&] { return meter->setLabel("bench").isOk(); });
    return 0;
}

/* Connect to 127.0.0.1:PORT: RPC Binder gives the root object of the server. */
static ndk::SpAIBinder connectRpc(unsigned port) {
    void* library = dlopen("libbinder_rpc_unstable.so", RTLD_NOW);
    if (!library) return ndk::SpAIBinder();
    auto newSession = reinterpret_cast<void* (*)()>(dlsym(library, "ARpcSession_new"));
    auto setThreads = reinterpret_cast<void (*)(void*, size_t)>(
            dlsym(library, "ARpcSession_setMaxIncomingThreads"));
    auto setup = reinterpret_cast<AIBinder* (*)(void*, const char*, unsigned)>(
            dlsym(library, "ARpcSession_setupInet"));
    void* session = newSession();
    setThreads(session, 1); /* for the callbacks */
    return ndk::SpAIBinder(setup(session, "127.0.0.1", port));
}

int main(int argc, char** argv) {
    int option, port = 0;
    Sample sample;

    while ((option = getopt(argc, argv, "+r:")) != -1)
        if (option == 'r') port = atoi(optarg);
        else return 2;
    std::string command = optind < argc ? argv[optind] : "read";
    const char* argument = optind + 1 < argc ? argv[optind + 1] : nullptr;

    /* [snippet:connect] */
    ABinderProcess_setThreadPoolMaxThreadCount(1);
    ABinderProcess_startThreadPool(); /* callbacks and deaths arrive on these threads */
    ndk::SpAIBinder binder = port ? connectRpc(port)
                                  : ndk::SpAIBinder(AServiceManager_checkService("opal.meter"));
    std::shared_ptr<IMeter> meter = IMeter::fromBinder(binder);
    if (!meter) {
        printf("opal.meter: no such service, or not allowed\n");
        return 1;
    }
    /* [/snippet] */
    if (command == "read") {
        auto status = meter->read(argument ? atoi(argument) : 0, &sample);
        if (!status.isOk()) return fail("read", status);
        show(sample);
    } else if (command == "label" && argument) {
        auto status = meter->setLabel(argument);
        if (!status.isOk()) return fail("setLabel", status);
    } else if (command == "watch") {
        int count = argument ? atoi(argument) : 3;
        auto listener = ndk::SharedRefBase::make<Listener>(count);
        auto status = meter->subscribe(listener, 50, count);
        if (!status.isOk()) return fail("subscribe", status);
        return listener->wait() ? 0 : 1;
    } else if (command == "log") {
        ndk::ScopedFileDescriptor fd;
        char text[4096];
        ssize_t n;
        auto status = meter->openLog(&fd);
        if (!status.isOk()) return fail("openLog", status);
        while ((n = read(fd.get(), text, sizeof(text))) > 0) fwrite(text, 1, n, stdout);
    } else if (command == "wait") {
        ndk::ScopedAIBinder_DeathRecipient recipient(AIBinder_DeathRecipient_new([](void*) {
            printf("the service died\n");
            fflush(stdout);
            _exit(0);
        }));
        if (AIBinder_linkToDeath(binder.get(), recipient.get(), nullptr) != STATUS_OK) return 1;
        printf("waiting for the death of opal.meter\n");
        fflush(stdout);
        pause();
    } else if (command == "bench") {
        return bench(meter, argument ? std::max(atoi(argument), 1) : 2000);
    } else {
        return 2;
    }
    return 0;
}
