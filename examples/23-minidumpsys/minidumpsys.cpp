// minidumpsys.cpp - what dumpsys does, in one page: call IBinder::dump() with a pipe.
//
//   minidumpsys [-t SECONDS] SERVICE [ARGS...]     print the state of a service, then its cost
//
// A service does not return its state as data: it writes text to a file descriptor that the
// caller gives. The call blocks until the service has finished, so a second thread makes it, and
// the main thread reads the pipe with a time limit: the service may be the one that is stuck.
#include <android/binder_ibinder.h>
#include <dlfcn.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#include <atomic>
#include <thread>

// Find a function of libbinder_ndk that the NDK does not declare: it is for the platform only.
static AIBinder* check_service(const char* name) {
    void* lib = dlopen("libbinder_ndk.so", RTLD_NOW);
    auto check = (AIBinder * (*)(const char*)) dlsym(lib, "AServiceManager_checkService");
    return check ? check(name) : nullptr;
}

// Time in milliseconds.
static int64_t now_ms() {
    timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1000LL + t.tv_nsec / 1000000;
}

// Entry point.
int main(int argc, char** argv) {
    int64_t timeout = 10000;
    int i = 1;
    if (argc > 3 && !strcmp(argv[1], "-t")) {
        timeout = atoi(argv[2]) * 1000LL;
        i = 3;
    }
    if (i >= argc) {
        fprintf(stderr, "usage: minidumpsys [-t SECONDS] SERVICE [ARGS...]\n");
        return 2;
    }
    const char* name = argv[i++];
    AIBinder* service = check_service(name);
    if (!service) {
        fprintf(stderr, "minidumpsys: no service %s\n", name);
        return 1;
    }

    // [snippet:dump]
    int fds[2];
    if (pipe(fds) != 0) return 1;
    std::atomic<binder_status_t> status{STATUS_OK};
    std::thread caller([&] {
        // libbinder duplicates the descriptor into the process of the service
        status = AIBinder_dump(service, fds[1], (const char**)argv + i, argc - i);
        close(fds[1]);  // the reader sees the end of the file when the service closes its copy
    });
    int64_t start = now_ms(), bytes = 0;
    bool expired = false;
    for (char buf[4096];;) {
        pollfd p = {.fd = fds[0], .events = POLLIN, .revents = 0};
        int64_t left = start + timeout - now_ms();
        if (left <= 0 || poll(&p, 1, (int)left) == 0) {
            expired = true;
            break;
        }
        ssize_t n = read(fds[0], buf, sizeof buf);
        if (n <= 0) break;
        bytes += fwrite(buf, 1, n, stdout);
    }
    // [/snippet]
    fflush(stdout);
    if (expired) {
        fprintf(stderr, "minidumpsys: %s did not finish in %lld ms\n", name, (long long)timeout);
        _exit(3);  // the thread is still blocked in the transaction
    }
    caller.join();
    fprintf(stderr, "%s: %lld bytes in %lld ms, status %d\n", name, (long long)bytes,
            (long long)(now_ms() - start), status.load());
    return status == STATUS_OK ? 0 : 1;
}
