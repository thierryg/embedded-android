/*
 * states.c - what a caller gets when the target is full, frozen, or dead.
 *
 * Usage: states DEVICE       (in a private instance of binderfs, see world.c)
 *
 * A child process is the server: it maps 128 KB and answers with an empty parcel. The parent
 * looks for the largest transactions, freezes the child as ActivityManager freezes a cached
 * application, thaws it, and kills it.
 */
#include "rawbinder.h"

#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/prctl.h>
#include <sys/wait.h>
#include <unistd.h>

enum { WORK = 1, SLOW = 2 };

/* The server: answer everything; SLOW keeps the buffer for one second before freeing it. */
static void serve(const char *device)
{
    struct rb b;
    struct rb_message m;
    int zero = 0;

    prctl(PR_SET_PDEATHSIG, SIGKILL);
    if (rb_open(&b, device, "server", 0) < 0 || ioctl(b.fd, BINDER_SET_CONTEXT_MGR, &zero) < 0)
        exit(1);
    rb_command(&b, BC_ENTER_LOOPER, NULL);
    while (rb_next(&b, &m) == 0) {
        if (m.cmd != BR_TRANSACTION)
            continue;
        if (m.tr.code == SLOW)
            sleep(1);
        rb_free(&b, &m);
        if (!(m.tr.flags & TF_ONE_WAY))
            rb_reply(&b, NULL);
    }
    exit(0);
}

/* Send SIZE bytes, and return the last answer of the driver about this transaction. */
static uint32_t attempt(struct rb *b, uint32_t code, uint32_t flags, size_t size)
{
    static uint8_t data[2 * RB_MAP_SIZE];
    struct binder_transaction_data tr = { .code = code, .flags = flags, .data_size = size };
    struct rb_message m;

    tr.data.ptr.buffer = (uintptr_t)data;
    rb_command(b, BC_TRANSACTION, &tr);
    if (flags & TF_ONE_WAY) { /* nothing to wait for: read only what is already there */
        fcntl(b->fd, F_SETFL, O_RDWR | O_NONBLOCK);
        int result = rb_next(b, &m);
        fcntl(b->fd, F_SETFL, O_RDWR);
        return result < 0 ? BR_TRANSACTION_COMPLETE : m.cmd;
    }
    rb_next(b, &m);
    if (m.cmd == BR_REPLY)
        rb_free(b, &m);
    return m.cmd;
}

/* Find by dichotomy the largest transaction that is accepted. */
static size_t largest(struct rb *b, uint32_t flags, uint32_t good)
{
    size_t low = 0, high = 2 * RB_MAP_SIZE;

    while (high - low > 1) {
        size_t middle = (low + high) / 2;
        uint32_t result = attempt(b, WORK, flags, middle);

        if (result == good || result == BR_ONEWAY_SPAM_SUSPECT)
            low = middle;
        else
            high = middle;
        usleep(2000); /* let the server free the buffer of a one-way transaction */
    }
    return low;
}

/* Print the answer of the driver, and the errno behind a BR_FAILED_REPLY. */
static void show(struct rb *b, const char *what, uint32_t answer)
{
    struct binder_extended_error error = { .command = BR_OK };

    printf("%-30s %s", what, answer == BR_TRANSACTION_PENDING_FROZEN
                                 ? "BR_TRANSACTION_PENDING_FROZEN" : rb_name(answer));
    if (answer == BR_FAILED_REPLY && ioctl(b->fd, BINDER_GET_EXTENDED_ERROR, &error) == 0)
        printf(", extended error: %s", strerror(-error.param));
    putchar('\n');
}

/* [snippet:freeze] */
/* Freeze or thaw the Binder activity of a process, for all its devices. */
static int freeze(struct rb *b, pid_t pid, int enable)
{
    struct binder_freeze_info info = {
        .pid = (uint32_t)pid, .enable = (uint32_t)enable, .timeout_ms = 100 };

    return ioctl(b->fd, BINDER_FREEZE, &info);
}
/* [/snippet] */

int main(int argc, char **argv)
{
    struct rb b;
    uint32_t on = 1;
    pid_t pid;

    if (argc != 2)
        return 2;
    if ((pid = fork()) == 0)
        serve(argv[1]);
    usleep(100000);
    if (rb_open(&b, argv[1], "client", 0) < 0) {
        perror(argv[1]);
        return 1;
    }
    setvbuf(stdout, NULL, _IOLBF, 0);
    printf("the server maps %d bytes\n", RB_MAP_SIZE);
    printf("largest synchronous call:      %zu bytes\n", largest(&b, 0, BR_REPLY));
    show(&b, "one byte more:", attempt(&b, WORK, 0, RB_MAP_SIZE + 1));
    printf("largest one-way call:          %zu bytes\n",
           largest(&b, TF_ONE_WAY, BR_TRANSACTION_COMPLETE));

    ioctl(b.fd, BINDER_ENABLE_ONEWAY_SPAM_DETECTION, &on);
    for (int i = 1; i <= 20; i++) {
        uint32_t answer = attempt(&b, i == 1 ? SLOW : WORK, TF_ONE_WAY, 8000);

        if (answer != BR_TRANSACTION_COMPLETE) {
            char what[40];

            snprintf(what, sizeof(what), "one-way call %d of 8000 bytes:", i);
            show(&b, what, answer);
            if (answer == BR_FAILED_REPLY)
                break;
        }
    }
    sleep(1);

    printf("%-30s %s\n", "BINDER_FREEZE:", freeze(&b, pid, 1) == 0 ? "done" : strerror(errno));
    show(&b, "call to a frozen process:", attempt(&b, WORK, 0, 4));
    show(&b, "one-way to a frozen process:", attempt(&b, WORK, TF_ONE_WAY, 4));
    struct binder_frozen_status_info status = { .pid = (uint32_t)pid };
    ioctl(b.fd, BINDER_GET_FROZEN_INFO, &status);
    printf("%-30s sync_recv=%u async_recv=%u\n", "BINDER_GET_FROZEN_INFO:",
           status.sync_recv, status.async_recv);
    freeze(&b, pid, 0);
    show(&b, "after the thaw:", attempt(&b, WORK, 0, 4));

    kill(pid, SIGKILL);
    waitpid(pid, NULL, 0);
    show(&b, "call to a dead process:", attempt(&b, WORK, 0, 4));
    return 0;
}
