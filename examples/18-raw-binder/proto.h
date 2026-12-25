/*
 * proto.h - the private protocol of server.c and client.c: codes of the transactions.
 * An AIDL compiler would generate these numbers from the order of the methods.
 */
#ifndef PROTO_H
#define PROTO_H
enum {
    SHOUT = 1,       /* text -> the same text in capital letters */
    OPEN_COUNTER,    /* nothing -> a new object, owned by the server */
    QUIT,            /* one-way: the server exits */
    ADD = 1,         /* on the counter: number -> the new total */
};
#endif
