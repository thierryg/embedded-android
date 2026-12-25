/*
 * linux.c - the GNU/Linux side of a hybrid system: a server compiled for glibc, that runs on
 * Android next to Bionic.
 *
 * It listens on an abstract UNIX socket. Such a name lives in the network namespace of the kernel,
 * not in a file system: programs with different C libraries and different roots can share it.
 *
 * Usage: linux [COUNT]      answer COUNT clients (default 1), then exit
 */
#define _GNU_SOURCE
#include <gnu/libc-version.h>
#include <pwd.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/utsname.h>
#include <unistd.h>

int main(int argc, char **argv)
{
    struct sockaddr_un name = { .sun_family = AF_UNIX, .sun_path = "\0org.example.meld" };
    int count = argc > 1 ? atoi(argv[1]) : 1;
    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    struct utsname kernel;

    if (bind(fd, (struct sockaddr *)&name, sizeof(name)) < 0 || listen(fd, 4) < 0) {
        perror("linux");
        return 1;
    }
    uname(&kernel);
    while (count-- > 0) {
        struct ucred peer;
        socklen_t size = sizeof(peer);
        int client = accept(fd, NULL, NULL);
        /* The kernel tells who is at the other end: the base of every permission check. */
        getsockopt(client, SOL_SOCKET, SO_PEERCRED, &peer, &size);
        dprintf(client, "glibc %s on Linux %s, my peer is process %d of user %d, %s\n",
                gnu_get_libc_version(), kernel.release, peer.pid, peer.uid,
                getpwuid(peer.uid) ? "a known user" : "unknown: no /etc/passwd here");
        close(client);
    }
    return 0;
}
