/*
 * crash.cpp - a program that dies in six classical ways.
 *
 *   crash null|abort|overflow|uaf|fdsan|stack
 *
 * The functions are small and "noinline", so that each one is a frame of the tombstone.
 */
#include <android/fdsan.h>
#include <android/set_abort_message.h>
#include <fcntl.h>
#include <unistd.h>

#include <cstdio>
#include <cstdlib>
#include <cstring>

#define NOINLINE __attribute__((noinline))

struct Led {
    char name[24];
    int brightness;
};

// [snippet:bugs]
/* Read through a pointer that was never set: SIGSEGV at address 0x18, the offset of the field. */
NOINLINE int brightness_of(const Led* led) { return led->brightness; }

/* A broken invariant: the program stops itself, with a message for the tombstone. */
NOINLINE void check_level(int level) {
    if (level <= 255) return;
    android_set_abort_message("level out of range");
    abort();
}

/* Write one element after the end of the array. */
NOINLINE void fill(volatile int* values, int count) {
    for (int i = 0; i <= count; i++) values[i] = 255;
}

/* Use a block after free(). */
NOINLINE int read_after_free() {
    Led* led = static_cast<Led*>(calloc(1, sizeof(Led)));
    free(led);
    int value = brightness_of(led);
    return value < 0 ? 0 : value;
}

/* Close a descriptor that belongs to another object: the detector of descriptors stops us. */
NOINLINE void close_twice() {
    int fd = open("/dev/null", O_RDONLY | O_CLOEXEC);
    android_fdsan_exchange_owner_tag(fd, 0, 0x4c4544);   // the "owner" of the descriptor
    if (close(fd) != 0) perror("close");
}

/* A recursion without end: SIGSEGV in the guard page of the stack. */
NOINLINE int deeper(int n) {
    volatile char frame[4096];
    frame[n % 4096] = 1;
    return deeper(n + 1) + frame[0];
}
// [/snippet]

int main(int argc, char** argv) {
    const char* kind = argc == 2 ? argv[1] : "";
    printf("pid %d, %s\n", getpid(), kind);
    fflush(stdout);
    // The results are used after the call: a "return f()" would be a tail call, without a frame.
    if (!strcmp(kind, "null")) printf("%d\n", brightness_of(nullptr));
    if (!strcmp(kind, "abort")) check_level(300);
    if (!strcmp(kind, "overflow")) {
        // With GWP-ASan only some allocations are watched: try many times.
        for (int i = 0; i < 1000; i++) {
            int* values = static_cast<int*>(malloc(16 * sizeof(int)));
            fill(values, 16);
            free(values);
        }
    }
    int sum = 0;
    if (!strcmp(kind, "uaf")) for (int i = 0; i < 1000; i++) sum += read_after_free();
    if (!strcmp(kind, "fdsan")) close_twice();
    if (!strcmp(kind, "stack")) sum += deeper(0);
    fprintf(stderr, "still alive, %d (usage: crash null|abort|overflow|uaf|fdsan|stack)\n", sum);
    return 2;
}
