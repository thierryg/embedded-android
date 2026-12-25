/*
 * opald.c - the daemon that the laboratory confines, in turn, with each security module.
 *
 * Usage: opald          try seven operations, print what the kernel answers
 *        opald --self   the same, after the daemon has confined itself with Landlock
 *
 * The policy that every module expresses is the same: read /etc/opal.conf, write
 * /var/opal/state, and nothing else. The daemon runs as root with all the capabilities, so
 * that every refusal comes from the module and not from the classic permissions.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <linux/landlock.h>
#include <netinet/in.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/prctl.h>
#include <sys/socket.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>

#ifndef LANDLOCK_SCOPE_SIGNAL
#define LANDLOCK_SCOPE_SIGNAL (1ULL << 1)
#endif

/* The attributes of ABI 6: the headers of an older distribution stop before "scoped". */
struct ruleset {
    __u64 fs, net, scoped;
};

/* report: print the name of an operation and its result; code is 0 or an errno. */
static void report(const char *name, int code) {
    printf("%-28s %s\n", name, code ? strerror(code) : "allowed");
    fflush(stdout);
}

/* open_as: open a file and close it; return 0 or errno. */
static int open_as(const char *path, int flags) {
    int fd = open(path, flags | O_CLOEXEC, 0600);
    if (fd < 0) return errno;
    close(fd);
    return 0;
}

/* run: execute a program in a child; return 0 or the errno of execve(). */
static int run(const char *path) {
    int status;
    pid_t pid = fork();
    if (pid == 0) {
        execl(path, path, "-c", "exit 0", (char *)NULL);
        _exit(errno);
    }
    if (pid < 0 || waitpid(pid, &status, 0) < 0) return errno;
    return WIFEXITED(status) ? WEXITSTATUS(status) : EINTR;
}

/* connect_tcp: connect to a closed port of the loopback; "refused" means that it was tried. */
static int connect_tcp(void) {
    struct sockaddr_in to = {.sin_family = AF_INET, .sin_port = htons(9)};
    int fd = socket(AF_INET, SOCK_STREAM | SOCK_CLOEXEC, 0), code;
    if (fd < 0) return errno;
    to.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    code = connect(fd, (struct sockaddr *)&to, sizeof(to)) ? errno : 0;
    close(fd);
    return code == ECONNREFUSED ? 0 : code;
}

/* [snippet:landlock] */
/* allow: add one file or directory to the rule set. */
static int allow(int set, const char *path, __u64 access) {
    struct landlock_path_beneath_attr rule = {.allowed_access = access};
    int code;
    rule.parent_fd = open(path, O_PATH | O_CLOEXEC);
    code = syscall(SYS_landlock_add_rule, set, LANDLOCK_RULE_PATH_BENEATH, &rule, 0);
    close(rule.parent_fd);
    return code;
}

/* confine_self: the policy of the daemon, written in the daemon. Needs no privilege. */
static int confine_self(void) {
    struct ruleset all = {
        .fs = (1ULL << 15) - 1,   /* the 15 rights of ABI 3 on files: all refused by default */
        .net = 3,                 /* bind() and connect() in TCP (ABI 4) */
        .scoped = LANDLOCK_SCOPE_SIGNAL,                                          /* ABI 6 */
    };
    int set = syscall(SYS_landlock_create_ruleset, &all, sizeof(all), 0);
    if (set < 0) return -1;
    if (allow(set, "/etc/opal.conf", LANDLOCK_ACCESS_FS_READ_FILE) ||
        allow(set, "/var/opal/state",
              LANDLOCK_ACCESS_FS_READ_FILE | LANDLOCK_ACCESS_FS_WRITE_FILE))
        return -1;
    if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0)) return -1;
    return syscall(SYS_landlock_restrict_self, set, 0);   /* no way back from here */
}
/* [/snippet] */

/* main: confine the process if asked, then try the operations. */
int main(int argc, char **argv) {
    if (argc > 1 && !strcmp(argv[1], "--self") && confine_self()) {
        perror("landlock");
        return 1;
    }
    report("read the configuration", open_as("/etc/opal.conf", O_RDONLY));
    report("write the state", open_as("/var/opal/state", O_WRONLY));
    report("read another secret", open_as("/etc/secret", O_RDONLY));
    report("write the configuration", open_as("/etc/opal.conf", O_WRONLY));
    report("execute a shell", run("/bin/sh"));
    report("connect to a TCP port", connect_tcp());
    report("signal process 1", kill(1, SIGURG) ? errno : 0);   /* ignored by default */
    return 0;
}
