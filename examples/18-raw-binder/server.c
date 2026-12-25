/*
 * server.c - a Binder server that is the context manager of its own device, without libbinder.
 *
 * Usage: server DEVICE       (in a private instance of binderfs, see world.c)
 *
 * It serves two objects: number 0, that any client reaches with handle 0, and a counter that
 * clients receive as the answer to OPEN_COUNTER. The "address" of an object is only a number
 * that the kernel gives back with each transaction; libbinder puts a C++ pointer there.
 */
#include "proto.h"
#include "rawbinder.h"

#include <ctype.h>
#include <stdio.h>
#include <sys/ioctl.h>
#include <unistd.h>

#define COUNTER_ID     0x1000 /* like the address of the weak reference in libbinder */
#define COUNTER_COOKIE 0x2000 /* like the address of the BBinder */

static uint32_t total;

/* [snippet:serve] */
/* Execute one transaction for the context manager. Returns 0 when the server must stop. */
static int serve_root(const struct rb_message *m, struct rb_parcel *in, struct rb_parcel *out)
{
    char text[128];

    switch (m->tr.code) {
    case SHOUT:
        rb_get16s(in, text, sizeof(text));
        printf("server    shout(\"%s\") for pid %d, uid %u, %s\n", text, m->tr.sender_pid,
               m->tr.sender_euid, m->context ? m->context : "(no context)");
        for (char *c = text; *c; c++)
            *c = (char)toupper((unsigned char)*c);
        rb_put16s(out, text);
        break;
    case OPEN_COUNTER:
        /* A local object: the kernel creates a node, and gives a handle to the client. */
        rb_put_object(out, BINDER_TYPE_BINDER, 0, COUNTER_ID, COUNTER_COOKIE);
        break;
    case QUIT:
        printf("server    quit() is one-way: the sender is pid %d\n", m->tr.sender_pid);
        return 0;
    }
    return 1;
}
/* [/snippet] */

int main(int argc, char **argv)
{
    struct rb b;
    struct rb_message m;
    int running = 1;

    if (argc != 2 || rb_open(&b, argv[1], "server", 1) < 0) {
        perror("server DEVICE");
        return 1;
    }
    setvbuf(stdout, NULL, _IOLBF, 0);
    /* [snippet:manager] */
    /* Become the context manager: clients of this device find this object at handle 0. The
     * flag asks the kernel to add the SELinux context of the caller to each transaction. */
    struct flat_binder_object root = {
        .hdr.type = BINDER_TYPE_BINDER,
        .flags = FLAT_BINDER_FLAG_TXN_SECURITY_CTX,
    };
    if (ioctl(b.fd, BINDER_SET_CONTEXT_MGR_EXT, &root) < 0) {
        perror("BINDER_SET_CONTEXT_MGR_EXT");
        return 1;
    }
    rb_command(&b, BC_ENTER_LOOPER, NULL);
    /* [/snippet] */
    while (running && rb_next(&b, &m) == 0) {
        struct rb_parcel in, out = { .size = 0 };

        if (m.cmd != BR_TRANSACTION && m.cmd != BR_TRANSACTION_SEC_CTX)
            continue;
        rb_view(&in, &m);
        if (m.tr.target.ptr == COUNTER_ID) {
            total += rb_get32(&in);
            rb_put32(&out, total);
        } else {
            running = serve_root(&m, &in, &out);
        }
        rb_free(&b, &m);
        if (!(m.tr.flags & TF_ONE_WAY))
            rb_reply(&b, &out);
    }
    printf("server    exits, the kernel tells the clients\n");
    return 0;
}
