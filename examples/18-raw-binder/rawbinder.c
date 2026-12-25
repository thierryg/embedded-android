/*
 * rawbinder.c - the protocol of /dev/binder in 250 lines: open, map, write and read commands.
 *
 * Commands to the driver are packed one after the other in the write buffer: a 32-bit code,
 * then a payload whose size is part of the code (_IOC_SIZE). Returns have the same layout.
 */
#include "rawbinder.h"

#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <unistd.h>

#define NAME(x) { x, #x }
static const struct { uint32_t code; const char *text; } names[] = {
    NAME(BC_TRANSACTION), NAME(BC_REPLY), NAME(BC_FREE_BUFFER), NAME(BC_INCREFS),
    NAME(BC_ACQUIRE),
    NAME(BC_RELEASE), NAME(BC_DECREFS), NAME(BC_INCREFS_DONE), NAME(BC_ACQUIRE_DONE),
    NAME(BC_ENTER_LOOPER), NAME(BC_REQUEST_DEATH_NOTIFICATION), NAME(BC_DEAD_BINDER_DONE),
    NAME(BR_ERROR), NAME(BR_OK), NAME(BR_TRANSACTION_SEC_CTX), NAME(BR_TRANSACTION),
    NAME(BR_REPLY),
    NAME(BR_DEAD_REPLY), NAME(BR_TRANSACTION_COMPLETE), NAME(BR_INCREFS), NAME(BR_ACQUIRE),
    NAME(BR_RELEASE), NAME(BR_DECREFS), NAME(BR_NOOP), NAME(BR_SPAWN_LOOPER),
    NAME(BR_DEAD_BINDER),
    NAME(BR_FAILED_REPLY), NAME(BR_FROZEN_REPLY), NAME(BR_ONEWAY_SPAM_SUSPECT),
};

/* Name of a command or of a return. */
const char *rb_name(uint32_t cmd)
{
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); i++)
        if (names[i].code == cmd)
            return names[i].text;
    return "unknown";
}

/* Print one line of the trace: '>' for a command, '<' for a return. */
static void trace(const struct rb *b, char direction, uint32_t cmd, const void *payload)
{
    struct binder_transaction_data tr;
    uint64_t word = 0;

    if (!b->trace)
        return;
    printf("%-7s %c %-30s", b->name, direction, rb_name(cmd));
    switch (cmd) {
    case BC_TRANSACTION:
    case BC_REPLY:
    case BR_TRANSACTION:
    case BR_TRANSACTION_SEC_CTX:
    case BR_REPLY:
        memcpy(&tr, payload, sizeof(tr));
        if (cmd == BC_TRANSACTION)
            printf(" handle %u", tr.target.handle);
        if (cmd == BR_TRANSACTION || cmd == BR_TRANSACTION_SEC_CTX)
            printf(" node 0x%llx from pid %d uid %u", (unsigned long long)tr.target.ptr,
                   tr.sender_pid, tr.sender_euid);
        if (cmd != BC_REPLY && cmd != BR_REPLY)
            printf(" code 0x%x", tr.code);
        printf(" flags 0x%02x, %llu bytes, %llu objects", tr.flags,
               (unsigned long long)tr.data_size,
               (unsigned long long)tr.offsets_size / sizeof(binder_size_t));
        break;
    default:
        if (_IOC_SIZE(cmd) > 0) {
            memcpy(&word, payload, _IOC_SIZE(cmd) < 8 ? _IOC_SIZE(cmd) : 8);
            if (cmd != BC_FREE_BUFFER)
                printf(" 0x%llx", (unsigned long long)word);
        }
    }
    putchar('\n');
}

/* [snippet:open] */
/* Open a device, check the version of the protocol, and map the receive buffer. */
int rb_open(struct rb *b, const char *device, const char *name, int trace)
{
    struct binder_version version;

    b->name = name;
    b->trace = trace;
    b->used = b->size = 0;
    b->fd = open(device, O_RDWR | O_CLOEXEC);
    if (b->fd < 0)
        return -1;
    if (ioctl(b->fd, BINDER_VERSION, &version) < 0 ||
        version.protocol_version != BINDER_CURRENT_PROTOCOL_VERSION) {
        errno = EPROTO;
        return -1;
    }
    /* The kernel copies the incoming data into this area. We may only read it: a mapping
     * with PROT_WRITE is refused. */
    b->map = mmap(NULL, RB_MAP_SIZE, PROT_READ, MAP_PRIVATE | MAP_NORESERVE, b->fd, 0);
    return b->map == MAP_FAILED ? -1 : 0;
}
/* [/snippet] */

