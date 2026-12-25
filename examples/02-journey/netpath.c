/*
 * netpath.c - who takes part in a connect() on Android: the C library, netd, and the kernel.
 *
 * The program is ordinary POSIX code. The C library gives the socket to the daemon netd,
 * through /dev/socket/fwmarkd, before the connection: netd writes a mark on it, and the rules
 * of "ip rule" choose the network from this mark. The same connection is then made with raw
 * system calls: nobody marks the socket.
 *
 * Usage: netpath [ADDRESS [PORT]]       default 127.0.0.1 9, the connection may fail
 */
#include <arpa/inet.h>
#include <errno.h>
#include <netinet/in.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/syscall.h>
#include <unistd.h>

/* [snippet:mark] */
/* Print the mark of a socket; the fields are those of system/netd/include/Fwmark.h. */
static void show(const char *when, int fd)
{
    unsigned mark = 0;
    socklen_t size = sizeof(mark);

    getsockopt(fd, SOL_SOCKET, SO_MARK, &mark, &size);
    printf("%-26s mark 0x%05x: network %u, explicit %u, permission %u\n", when, mark,
           mark & 0xffff, mark >> 16 & 1, mark >> 18 & 3);
}
/* [/snippet] */

int main(int argc, char **argv)
{
    struct sockaddr_in to = { .sin_family = AF_INET, .sin_port = htons(argc > 2 ? atoi(argv[2]) : 9) };
    int fd, raw;

    inet_pton(AF_INET, argc > 1 ? argv[1] : "127.0.0.1", &to.sin_addr);
    fd = socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
    show("after socket()", fd);
    connect(fd, (struct sockaddr *)&to, sizeof(to));
    show("after connect()", fd);
    close(fd);

    raw = syscall(SYS_socket, AF_INET, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
    if (raw < 0) {
        printf("raw socket(): %s\n", strerror(errno));
        return 1;
    }
    syscall(SYS_connect, raw, &to, sizeof(to));
    show("after a raw connect()", raw);
    close(raw);
    return 0;
}
