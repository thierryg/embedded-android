/* libopal.c - the real library. Partners never receive it: they link with its stub. */
#include <stdlib.h>

#include "opal.h"

int opal_default_period = 250;

/* Return the version of the library. */
int opal_version(void) { return 35; }

/* Return the duration of COUNT periods. */
int opal_blink(int count) { return count * opal_default_period; }

/* The fictional light has steps of 10 percent. */
int opal_dim(int percent) { return percent / 10 * 10; }

/* Weak in the interface: a product may leave it out. */
int opal_probe(void) { return 1; }

/* For the code of the vendor only (tag llndk). */
int opal_calibrate(int step) { return step + 1; }

/* Exported for our own tests, but in a block _PRIVATE: no stub ever shows it. */
int opal_self_test(void) { return 0; }

/* Not in the map at all: the version script hides it. */
int opal_secret(void) { return rand(); }
