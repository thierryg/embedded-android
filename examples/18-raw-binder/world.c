/*
 * world.c - run a command in a private Binder world, without disturbing the system.
 *
 * Usage: world [-s] [-b SOURCE:TARGET]... COMMAND [ARGUMENT]...     (as root)
 *
 *   -s                 also start a servicemanager for this world
 *   -b SOURCE:TARGET   bind mount a file or a directory, seen by this world only
 *
 * The command gets its own mount namespace and, on /dev/binderfs, a new instance of binderfs.
 * /dev/binder is a link to /dev/binderfs/binder: libbinder, unchanged, uses the new device. No
 * process of the system can call this world, and this world sees no service of the system.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <sched.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mount.h>
#include <sys/prctl.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

#include "rawbinder.h"

/* Print the reason of the failure and stop. */
static void die(const char *what)
{
    fprintf(stderr, "world: %s: %s\n", what, strerror(errno));
    exit(1);
}

/* [snippet:world] */
/* Leave the mount namespace of the system. The mounts of Android are "shared": without
 * MS_PRIVATE, what we mount would appear in all the processes of the device. */
static void leave_system(void)
{
    if (unshare(CLONE_NEWNS) < 0)
        die("unshare (are you root?)");
    if (mount(NULL, "/", NULL, MS_REC | MS_PRIVATE, NULL) < 0)
        die("cannot make the mounts private");
}

/* Mount a new instance of binderfs. It contains binder, hwbinder and vndbinder, all new. */
static void new_binderfs(void)
{
    if (mount("binder", "/dev/binderfs", "binder", 0, "max=16,stats=global") < 0)
        die("mount binderfs");
    chmod("/dev/binderfs/binder", 0666);
}
/* [/snippet] */

/* Start a servicemanager on the new device and wait until it answers at handle 0. */
static pid_t start_manager(void)
{
    pid_t pid = fork();

    if (pid == 0) {
        prctl(PR_SET_PDEATHSIG, SIGKILL);
        execl("/system/bin/servicemanager", "servicemanager", NULL);
        _exit(127);
    }
    for (int i = 0; i < 100; i++) {
        struct rb b;
        struct rb_message reply;

        if (rb_open(&b, "/dev/binder", "world", 0) == 0 &&
            rb_call(&b, 0, B_PACK_CHARS('_', 'P', 'N', 'G'), 0, NULL, &reply) == 0) {
            close(b.fd);
            return pid;
        }
        close(b.fd);
        usleep(20000);
    }
    die("servicemanager does not answer");
    return -1;
}

int main(int argc, char **argv)
{
    int option, manager = 0, status = 1;
    pid_t manager_pid = 0, pid;
    const char *binds[16];
    size_t count = 0;

    while ((option = getopt(argc, argv, "+sb:")) != -1) {
        if (option == 's')
            manager = 1;
        else if (option == 'b' && strchr(optarg, ':') && count < 16)
            binds[count++] = optarg;
        else
            return 2;
    }
    if (optind == argc) {
        fprintf(stderr, "usage: world [-s] [-b SOURCE:TARGET]... COMMAND [ARGUMENT]...\n");
        return 2;
    }
    leave_system();
    new_binderfs();
    for (size_t i = 0; i < count; i++) {
        char *source = strdup(binds[i]), *target = strchr(source, ':');

        *target++ = '\0';
        if (mount(source, target, NULL, MS_BIND, NULL) < 0)
            die(target);
        free(source);
    }
    if (manager)
        manager_pid = start_manager();
    pid = fork();
    if (pid == 0) {
        execvp(argv[optind], argv + optind);
        die(argv[optind]);
    }
    while (waitpid(pid, &status, 0) < 0 && errno == EINTR)
        ;
    if (manager_pid > 0)
        kill(manager_pid, SIGKILL);
    return WIFEXITED(status) ? WEXITSTATUS(status) : 1;
}
