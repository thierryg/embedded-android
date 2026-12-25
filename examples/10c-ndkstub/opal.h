/* opal.h - header that goes to partners with the stub of libopal.so. */
#ifndef OPAL_H
#define OPAL_H
#include <sys/cdefs.h>

__BEGIN_DECLS
/* Default period of the light, in milliseconds. */
extern int opal_default_period;
/* Return the version of the library, for example 35. */
int opal_version(void) __INTRODUCED_IN(33);
/* Blink COUNT times; return the total duration in milliseconds. */
int opal_blink(int count) __INTRODUCED_IN(34);
/* Set the light to PERCENT; return the value that the hardware accepts. */
int opal_dim(int percent) __INTRODUCED_IN(35);
__END_DECLS
#endif
