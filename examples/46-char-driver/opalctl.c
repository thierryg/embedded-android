/*
 * opalctl.c - use the opal driver from user space, on Linux or in Android.
 *
 *   opalctl info             print the period
 *   opalctl set PERIOD_US    change the period
 *   opalctl read N           print N samples, and the losses
 *   opalctl test             check the interface of the driver, errors included
 */
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

#include "opal_ioctl.h"

static int failures;

/* Print the result of one check. */
static void check(const char *what, int good)
{
	printf("%s  %s\n", good ? "ok  " : "FAIL", what);
	failures += !good;
}

/* Read N samples; return the number of holes in their sequence. */
static int read_samples(int fd, int n, int print)
{
	struct opal_sample s[16];
	__u32 next = 0;
	int lost = 0, seen = 0;

	while (seen < n) {
		ssize_t size = read(fd, s, sizeof(s));

		if (size < 0)
			return -1;
		for (int i = 0; i < (int)(size / sizeof(s[0])) && seen < n; i++, seen++) {
			if (seen && s[i].seq != next)
				lost += s[i].seq - next;
			next = s[i].seq + 1;
			if (print)
				printf("%6u  %14.6f s  %4d\n", s[i].seq, s[i].time_ns / 1e9, s[i].value);
		}
	}
	return lost;
}

/* The errors that a driver must return are as important as its results. */
static void test(int fd)
{
	struct opal_config c = { .period_us = 1000 }, old;
	struct pollfd p = { .fd = fd, .events = POLLIN };
	struct opal_sample s[4];
	int nb = open("/dev/opal", O_RDONLY | O_NONBLOCK);

	check("GET_CONFIG", ioctl(fd, OPAL_IOC_GET_CONFIG, &old) == 0 && old.period_us > 0);
	check("SET_CONFIG", ioctl(fd, OPAL_IOC_SET_CONFIG, &c) == 0);
	check("poll() waits for a sample", poll(&p, 1, 1000) == 1 && p.revents == POLLIN);
	check("read() returns whole samples", read(fd, s, sizeof(s) - 1) % sizeof(s[0]) == 0);
	check("100 samples in sequence", read_samples(fd, 100, 0) == 0);
	check("too small a buffer: EINVAL", read(fd, s, 3) == -1 && errno == EINVAL);
	c.period_us = 1;
	check("bad period: EINVAL", ioctl(fd, OPAL_IOC_SET_CONFIG, &c) == -1 && errno == EINVAL);
	c.period_us = 1000, c.flags = 1;
	check("reserved flag: EINVAL", ioctl(fd, OPAL_IOC_SET_CONFIG, &c) == -1 && errno == EINVAL);
	check("unknown command: ENOTTY", ioctl(fd, _IO('o', 0x7f)) == -1 && errno == ENOTTY);
	check("bad pointer: EFAULT", ioctl(fd, OPAL_IOC_GET_CONFIG, (void *)8) == -1 && errno == EFAULT);
	while (read(nb, s, sizeof(s)) > 0)
		;
	check("empty and O_NONBLOCK: EAGAIN", errno == EAGAIN);
	usleep(200000);		/* the fifo holds 64 samples: 200 overflow it */
	check("a slow reader sees the losses", read_samples(fd, 100, 0) > 50);
	ioctl(fd, OPAL_IOC_SET_CONFIG, &old);
	close(nb);
}

int main(int argc, char **argv)
{
	const char *command = argc > 1 ? argv[1] : "info";
	struct opal_config c = { 0 };
	int fd = open("/dev/opal", O_RDWR);

	if (fd < 0) {
		perror("/dev/opal");
		return 1;
	}
	if (!strcmp(command, "test")) {
		test(fd);
	} else if (!strcmp(command, "read")) {
		printf("lost: %d\n", read_samples(fd, argc > 2 ? atoi(argv[2]) : 5, 1));
	} else {
		if (!strcmp(command, "set"))
			c.period_us = argc > 2 ? atoi(argv[2]) : 0;
		if (ioctl(fd, c.period_us ? OPAL_IOC_SET_CONFIG : OPAL_IOC_GET_CONFIG, &c)) {
			perror("ioctl");
			return 1;
		}
		printf("period: %u us\n", c.period_us);
	}
	return failures != 0;
}
