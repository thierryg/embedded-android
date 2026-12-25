/*
 * mistakes.c - four classic errors, and what bionic answers to each of them.
 *
 * Usage: mistakes double-free|heap-overflow|string-overflow|double-close|pointer-tag
 *
 * bionic prints its message on the standard error output and in the log, then calls abort(). An
 * ordinary program then gets a tombstone; this one catches SIGABRT, to leave no trace.
 */
#include <android/fdsan.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

/* Hide a value from the compiler: it would find these errors by itself. */
static void *volatile hidden;

/* End without a tombstone. */
static void on_abort(int signal)
{
    (void)signal;
    _exit(3);
}

/* [snippet:heap] */
/* Scudo keeps a header with a checksum before each block: it sees both errors in free(). */
static void double_free(void)
{
    char *block = malloc(100);

    hidden = block;
    free(block);
    free(hidden);
}

/* Write after the end of a block, over the header of the next one. */
static void heap_overflow(void)
{
    char *blocks[64];

    for (int i = 0; i < 64; i++)
        blocks[i] = malloc(100);
    for (int i = 0; i < 64; i++) {
        hidden = blocks[i];
        memset((char *)hidden + 100, 'A', 32);
    }
    for (int i = 0; i < 64; i++)
        free(blocks[i]);
}
/* [/snippet] */

/* FORTIFY: the compiler gives the size of the destination to __strcpy_chk(). */
static void string_overflow(const char *text)
{
    char small[8];

    strcpy(small, text);
    printf("%s\n", small);
}

/* [snippet:fdsan] */
/* fdsan: a descriptor has an owner. fopen() is the owner here, and close() is not. */
static void double_close(void)
{
    FILE *file = fopen("/dev/null", "r");

    close(fileno(file)); /* another thread could now receive the same number... */
    fclose(file);        /* ...and lose its file here */
}
/* [/snippet] */

/* On arm64, the allocator puts a tag in the top byte of its pointers. */
static void pointer_tag(void)
{
    void *block = malloc(100);

    printf("pointer %p, tag 0x%02x\n", block, (unsigned)((uintptr_t)block >> 56));
    free(block);
}

int main(int argc, char **argv)
{
    const char *what = argc > 1 ? argv[1] : "";

    signal(SIGABRT, on_abort);
    if (strcmp(what, "double-free") == 0)
        double_free();
    else if (strcmp(what, "heap-overflow") == 0)
        heap_overflow();
    else if (strcmp(what, "string-overflow") == 0)
        string_overflow("much longer than 8 bytes");
    else if (strcmp(what, "double-close") == 0)
        double_close();
    else if (strcmp(what, "pointer-tag") == 0)
        pointer_tag();
    else
        return 2;
    printf("%s: nothing was detected\n", what);
    return 0;
}
