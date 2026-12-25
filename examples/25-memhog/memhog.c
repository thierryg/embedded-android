/* memhog.c - use memory step by step, and show what the kernel counts.
 *
 *   memhog lesson          the difference between reserved, touched, shared and compressed memory
 *   memhog eat MB [ADJ]    touch MB megabytes, 8 at a time, until the end or until we are killed;
 *                          ADJ is written in /proc/self/oom_score_adj first
 *
 * All sizes are in kilobytes; they come from /proc/self/smaps_rollup and /proc/self/status.
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>

#define MB (1024 * 1024)

/* Without this, the compiler sees that nobody reads the memory, and removes the writes. */
static char *volatile last;

/* Returns the number that follows KEY in FILE, or -1. */
static long field(const char *file, const char *key) {
    char line[256];
    long value = -1;
    FILE *f = fopen(file, "r");
    if (!f) return -1;
    while (value < 0 && fgets(line, sizeof line, f))
        if (!strncmp(line, key, strlen(key))) value = strtol(line + strlen(key), NULL, 10);
    fclose(f);
    return value;
}

/* Prints one line of the table for this process. */
static void show(const char *what) {
    const char *f = "/proc/self/smaps_rollup";
    long uss = field(f, "Private_Clean:") + field(f, "Private_Dirty:");
    printf("%-28s %8ld %8ld %8ld %8ld %8ld\n", what, field("/proc/self/status", "VmSize:"),
           field(f, "Rss:"), field(f, "Pss:"), uss, field(f, "Swap:"));
    fflush(stdout);
}

/* Fills SIZE bytes with data that compresses by two: half random, half zero in each page. */
static void fill(char *p, size_t size) {
    for (size_t page = 0; page < size; page += 4096)
        for (size_t i = 0; i < 2048; i += 4) {
            int r = rand();
            memcpy(p + page + i, &r, 4);
        }
}

// [snippet:lesson]
/* Shows the effect of each operation on 32 MB. */
static int lesson(void) {
    size_t size = 32 * MB;
    printf("%-28s %8s %8s %8s %8s %8s\n", "", "VmSize", "RSS", "PSS", "USS", "swap");
    show("start");
    char *p = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (p == MAP_FAILED) return 1;
    show("mmap 32 MB");
    fill(p, size);
    show("write in each page");
    fflush(stdout);
    if (fork() == 0) { /* parent and child share the pages until one of them writes */
        show("child after fork");
        fill(p, size / 2);
        show("child writes one half");
        _exit(0);
    }
    wait(NULL);
    madvise(p, size, MADV_PAGEOUT);
    show("MADV_PAGEOUT");
    fill(p, size / 2);
    show("write one half again");
    madvise(p, size, MADV_DONTNEED);
    show("MADV_DONTNEED");
    return munmap(p, size);
}
// [/snippet]

/* Touches MB megabytes; prints a line for each step of 8 MB, with the state of the system. */
static int eat(long mb, const char *adj) {
    if (adj) {
        FILE *f = fopen("/proc/self/oom_score_adj", "w");
        if (!f || fprintf(f, "%s", adj) < 0 || fclose(f)) perror("oom_score_adj");
    }
    for (long done = 8; done <= mb; done += 8) {
        char *p = malloc(8 * MB);
        if (!p) return 1;
        last = p;
        fill(p, 8 * MB);
        printf("%ld MB: RSS %ld, swap %ld, MemAvailable %ld\n", done,
               field("/proc/self/smaps_rollup", "Rss:"), field("/proc/self/smaps_rollup", "Swap:"),
               field("/proc/meminfo", "MemAvailable:"));
        fflush(stdout);
    }
    return 0;
}

/* Chooses the mode. */
int main(int argc, char **argv) {
    if (argc == 2 && !strcmp(argv[1], "lesson")) return lesson();
    if (argc >= 3 && !strcmp(argv[1], "eat")) return eat(atol(argv[2]), argv[3]);
    fprintf(stderr, "usage: memhog lesson | memhog eat MB [ADJ]\n");
    return 2;
}
