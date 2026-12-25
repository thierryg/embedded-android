/* propwatch.c - wait for changes of properties without polling, with the functions of libc.
 *
 * usage: propwatch SECONDS [NAME...]
 *   without NAME    print every property that changes, whatever its name
 *   with NAME       print only these ones
 *
 * __system_property_wait() sleeps on a futex placed in the shared memory: a change costs
 * nothing to the processes that do not wait.
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/system_properties.h>
#include <time.h>

#define MAX 4096
static struct { const prop_info *info; uint32_t serial; } known[MAX];
static int known_count, name_count, first_pass = 1;
static char **names;
static struct timespec start;

/* elapsed: seconds since the start of the program. */
static double elapsed(void)
{
	struct timespec now;

	clock_gettime(CLOCK_MONOTONIC, &now);
	return (now.tv_sec - start.tv_sec) + (now.tv_nsec - start.tv_nsec) / 1e9;
}

/* show: receive a consistent copy of the name, value and serial of a property. */
static void show(void *cookie, const char *name, const char *value, uint32_t serial)
{
	int wanted = name_count == 0;

	(void)cookie;
	for (int i = 0; i < name_count; i++)
		wanted |= !strcmp(name, names[i]);
	if (wanted) {
		printf("%8.3f  %s = [%s]  serial 0x%08x\n", elapsed(), name, value, serial);
		fflush(stdout);
	}
}

/* [snippet:visit] */
/* visit: compare the serial of one property with the one of the previous pass. */
static void visit(const prop_info *info, void *cookie)
{
	uint32_t serial = __system_property_serial(info);
	int i = 0;

	(void)cookie;
	while (i < known_count && known[i].info != info)
		i++;
	if (i == MAX)
		return;
	if (i == known_count) {
		known[known_count++].info = info;
	} else if (known[i].serial == serial) {
		return;
	}
	known[i].serial = serial;
	if (!first_pass)
		__system_property_read_callback(info, show, NULL);
}
/* [/snippet] */

/* main: one pass to learn the present state, then one pass after each change. */
int main(int argc, char **argv)
{
	uint32_t global;
	double limit;

	if (argc < 2) {
		fprintf(stderr, "usage: propwatch SECONDS [NAME...]\n");
		return 1;
	}
	limit = atof(argv[1]);
	names = argv + 2;
	name_count = argc - 2;
	clock_gettime(CLOCK_MONOTONIC, &start);
	global = __system_property_area_serial();
	__system_property_foreach(visit, NULL);
	first_pass = 0;
	printf("watching %d properties\n", known_count);
	fflush(stdout);
	while (elapsed() < limit) {
		double left = limit - elapsed();
		struct timespec timeout = { (time_t)left, (long)((left - (time_t)left) * 1e9) };

		if (left <= 0 || !__system_property_wait(NULL, global, &global, &timeout))
			break;
		__system_property_foreach(visit, NULL);
	}
	return 0;
}
