/*
 * logmini.c - write to logd and read from it with sockets only, without liblog.
 *
 * Usage: logmini write TAG TEXT       one entry of level I in the buffer "main"
 *        logmini read [N]             the last N entries of the buffer "main" (default 5)
 *        logmini size                 the sizes of the buffers, with the text protocol of logd
 *
 * logd has three sockets in /dev/socket: logdw receives entries (datagrams), logdr sends them
 * (seqpacket), and logd takes commands in text (stream).
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/uio.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

#define LOG_ID_MAIN 0
#define PRIORITY_INFO 4 /* ANDROID_LOG_INFO */

/* [snippet:write] */
/* What a program sends to logdw before the message (android_log_header_t in AOSP). The pid and
 * the uid are not there: logd takes them from the kernel, with SO_PASSCRED. */
struct __attribute__((packed)) write_header {
    uint8_t id;      /* the buffer */
    uint16_t tid;
    uint32_t sec, nsec;
};
/* [/snippet] */

/* What logdr sends before each message (struct logger_entry in AOSP). */
struct entry {
    uint16_t len, hdr_size;
    int32_t pid;
    uint32_t tid, sec, nsec, lid, uid;
};

/* Connect to one of the sockets of logd. */
static int connect_to(const char *name, int type)
{
    struct sockaddr_un address = {.sun_family = AF_UNIX};
    int fd = socket(AF_UNIX, type | SOCK_CLOEXEC, 0);

    snprintf(address.sun_path, sizeof(address.sun_path), "/dev/socket/%s", name);
    if (fd < 0 || connect(fd, (struct sockaddr *)&address, sizeof(address)) < 0) {
        perror(address.sun_path);
        exit(1);
    }
    return fd;
}

/* [snippet:send] */
/* Send one entry: the header, the level, the tag and the text, each with its final zero. */
static int write_entry(char *tag, char *text)
{
    struct timespec now;
    uint8_t priority = PRIORITY_INFO;
    int fd = connect_to("logdw", SOCK_DGRAM);

    clock_gettime(CLOCK_REALTIME, &now);
    struct write_header header = {LOG_ID_MAIN, gettid(), now.tv_sec, now.tv_nsec};
    struct iovec parts[] = {
        {&header, sizeof(header)},
        {&priority, 1},
        {tag, strlen(tag) + 1},
        {text, strlen(text) + 1},
    };
    return writev(fd, parts, 4) < 0; /* no answer: a log must never block the program */
}
/* [/snippet] */

/* Ask for the last N entries, and print them. */
static int read_entries(int count)
{
    char request[64];
    union {
        struct entry entry;
        char bytes[5 * 1024 + 1]; /* LOGGER_ENTRY_MAX_LEN */
    } message;
    ssize_t n;
    int fd = connect_to("logdr", SOCK_SEQPACKET);

    snprintf(request, sizeof(request), "dumpAndClose lids=%d tail=%d", LOG_ID_MAIN, count);
    if (write(fd, request, strlen(request) + 1) < 0)
        return 1;
    while ((n = read(fd, &message, sizeof(message) - 1)) > (ssize_t)sizeof(struct entry)) {
        char *priority = message.bytes + message.entry.hdr_size;
        char *tag = priority + 1, *text = tag + strlen(tag) + 1;

        message.bytes[n] = '\0';
        if (text < message.bytes + n)
            printf("pid %d uid %u %c/%s: %s\n", message.entry.pid, message.entry.uid,
                   "??VDIWEF"[*priority & 7], tag, text);
    }
    return 0;
}

/* Send commands on the control socket. */
static int print_sizes(void)
{
    static const char *const names[] = {"main", "radio", "events", "system", "crash"};

    for (size_t id = 0; id < sizeof(names) / sizeof(*names); id++) {
        char text[64];
        int fd = connect_to("logd", SOCK_STREAM);
        int n = snprintf(text, sizeof(text), "getLogSize %zu", id);

        if (write(fd, text, n + 1) < 0 || (n = read(fd, text, sizeof(text) - 1)) <= 0)
            return 1;
        text[n] = '\0';
        printf("%-7s %s bytes\n", names[id], text);
        close(fd);
    }
    return 0;
}

int main(int argc, char **argv)
{
    if (argc == 4 && strcmp(argv[1], "write") == 0)
        return write_entry(argv[2], argv[3]);
    if (argc >= 2 && strcmp(argv[1], "read") == 0)
        return read_entries(argc > 2 ? atoi(argv[2]) : 5);
    if (argc == 2 && strcmp(argv[1], "size") == 0)
        return print_sizes();
    fprintf(stderr, "usage: logmini write TAG TEXT | read [N] | size\n");
    return 2;
}
