/*
 * rawbinder.h - a very small client library for the Binder driver, without libbinder.
 *
 * It shows what every Android process does with the device: open it, map a receive buffer,
 * and exchange commands (BC_*) and returns (BR_*) with the ioctl BINDER_WRITE_READ.
 * With "trace" set, each command and each return is printed.
 */
#ifndef RAWBINDER_H
#define RAWBINDER_H

#include <linux/android/binder.h>
#include <stddef.h>
#include <stdint.h>

#define RB_MAP_SIZE (128 * 1024)

/* One open binder device. The kernel sees it as one "process" of the context of that device. */
struct rb {
    int fd;
    const char *name; /* printed before each line of the trace */
    void *map;        /* receive buffer: written by the kernel, read-only for us */
    int trace;
    uint8_t returns[512]; /* returns that were read and not yet examined */
    size_t used, size;
};

/* The data of a transaction, and the places in it where an object or a file descriptor is. */
struct rb_parcel {
    uint8_t data[4096];
    size_t size, pos;
    binder_size_t offsets[8];
    size_t objects;
};

/* A transaction or a reply that arrived. The data stays valid until rb_free(). */
struct rb_message {
    uint32_t cmd; /* BR_TRANSACTION, BR_REPLY, BR_DEAD_REPLY... or BR_DEAD_BINDER */
    struct binder_transaction_data tr;
    const char *context; /* SELinux context of the sender, if the node asked for it */
    binder_uintptr_t cookie;
};

int rb_open(struct rb *b, const char *device, const char *name, int trace);
int rb_command(struct rb *b, uint32_t cmd, const void *payload);
int rb_next(struct rb *b, struct rb_message *m);
int rb_call(struct rb *b, uint32_t handle, uint32_t code, uint32_t flags,
            const struct rb_parcel *request, struct rb_message *reply);
int rb_reply(struct rb *b, const struct rb_parcel *p);
int rb_free(struct rb *b, const struct rb_message *m);
const char *rb_name(uint32_t cmd);

void rb_put32(struct rb_parcel *p, uint32_t value);
void rb_put16s(struct rb_parcel *p, const char *text);
void rb_put_object(struct rb_parcel *p, uint32_t type, uint32_t flags, uint64_t id,
                   uint64_t cookie);
void rb_put_token(struct rb_parcel *p, const char *interface);
void rb_view(struct rb_parcel *p, const struct rb_message *m);
uint32_t rb_get32(struct rb_parcel *p);
int rb_get16s(struct rb_parcel *p, char *text, size_t size);
int rb_get_handle(struct rb_parcel *p, uint32_t *handle);

#endif
