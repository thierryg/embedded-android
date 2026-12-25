/*
 * client.c - the client of server.c: a call, an object received as a result, a one-way call,
 * a notification of death, and a call to a dead object. Without libbinder.
 *
 * Usage: client DEVICE
 */
#include "proto.h"
#include "rawbinder.h"

#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

/* [snippet:transaction] */
/* Send a text to the root object and print the answer. */
static int shout(struct rb *b, const char *text)
{
    struct rb_parcel p = { .size = 0 };
    struct rb_message reply;
    char answer[128];

    rb_put16s(&p, text);
    if (rb_call(b, 0, SHOUT, 0, &p, &reply) != 0)
        return -1;
    rb_view(&p, &reply);
    rb_get16s(&p, answer, sizeof(answer));
    printf("client    the server says \"%s\"\n", answer);
    return rb_free(b, &reply);
}
/* [/snippet] */

/* Ask for the counter, take a reference to it, and use it. Returns its handle. */
static uint32_t use_counter(struct rb *b)
{
    struct rb_parcel p = { .size = 0 };
    struct rb_message reply;
    uint32_t handle = 0;

    if (rb_call(b, 0, OPEN_COUNTER, 0, NULL, &reply) != 0)
        return 0;
    rb_view(&p, &reply);
    rb_get_handle(&p, &handle);
    rb_command(b, BC_ACQUIRE, &handle);
    rb_free(b, &reply);

    for (int i = 0; i < 2; i++) {
        struct rb_parcel number = { .size = 0 };

        rb_put32(&number, 21);
        if (rb_call(b, handle, ADD, 0, &number, &reply) != 0)
            return 0;
        rb_view(&p, &reply);
        printf("client    handle %u: the total is %u\n", handle, rb_get32(&p));
        rb_free(b, &reply);
    }
    return handle;
}

int main(int argc, char **argv)
{
    struct rb b;
    struct rb_message m;
    uint32_t handle;

    if (argc != 2 || rb_open(&b, argv[1], "client", 1) < 0) {
        perror("client DEVICE");
        return 1;
    }
    setvbuf(stdout, NULL, _IOLBF, 0);
    if (shout(&b, "hello") < 0 || (handle = use_counter(&b)) == 0)
        return 1;

    /* [snippet:death] */
    /* Ask to be told when the owner of the counter dies. The cookie is ours; it comes back. */
    struct binder_handle_cookie death = { .handle = handle, .cookie = 0xdead };
    rb_command(&b, BC_REQUEST_DEATH_NOTIFICATION, &death);
    /* Notifications are work for the process, not for one thread: the driver gives them only
     * to a thread that said that it serves the process. */
    rb_command(&b, BC_ENTER_LOOPER, NULL);

    rb_call(&b, 0, QUIT, TF_ONE_WAY, NULL, NULL); /* returns before the server executes it */
    do {
        if (rb_next(&b, &m) < 0) /* read BR_TRANSACTION_COMPLETE, then wait */
            return 1;
    } while (m.cmd != BR_DEAD_BINDER);
    rb_command(&b, BC_DEAD_BINDER_DONE, &m.cookie);

    int result = rb_call(&b, handle, ADD, 0, NULL, &m);
    printf("client    call to the dead object: %d, %s\n", result, rb_name(m.cmd));
    /* [/snippet] */
    return m.cmd == BR_DEAD_REPLY ? 0 : 1;
}
