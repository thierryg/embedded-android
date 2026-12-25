/* opald.c - a daemon written for init: it does not open its own socket, it inherits it.
 *
 * init creates /dev/socket/opald with the owner, the mode and the SELinux label written in
 * opald.rc, then starts this program with the descriptor in the variable ANDROID_SOCKET_opald.
 * The daemon answers one line per connection, and exits when it is asked to:
 *   status    pid, user, number of requests
 *   crash     abort(): init restarts the service and counts a crash
 *   quit      exit(0): init restarts it too, because the service is not "oneshot"
 */
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

/* [snippet:socket] */
/* control_socket: the descriptor that init has published for this name, or -1.
 * It is what android_get_control_socket() of libcutils does. */
static int control_socket(const char *name)
{
	char variable[64];
	const char *value;

	snprintf(variable, sizeof(variable), "ANDROID_SOCKET_%s", name);
	value = getenv(variable);
	return value ? atoi(value) : -1;
}
/* [/snippet] */

/* main: accept connections one after the other. */
int main(void)
{
	int listener = control_socket("opald");
	unsigned int requests = 0;

	if (listener < 0) {
		fprintf(stderr, "opald: no socket from init: start me with \"start opald\"\n");
		return 1;
	}
	signal(SIGPIPE, SIG_IGN);
	if (listen(listener, 4) < 0) {
		perror("opald: listen");
		return 1;
	}
	for (;;) {
		char line[64] = "", answer[128];
		int client = accept4(listener, NULL, NULL, SOCK_CLOEXEC);

		if (client < 0)
			continue;
		if (read(client, line, sizeof(line) - 1) > 0)
			requests++;
		line[strcspn(line, "\r\n")] = 0;
		snprintf(answer, sizeof(answer), "pid %d uid %d requests %u\n", getpid(), getuid(), requests);
		if (write(client, answer, strlen(answer)) < 0)
			perror("opald: write");
		close(client);
		if (!strcmp(line, "crash"))
			abort();
		if (!strcmp(line, "quit"))
			return 0;
	}
}