/* [snippet:command] */
/* Send one command and do not wait for anything (read_size is 0). */
int rb_command(struct rb *b, uint32_t cmd, const void *payload)
{
    uint8_t buffer[4 + sizeof(struct binder_transaction_data)];
    struct binder_write_read bwr = {
        .write_size = 4 + _IOC_SIZE(cmd),
        .write_buffer = (uintptr_t)buffer,
    };

    memcpy(buffer, &cmd, 4);
    memcpy(buffer + 4, payload, _IOC_SIZE(cmd));
    trace(b, '>', cmd, payload);
    return ioctl(b->fd, BINDER_WRITE_READ, &bwr);
}
/* [/snippet] */

/* Read returns until one of them is a message for the caller. Reference counts are
 * acknowledged here; BR_NOOP and BR_TRANSACTION_COMPLETE need no action. */
int rb_next(struct rb *b, struct rb_message *m)
{
    memset(m, 0, sizeof(*m));
    for (;;) {
        uint32_t cmd;

        if (b->used == b->size) {
            struct binder_write_read bwr = {
                .read_size = sizeof(b->returns), .read_buffer = (uintptr_t)b->returns };

            while (ioctl(b->fd, BINDER_WRITE_READ, &bwr) < 0)
                if (errno != EINTR)
                    return -1;
            b->used = 0;
            b->size = bwr.read_consumed;
        }
        memcpy(&cmd, b->returns + b->used, 4);
        const uint8_t *payload = b->returns + b->used + 4;
        b->used += 4 + _IOC_SIZE(cmd);
        trace(b, '<', cmd, payload);
        m->cmd = cmd;
        switch (cmd) {
        case BR_NOOP:
        case BR_TRANSACTION_COMPLETE:
        case BR_SPAWN_LOOPER:
        case BR_RELEASE:
        case BR_DECREFS:
            break;
        case BR_INCREFS:
            rb_command(b, BC_INCREFS_DONE, payload);
            break;
        case BR_ACQUIRE:
            rb_command(b, BC_ACQUIRE_DONE, payload);
            break;
        case BR_TRANSACTION_SEC_CTX: {
            struct binder_transaction_data_secctx sec;

            memcpy(&sec, payload, sizeof(sec));
            m->tr = sec.transaction_data;
            m->context = (const char *)(uintptr_t)sec.secctx;
            return 0;
        }
        case BR_TRANSACTION:
        case BR_REPLY:
            memcpy(&m->tr, payload, sizeof(m->tr));
            return 0;
        case BR_DEAD_BINDER:
            memcpy(&m->cookie, payload, sizeof(m->cookie));
            return 0;
        default: /* BR_DEAD_REPLY, BR_FAILED_REPLY, BR_FROZEN_REPLY, BR_ERROR */
            return 0;
        }
    }
}

/* Fill the structure of a transaction with the content of a parcel. */
static struct binder_transaction_data describe(const struct rb_parcel *p)
{
    struct binder_transaction_data tr = { .flags = 0 };

    if (p) {
        tr.data_size = p->size;
        tr.offsets_size = p->objects * sizeof(binder_size_t);
        tr.data.ptr.buffer = (uintptr_t)p->data;
        tr.data.ptr.offsets = (uintptr_t)p->offsets;
    }
    return tr;
}

/* [snippet:call] */
/* Call a remote object. Without TF_ONE_WAY, wait for the reply or for an error return. */
int rb_call(struct rb *b, uint32_t handle, uint32_t code, uint32_t flags,
            const struct rb_parcel *request, struct rb_message *reply)
{
    struct binder_transaction_data tr = describe(request);

    tr.target.handle = handle;
    tr.code = code;
    tr.flags = flags;
    if (rb_command(b, BC_TRANSACTION, &tr) < 0)
        return -1;
    if (flags & TF_ONE_WAY)
        return 0;
    if (rb_next(b, reply) < 0)
        return -1;
    return reply->cmd == BR_REPLY ? 0 : 1;
}
/* [/snippet] */

