/* client.c - a program of a partner, linked with the stub of libopal.so only. */
#include <stdio.h>

#include "opal.h"

/* Call one function of each level and print the results. */
int main(void)
{
    printf("libopal %d, period %d ms\n", opal_version(), opal_default_period);
    printf("3 blinks take %d ms\n", opal_blink(3));
    if (__builtin_available(android 35, *))
        printf("dim 47%% gives %d%%\n", opal_dim(47));
    return 0;
}
