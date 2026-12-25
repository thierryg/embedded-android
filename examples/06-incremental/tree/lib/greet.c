/* greet.c - the only source of libgreet at the first build */
#include <stdio.h>
#include "greet.h"

/* Return a greeting for this person, in a static buffer. */
const char *greet(const char *who)
{
    static char text[80];
    snprintf(text, sizeof text, "Hello, %s", who);
    return text;
}
