/*
 * sm.c - talk to servicemanager without libbinder.
 *
 * Usage: sm [-v] [-d DEVICE] ping | list | get NAME
 *
 *   ping       send PING_TRANSACTION to handle 0
 *   list       call IServiceManager.listServices()
 *   get NAME   call IServiceManager.checkService(), then ask the service for its interface
 *   -v         print the commands and the returns of the driver
 */
#include "rawbinder.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

/* Codes of the transactions: the order of the methods in IServiceManager.aidl. */
enum { CHECK_SERVICE = 3, LIST_SERVICES = 6 };
#define PING      B_PACK_CHARS('_', 'P', 'N', 'G')
#define INTERFACE B_PACK_CHARS('_', 'N', 'T', 'F')
#define MANAGER "android.os.IServiceManager"

/* Send PING_TRANSACTION, which libbinder answers itself with an empty parcel. */
static int ping(struct rb *b, uint32_t handle)
{
    struct rb_message reply;

    if (rb_call(b, handle, PING, 0, NULL, &reply) != 0) {
        printf("no answer: %s\n", rb_name(reply.cmd));
        return 1;
    }
    printf("handle %u is alive\n", handle);
    return rb_free(b, &reply);
}

/* Print the names of all the services. */
static int list(struct rb *b)
{
    struct rb_parcel p = { .size = 0 };
    struct rb_message reply;
    char name[256];
    uint32_t count;

    rb_put_token(&p, MANAGER);
    rb_put32(&p, 0x0f); /* DUMP_FLAG_PRIORITY_ALL */
    if (rb_call(b, 0, LIST_SERVICES, 0, &p, &reply) != 0)
        return 1;
    /* The answer is larger than our parcel: read it where the kernel put it. */
    const uint8_t *data = (const uint8_t *)(uintptr_t)reply.tr.data.ptr.buffer;
    const uint8_t *end = data + reply.tr.data_size;
    int32_t exception;
    memcpy(&exception, data, 4);
    memcpy(&count, data + 4, 4);
    data += 8;
    for (uint32_t i = 0; exception == 0 && i < count && data < end; i++) {
        uint32_t length;
        memcpy(&length, data, 4);
        for (uint32_t c = 0; c < length && c < sizeof(name) - 1; c++) {
            name[c] = (char)data[4 + 2 * c];
            name[c + 1] = '\0';
        }
        puts(name);
        data += 4 + ((2 * (length + 1) + 3) & ~3u);
    }
    printf("%u services, %llu bytes at %p\n", count, (unsigned long long)reply.tr.data_size,
           (void *)(uintptr_t)reply.tr.data.ptr.buffer);
    return rb_free(b, &reply);
}

/* [snippet:get] */
/* Ask the service manager for a service, keep its handle, and call it. */
static int get(struct rb *b, const char *service)
{
    struct rb_parcel p = { .size = 0 };
    struct rb_message reply;
    uint32_t handle, exception;
    char interface[256];

    rb_put_token(&p, MANAGER);
    rb_put16s(&p, service);
    if (rb_call(b, 0, CHECK_SERVICE, 0, &p, &reply) != 0)
        return 1;
    rb_view(&p, &reply);
    exception = rb_get32(&p);
    if (exception != 0 || rb_get_handle(&p, &handle) < 0) {
        printf("%s: not found, or not allowed\n", service);
        rb_free(b, &reply);
        return 1;
    }
    /* The buffer of the reply holds the only reference to the handle: take one of our own
     * before giving the buffer back. */
    rb_command(b, BC_ACQUIRE, &handle);
    rb_free(b, &reply);

    if (rb_call(b, handle, INTERFACE, 0, NULL, &reply) != 0)
        return 1;
    rb_view(&p, &reply);
    rb_get16s(&p, interface, sizeof(interface));
    printf("%s: handle %u, interface %s\n", service, handle, interface);
    rb_free(b, &reply);
    return rb_command(b, BC_RELEASE, &handle);
}
/* [/snippet] */

int main(int argc, char **argv)
{
    const char *device = "/dev/binder";
    struct rb b;
    int option, verbose = 0;

    while ((option = getopt(argc, argv, "vd:")) != -1) {
        if (option == 'v')
            verbose = 1;
        else if (option == 'd')
            device = optarg;
        else
            return 2;
    }
    argc -= optind;
    argv += optind;
    if (rb_open(&b, device, "sm", verbose) < 0) {
        perror(device);
        return 1;
    }
    if (argc == 1 && strcmp(argv[0], "ping") == 0)
        return ping(&b, 0);
    if (argc == 1 && strcmp(argv[0], "list") == 0)
        return list(&b);
    if (argc == 2 && strcmp(argv[0], "get") == 0)
        return get(&b, argv[1]);
    fprintf(stderr, "usage: sm [-v] [-d DEVICE] ping | list | get NAME\n");
    return 2;
}
