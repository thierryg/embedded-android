/*
 * costs.cpp - what do elementary operations cost on this device?
 *
 * Each operation runs in 41 batches; the median of the batches is printed, in nanoseconds for
 * one operation. The median ignores the batches that were interrupted by something else.
 */
#include <android/log.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <pthread.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <sys/system_properties.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <vector>

/* The clock of the measurements, in nanoseconds. */
static double now() {
    timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1e9 + t.tv_nsec;
}

// [snippet:measure]
/* Run the operation 41 x count times and print the median cost of one. An operation that
   repeats its work by itself gives the number of repetitions in "inside". */
static void measure(const char* name, int count, const std::function<void()>& operation,
                    int inside = 1) {
    std::vector<double> batches;
    for (int batch = 0; batch < 41; batch++) {
        double start = now();
        for (int i = 0; i < count; i++) operation();
        batches.push_back((now() - start) / count / inside);
    }
    std::nth_element(batches.begin(), batches.begin() + 20, batches.end());
    printf("%-28s %12.0f\n", name, batches[20]);
}
// [/snippet]

/* Make the compiler believe that the value is used: otherwise it removes the operation. */
template <typename T> static void keep(T value) { asm volatile("" : : "g"(value) : "memory"); }

static int ping[2], pong[2];

/* The other end of the two pipes: send each byte back. */
static void* echo(void*) {
    char byte;
    while (read(ping[0], &byte, 1) == 1) {
        if (write(pong[1], &byte, 1) != 1) break;
    }
    return nullptr;
}

/* A thread that ends at once. */
static void* nothing(void*) { return nullptr; }

/* An empty transaction to SurfaceFlinger, with functions of the platform in libbinder_ndk. */
static std::function<void()> binder_ping() {
    void* library = dlopen("libbinder_ndk.so", RTLD_NOW);
    if (!library) return nullptr;
    auto check = reinterpret_cast<void* (*)(const char*)>(
        dlsym(library, "AServiceManager_checkService"));
    auto ping_binder = reinterpret_cast<int (*)(void*)>(dlsym(library, "AIBinder_ping"));
    void* service = check ? check("SurfaceFlinger") : nullptr;
    if (!service || !ping_binder || ping_binder(service) != 0) return nullptr;
    return [=] { ping_binder(service); };
}

/* Measure the operations, from the cheapest to the most expensive kind. */
int main() {
    pthread_mutex_t mutex = PTHREAD_MUTEX_INITIALIZER;
    char value[PROP_VALUE_MAX], page[4096];
    memset(page, 1, sizeof(page));

    measure("mutex lock and unlock", 100000, [&] {
        pthread_mutex_lock(&mutex);
        pthread_mutex_unlock(&mutex);
    });
    measure("malloc and free, 64 bytes", 100000, [] { void* p = malloc(64); keep(p); free(p); });
    measure("clock_gettime (vDSO)", 100000, [] { keep(now()); });
    measure("read a property", 20000, [&] {
        __system_property_get("ro.build.version.sdk", value);
    });
    measure("system call", 100000, [] { syscall(SYS_getppid); });

    int file = open("costs.tmp", O_RDWR | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    if (write(file, page, sizeof(page)) != static_cast<ssize_t>(sizeof(page))) return 1;
    measure("read 4 KB, page cache", 20000, [&] { keep(pread(file, page, sizeof(page), 0)); });

    const int pages = 256;                      // mmap() and munmap() are shared by 256 faults
    measure("first touch of a page", 1, [&] {
        char* area = static_cast<char*>(mmap(nullptr, pages * 4096, PROT_READ | PROT_WRITE,
                                             MAP_PRIVATE | MAP_ANONYMOUS, -1, 0));
        madvise(area, pages * 4096, MADV_NOHUGEPAGE);
        for (int i = 0; i < pages; i++) area[i * 4096] = 1;
        munmap(area, pages * 4096);
    }, pages);
    measure("write one line in the log", 1000, [] {
        __android_log_write(ANDROID_LOG_DEBUG, "costs", "a line");
    });

    pthread_t thread;
    if (pipe2(ping, O_CLOEXEC) || pipe2(pong, O_CLOEXEC)) return 1;
    if (pthread_create(&thread, nullptr, echo, nullptr)) return 1;
    measure("wake a thread, and back", 500, [] {
        char byte = 1;
        if (write(ping[1], &byte, 1) != 1 || read(pong[0], &byte, 1) != 1) abort();
    });
    if (auto call = binder_ping()) measure("Binder call, empty", 500, call);
    measure("create and join a thread", 100, [] {
        pthread_t t;
        pthread_create(&t, nullptr, nothing, nullptr);
        pthread_join(t, nullptr);
    });
    measure("write 4 KB and fsync", 1, [&] {
        keep(pwrite(file, page, sizeof(page), 0));
        fsync(file);
    });
    measure("start a program", 1, [] {
        if (pid_t child = vfork(); child == 0) {
            execl("/system/bin/true", "true", nullptr);
            _exit(127);
        } else waitpid(child, nullptr, 0);
    });
    unlink("costs.tmp");
}
