/*
 * update.c - change a configuration file in several ways, then cut the power of its file system.
 *
 *   update METHOD FILE nosync|checkpoint BYTES
 *
 * BYTES is the size of the new configuration, "speed=2" and a filler. The methods:
 *
 *     truncate      open with O_TRUNC, write, close
 *     rename        write FILE.new, close, rename it over FILE
 *     rename-sync   the same, with fsync() before the rename
 *     append        add 100 records at the end of FILE
 *     append-sync   the same, with fsync() after each record
 *
 * FILE must be on a test volume in f2fs. The last system call of the program is the ioctl
 * F2FS_IOC_SHUTDOWN: from there the file system writes nothing more, as after a power cut.
 * "nosync" stops at once; "checkpoint" writes the metadata of f2fs first, which happens at any
 * time on a real device (another program calls fsync, a timer), but not the data of the files.
 */
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <linux/f2fs.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

static char text[65536];

/* Print the error of the last call and stop. */
static void die(const char *what) {
    fprintf(stderr, "update: %s: %s\n", what, strerror(errno));
    exit(1);
}

/* Write a string to a file opened with these flags; call fsync() if asked. */
static void put(const char *path, int flags, const char *data, int sync) {
    int fd = open(path, O_WRONLY | O_CREAT | O_CLOEXEC | flags, 0600);
    if (fd < 0 || write(fd, data, strlen(data)) < 0 || (sync && fsync(fd)) || close(fd))
        die(path);
}

/* [snippet:rename] */
/* Replace a file: after a power cut, its content is the old one or the new one. */
static void replace(const char *path, const char *data, int sync) {
    char tmp[PATH_MAX];
    snprintf(tmp, sizeof(tmp), "%s.new", path);
    put(tmp, O_TRUNC, data, sync);      /* sync: the data are on the storage before the name */
    if (rename(tmp, path))
        die("rename");
}
/* [/snippet] */

int main(int argc, char **argv) {
    if (argc != 5) {
        fprintf(stderr, "usage: update METHOD FILE nosync|checkpoint BYTES\n");
        return 2;
    }
    const char *method = argv[1], *path = argv[2];
    __u32 how = strcmp(argv[3], "nosync") ? F2FS_GOING_DOWN_METASYNC : F2FS_GOING_DOWN_NOSYNC;
    int sync_it = strstr(method, "-sync") != NULL;
    int volume = open(path, O_RDONLY | O_CLOEXEC);
    if (volume < 0)
        die(path);
    size_t size = strtoul(argv[4], NULL, 0);
    memset(text, '#', size < sizeof(text) ? size : sizeof(text) - 1);
    memcpy(text, "speed=2\n", 8);

    if (!strcmp(method, "truncate")) {
        put(path, O_TRUNC, text, 0);
    } else if (!strncmp(method, "rename", 6)) {
        replace(path, text, sync_it);
    } else if (!strncmp(method, "append", 6)) {
        for (int i = 0; i < 100; i++)
            put(path, O_APPEND, "record\n", sync_it);
    } else {
        fprintf(stderr, "update: unknown method %s\n", method);
        return 2;
    }
    if (ioctl(volume, F2FS_IOC_SHUTDOWN, &how))
        die("F2FS_IOC_SHUTDOWN");
    return 0;
}