/* Answer the transaction that this thread is executing. */
int rb_reply(struct rb *b, const struct rb_parcel *p)
{
    struct binder_transaction_data tr = describe(p);

    return rb_command(b, BC_REPLY, &tr);
}

/* Give the buffer of a message back to the kernel. */
int rb_free(struct rb *b, const struct rb_message *m)
{
    return rb_command(b, BC_FREE_BUFFER, &m->tr.data.ptr.buffer);
}

/* Append a 32-bit value. */
void rb_put32(struct rb_parcel *p, uint32_t value)
{
    memcpy(p->data + p->size, &value, 4);
    p->size += 4;
}

/* Append an ASCII text as Android sends its strings: the length, then UTF-16, then a final
 * zero, padded to a multiple of 4 bytes. */
void rb_put16s(struct rb_parcel *p, const char *text)
{
    size_t length = strlen(text);

    rb_put32(p, length);
    for (size_t i = 0; i <= length; i++) {
        uint16_t c = (uint8_t)text[i];
        memcpy(p->data + p->size + 2 * i, &c, 2);
    }
    p->size += (2 * (length + 1) + 3) & ~3u;
}

/* [snippet:object] */
/* Append an object. Its position goes to the table of offsets: this is how the driver finds
 * the places that it must translate. After the object, libbinder writes a stability level. */
void rb_put_object(struct rb_parcel *p, uint32_t type, uint32_t flags, uint64_t id,
                   uint64_t cookie)
{
    struct flat_binder_object obj = { .hdr.type = type, .flags = flags, .cookie = cookie };

    if (type == BINDER_TYPE_BINDER)
        obj.binder = id;
    else
        obj.handle = (uint32_t)id;
    p->offsets[p->objects++] = p->size;
    memcpy(p->data + p->size, &obj, sizeof(obj));
    p->size += sizeof(obj);
    rb_put32(p, 0x0c); /* Stability::SYSTEM */
}
/* [/snippet] */

/* Begin a request for an AIDL interface: the header of Parcel::writeInterfaceToken(). */
void rb_put_token(struct rb_parcel *p, const char *interface)
{
    rb_put32(p, 0x80000000u);           /* policy of StrictMode, with PENALTY_GATHER */
    rb_put32(p, 0xffffffffu);           /* no work source */
    rb_put32(p, B_PACK_CHARS('S', 'Y', 'S', 'T'));
    rb_put16s(p, interface);
}

/* Copy a message into a parcel, to read it from its beginning. */
void rb_view(struct rb_parcel *p, const struct rb_message *m)
{
    memset(p, 0, sizeof(*p));
    p->size = m->tr.data_size < sizeof(p->data) ? m->tr.data_size : sizeof(p->data);
    memcpy(p->data, (const void *)(uintptr_t)m->tr.data.ptr.buffer, p->size);
    p->objects = m->tr.offsets_size / sizeof(binder_size_t);
}

/* Read a 32-bit value; 0 after the end. */
uint32_t rb_get32(struct rb_parcel *p)
{
    uint32_t value = 0;

    if (p->pos + 4 <= p->size)
        memcpy(&value, p->data + p->pos, 4);
    p->pos += 4;
    return value;
}

/* Read a string; characters outside ASCII become '?'. Returns -1 if it is null or truncated. */
int rb_get16s(struct rb_parcel *p, char *text, size_t size)
{
    uint32_t length = rb_get32(p);

    text[0] = '\0';
    if (length > sizeof(p->data) || p->pos + 2 * (length + 1) > p->size)
        return -1;
    for (uint32_t i = 0; i < length && i + 1 < size; i++) {
        uint16_t c;
        memcpy(&c, p->data + p->pos + 2 * i, 2);
        text[i] = c < 128 ? (char)c : '?';
        text[i + 1] = '\0';
    }
    p->pos += (2 * (length + 1) + 3) & ~3u;
    return 0;
}

/* Read an object that the driver translated to a handle, and the stability level after it. */
int rb_get_handle(struct rb_parcel *p, uint32_t *handle)
{
    struct flat_binder_object obj;

    if (p->pos + sizeof(obj) > p->size)
        return -1;
    memcpy(&obj, p->data + p->pos, sizeof(obj));
    p->pos += sizeof(obj);
    rb_get32(p);
    *handle = obj.handle;
    return obj.hdr.type == BINDER_TYPE_HANDLE ? 0 : -1;
}
