/*
 * fusecost.c - measure what a file system costs, to compare several directories.
 *
 *   fusecost [-s MB] [-n FILES] DIR...
 *
 *     -s MB     size of the file for the rates (default: 64)
 *     -n FILES  number of small files for the times per operation (default: 500)
 *
 * Run it as "shell" on /sdcard/Download, which goes through FUSE and MediaProvider, and on
 * /data/local/tmp, which is the same file system without them. The program works in a directory
 * "fusecost.d" that it creates and removes.
 */
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#define BLOCK (1024 * 1024)
static char block[BLOCK];

/* Print the error of the last call and stop. */
static void die(const char *what) {
    fprintf(stderr, "fusecost: %s: %s\n", what, strerror(errno));
    exit(1);
}

/* Seconds, from a clock that never goes back. */
static double now(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec + t.tv_nsec / 1e9;
}

/* Write the file and wait until it is on the storage. Return MB per second. */
static double write_rate(const char *path, int mb) {
    int fd = open(path, O_CREAT | O_TRUNC | O_WRONLY | O_CLOEXEC, 0600);
    if (fd < 0) die(path);
    double start = now();
    for (int i = 0; i < mb; i++)
        if (write(fd, block, BLOCK) != BLOCK) die("write");
    if (fsync(fd)) die("fsync");
    double rate = mb / (now() - start);
    close(fd);
    return rate;
}

/* Read the file, which is still in the page cache. Return MB per second. */
static double read_rate(const char *path, int mb) {
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) die(path);
    double start = now();
    for (int i = 0; i < mb; i++)
        if (read(fd, block, BLOCK) != BLOCK) die("read");
    double rate = mb / (now() - start);
    close(fd);
    return rate;
}

/* Create an empty file. Like the three operations below, return 0 or -1. */
static int op_create(const char *p) {
    int fd = open(p, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
    return fd < 0 ? -1 : close(fd);
}
/* Read the attributes of a file. */
static int op_stat(const char *p) {
    struct stat st;
    return stat(p, &st);
}
/* Open a file and close it. */
static int op_open(const char *p) {
    int fd = open(p, O_RDONLY | O_CLOEXEC);
    return fd < 0 ? -1 : close(fd);
}
/* Delete a file. */
static int op_delete(const char *p) { return unlink(p); }

/* Apply an operation to each file. Return microseconds per file. */
static double each(const char *dir, int files, int (*op)(const char *), const char *name) {
    char path[PATH_MAX];
    double start = now();
    for (int i = 0; i < files; i++) {
        snprintf(path, sizeof(path), "%s/f%05d.bin", dir, i);
        if (op(path)) die(name);
    }
    return (now() - start) / files * 1e6;
}

/* List the directory. Return microseconds per file. */
static double list(const char *dir, int files) {
    double start = now();
    DIR *d = opendir(dir);
    if (!d) die(dir);
    int seen = 0;
    while (readdir(d)) seen++;
    closedir(d);
    if (seen < files) die("the list is not complete");
    return (now() - start) / files * 1e6;
}

/* All the measures in one directory. */
static void measure(const char *where, int mb, int files) {
    char dir[PATH_MAX - 32], big[PATH_MAX];
    snprintf(dir, sizeof(dir), "%s/fusecost.d", where);
    snprintf(big, sizeof(big), "%s/big.bin", dir);
    if (mkdir(dir, 0700)) die(dir);
    double w = write_rate(big, mb), r = read_rate(big, mb);
    unlink(big);
    double c = each(dir, files, op_create, "create"), l = list(dir, files);
    double s = each(dir, files, op_stat, "stat"), o = each(dir, files, op_open, "open");
    double d = each(dir, files, op_delete, "delete");
    printf("%6.0f %6.0f %8.1f %6.1f %6.1f %6.1f %8.1f  %s\n", w, r, c, l, s, o, d, where);
    if (rmdir(dir)) die(dir);
}

/* Read the options, then measure each directory. */
int main(int argc, char **argv) {
    int opt, mb = 64, files = 500;
    while ((opt = getopt(argc, argv, "s:n:")) != -1) {
        if (opt == 's') mb = atoi(optarg);
        else if (opt == 'n') files = atoi(optarg);
        else optind = argc;
    }
    if (optind >= argc || mb < 1 || files < 1)
        return fprintf(stderr, "usage: %s [-s MB] [-n FILES] DIR...\n", argv[0]), 2;
    memset(block, 'x', sizeof(block));
    printf("---- MB/s ---- ------------ us per file ------------\n");
    printf(" write   read   create   list   stat   open   delete\n");
    for (int i = optind; i < argc; i++) measure(argv[i], mb, files);
    return 0;
}
