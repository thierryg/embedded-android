/*
 * setx.c - set an extended attribute: the labels of SELinux and Smack are stored this way.
 *
 * Usage: setx NAME VALUE FILE...
 */
#include <stdio.h>
#include <string.h>
#include <sys/xattr.h>

/* main: set the attribute NAME on each file; report the errors. */
int main(int argc, char **argv) {
    int failed = 0;
    for (int i = 3; i < argc; i++)
        if (lsetxattr(argv[i], argv[1], argv[2], strlen(argv[2]), 0)) {
            perror(argv[i]);
            failed = 1;
        }
    return failed;
}
