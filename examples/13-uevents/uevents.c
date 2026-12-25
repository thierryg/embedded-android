/* uevents.c - listen to the messages that the kernel sends when a device appears, changes,
 * or disappears: what ueventd and vold do.
 *
 * usage: uevents SECONDS [ACTION]      run as root; ACTION is add, remove, change, bind...
 *
 * The messages come through a netlink socket. Each one is "ACTION@DEVPATH", then KEY=VALUE
 * strings, separated by zero bytes. Anybody can send netlink messages to a process: a
 * daemon must check that the sender is the kernel.
 */
#include <linux/netlink.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

/* [snippet:open] */
/* open_uevents: a socket that receives the group 1, the messages of the kernel. */
static int open_uevents(void)
{
	struct sockaddr_nl address = { .nl_family = AF_NETLINK, .nl_groups = 1 };
	int size = 256 * 1024;
	int fd = socket(PF_NETLINK, SOCK_DGRAM | SOCK_CLOEXEC, NETLINK_KOBJECT_UEVENT);

	if (fd < 0)
		return -1;
	/* A burst of events must not overflow the queue while the program is busy. */
	setsockopt(fd, SOL_SOCKET, SO_RCVBUFFORCE, &size, sizeof(size));
	if (bind(fd, (struct sockaddr *)&address, sizeof(address)) < 0) {
		close(fd);
		return -1;
	}
	return fd;
}
/* [/snippet] */

/* value: find "KEY=" among the strings of a message. */
static const char *value(const char *message, const char *end, const char *key)
{
	size_t length = strlen(key);

	for (const char *s = message; s < end; s += strlen(s) + 1)
		if (!strncmp(s, key, length) && s[length] == '=')
			return s + length + 1;
	return "-";
}

/* main: print one line per event until the time is over. */
int main(int argc, char **argv)
{
	const char *action = argc > 2 ? argv[2] : "";
	struct pollfd p = { .events = POLLIN };
	time_t end;
	int count = 0;

	if (argc < 2) {
		fprintf(stderr, "usage: uevents SECONDS [ACTION]\n");
		return 1;
	}
	p.fd = open_uevents();
	if (p.fd < 0) {
		perror("uevents");
		return 1;
	}
	end = time(NULL) + atoi(argv[1]);
	while (time(NULL) < end) {
		char message[8192 + 1];
		struct sockaddr_nl sender;
		socklen_t length = sizeof(sender);
		ssize_t n;

		if (poll(&p, 1, 200) <= 0)
			continue;
		n = recvfrom(p.fd, message, sizeof(message) - 1, 0, (struct sockaddr *)&sender, &length);
		if (n <= 0 || sender.nl_pid != 0)	/* 0 is the kernel */
			continue;
		message[n] = 0;
		if (*action && strcmp(value(message, message + n, "ACTION"), action))
			continue;
		printf("%-7s %-10s %-14s %s\n", value(message, message + n, "ACTION"),
		       value(message, message + n, "SUBSYSTEM"), value(message, message + n, "DEVNAME"),
		       value(message, message + n, "DEVPATH"));
		fflush(stdout);
		count++;
	}
	printf("%d events\n", count);
	return 0;
}
