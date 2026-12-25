/*
 * confine.c - a native program that confines itself, one mechanism after the other, and
 *             shows after each step which operations the kernel still accepts.
 *
 * Usage: confine DIRECTORY      DIRECTORY is created by the program if it does not exist
 *
 * As root the steps are: cgroup, namespaces, privileges, Landlock, seccomp. Without root only
 * the last three are possible: they are the ones that any process may apply to itself.
 * The order is not free: each step needs something that a later step takes away.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <grp.h>
#include <linux/audit.h>
#include <linux/capability.h>
#include <linux/filter.h>
#include <linux/landlock.h>
#include <linux/seccomp.h>
#include <net/if.h>
#include <sched.h>
#include <signal.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/mount.h>
#include <sys/prctl.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/un.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <unistd.h>

#define NOBODY 9999                                       /* AID_NOBODY */
#define CGROUP "/sys/fs/cgroup/system/opal_confine"
#define MEGABYTE (1024 * 1024)
#define COUNT(array) (sizeof(array) / sizeof((array)[0]))

static const char *directory;                             /* the only place it may write */
static char config[256], state[256];                      /* two files of this directory */
static int root;                                          /* started as root? */

/* ---- The steps. Each function returns 0, or -1 with errno. ---- */

/* write_file: write a short text into a file of the kernel. */
static int write_file(const char *path, const char *text) {
    int fd = open(path, O_WRONLY | O_CLOEXEC), code;
    if (fd < 0) return -1;
    code = write(fd, text, strlen(text)) < 0 ? -1 : 0;
    close(fd);
    return code;
}

/* [snippet:cgroup] */
/* step_cgroup: at most 32 MB of memory for this process and all its children. */
static int step_cgroup(void) {
    if (mkdir(CGROUP, 0755) && errno != EEXIST) return -1;
    if (write_file(CGROUP "/memory.max", "32M")) return -1;
    if (write_file(CGROUP "/memory.swap.max", "0")) return -1;
    /* init gives -1000 to its services: "never kill". With it, a process that reaches the limit
       has no victim to offer, and loops in the kernel for ever instead of being killed. */
    if (write_file("/proc/self/oom_score_adj", "0")) return -1;
    return write_file(CGROUP "/cgroup.procs", "0");       /* 0 means the caller */
}
/* [/snippet] */

/* [snippet:namespaces] */
/* step_namespaces: its own mounts, network and host name. Needs CAP_SYS_ADMIN. */
static int step_namespaces(void) {
    if (unshare(CLONE_NEWNS | CLONE_NEWNET | CLONE_NEWUTS)) return -1;
    /* Without this line, the mounts below would propagate to the whole device. */
    if (mount(NULL, "/", NULL, MS_REC | MS_SLAVE, NULL)) return -1;
    return mount("tmpfs", "/data/system", "tmpfs", MS_NOSUID | MS_NODEV | MS_NOEXEC, "size=64k");
}
/* [/snippet] */

/* [snippet:privileges] */
/* step_privileges: no capability, no UID 0, and no execve() that could give them back. */
static int step_privileges(void) {
    if (getuid() == 0) {
        struct __user_cap_header_struct header = {.version = _LINUX_CAPABILITY_VERSION_3};
        struct __user_cap_data_struct none[2] = {{0}};
        for (int cap = 0; prctl(PR_CAPBSET_READ, cap, 0, 0, 0) >= 0; cap++)
            if (prctl(PR_CAPBSET_DROP, cap, 0, 0, 0)) return -1;
        if (setgroups(0, NULL) || setresgid(NOBODY, NOBODY, NOBODY)) return -1;
        if (setresuid(NOBODY, NOBODY, NOBODY)) return -1;
        if (syscall(__NR_capset, &header, none)) return -1;
    }
    return prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0);
}
/* [/snippet] */

/* [snippet:landlock] */
/* step_landlock: from the whole file system, keep one file to read and one to write. */
static int step_landlock(void) {
    struct landlock_ruleset_attr all = {
        .handled_access_fs = (1ULL << 15) - 1,            /* ABI 3; ABI 5 adds ioctl() */
        .handled_access_net = LANDLOCK_ACCESS_NET_BIND_TCP | LANDLOCK_ACCESS_NET_CONNECT_TCP,
        .scoped = LANDLOCK_SCOPE_ABSTRACT_UNIX_SOCKET | LANDLOCK_SCOPE_SIGNAL,
    };
    const struct { const char *path; __u64 access; } rules[] = {
        {config, LANDLOCK_ACCESS_FS_READ_FILE},
        {state, LANDLOCK_ACCESS_FS_READ_FILE | LANDLOCK_ACCESS_FS_WRITE_FILE},
    };
    int abi = syscall(__NR_landlock_create_ruleset, NULL, 0, LANDLOCK_CREATE_RULESET_VERSION);
    if (abi < 0) return -1;                               /* the module is absent or disabled */
    if (abi < 6) all.scoped = 0;                          /* older: ask what it knows */
    if (abi < 4) all.handled_access_net = 0;
    int set = syscall(__NR_landlock_create_ruleset, &all, sizeof(all), 0);
    for (size_t i = 0; set >= 0 && i < COUNT(rules); i++) {
        struct landlock_path_beneath_attr rule = {.allowed_access = rules[i].access};
        rule.parent_fd = open(rules[i].path, O_PATH | O_CLOEXEC);
        if (syscall(__NR_landlock_add_rule, set, LANDLOCK_RULE_PATH_BENEATH, &rule, 0))
            return -1;
        close(rule.parent_fd);
    }
    return set < 0 ? -1 : syscall(__NR_landlock_restrict_self, set, 0);
}
/* [/snippet] */

#if defined(__x86_64__)
#define ARCHITECTURE AUDIT_ARCH_X86_64
#elif defined(__aarch64__)
#define ARCHITECTURE AUDIT_ARCH_AARCH64
#endif

/* [snippet:seccomp] */
/* The system calls that this program needs, C library included; the others give EPERM. */
static const int allowed[] = {
    __NR_read, __NR_write, __NR_openat, __NR_close, __NR_exit_group, __NR_exit, __NR_mmap,
    __NR_munmap, __NR_mprotect, __NR_madvise, __NR_futex, __NR_clone, __NR_wait4, __NR_getpid,
    __NR_gettid, __NR_rt_sigprocmask, __NR_rt_sigaction, __NR_rt_sigreturn, __NR_kill,
    __NR_prctl, __NR_set_robust_list, __NR_clock_gettime, __NR_fstat, __NR_newfstatat,
};

/* The two values that the filter reads: the architecture, then the number of the call. */
#define LOAD(field) (struct sock_filter)BPF_STMT(BPF_LD | BPF_W | BPF_ABS, \
                                                 offsetof(struct seccomp_data, field))

/* step_seccomp: a filter made of comparisons; it sees numbers, not what pointers show. */
static int step_seccomp(void) {
    struct sock_filter code[4 + 2 * COUNT(allowed) + 1];
    size_t n = 0;
    code[n++] = LOAD(arch);
    code[n++] = (struct sock_filter)BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, ARCHITECTURE, 1, 0);
    code[n++] = (struct sock_filter)BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_KILL_PROCESS);
    code[n++] = LOAD(nr);
    for (size_t i = 0; i < COUNT(allowed); i++) {
        code[n++] = (struct sock_filter)BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, allowed[i], 0, 1);
        code[n++] = (struct sock_filter)BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW);
    }
    code[n++] = (struct sock_filter)BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | EPERM);
    struct sock_fprog program = {.len = n, .filter = code};
    return syscall(__NR_seccomp, SECCOMP_SET_MODE_FILTER, 0, &program);
}
/* [/snippet] */

static const struct step {
    const char *name;
    int (*apply)(void);
    int needs_root;
} steps[] = {
    {"nothing", NULL, 0},
    {"cgroup", step_cgroup, 1},
    {"namespaces", step_namespaces, 1},
    {"privileges", step_privileges, 0},
    {"landlock", step_landlock, 0},
    {"seccomp", step_seccomp, 0},
};

/* ---- The operations. Each function returns 0 if the kernel accepted, or an errno. ---- */

/* open_as: open and close a file. */
static int open_as(const char *path, int flags) {
    int fd = open(path, flags | O_CLOEXEC);
    if (fd < 0) return errno;
    close(fd);
    return 0;
}

/* try_config: read its own configuration. */
static int try_config(void) { return open_as(config, O_RDONLY); }
/* try_state: write its own state. */
static int try_state(void) { return open_as(state, O_WRONLY); }
/* try_hosts: read a file that everybody may read. */
static int try_hosts(void) { return open_as("/system/etc/hosts", O_RDONLY); }
/* try_packages: read a file of system_server; root may, by its capabilities. */
static int try_packages(void) { return open_as("/data/system/packages.xml", O_RDONLY); }
/* try_maps: read the memory map of init, which needs the right to trace it. */
static int try_maps(void) { return open_as("/proc/1/maps", O_RDONLY); }
/* try_chroot: an operation that depends on one capability. */
static int try_chroot(void) { return chroot("/") ? errno : 0; }
/* try_signal: ask whether init could receive a signal, without sending any. */
static int try_signal(void) { return kill(1, 0) ? errno : 0; }

/* try_memory: use 64 MB; the process is killed if its group may not have them. */
static int try_memory(void) {
    char *area = mmap(NULL, 64 * MEGABYTE, PROT_READ | PROT_WRITE,
                      MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (area == MAP_FAILED) return errno;
    for (size_t i = 0; i < 64 * MEGABYTE; i += 4096) area[i] = 1;
    return 0;
}

/* try_network: is there an active network interface other than the loopback? */
static int try_network(void) {
    int fd = socket(AF_INET6, SOCK_DGRAM | SOCK_CLOEXEC, 0), active = 0;
    struct if_nameindex *list = fd < 0 ? NULL : if_nameindex();
    if (!list) return errno;
    for (int i = 0; list[i].if_index; i++) {
        struct ifreq request = {0};
        snprintf(request.ifr_name, sizeof(request.ifr_name), "%s", list[i].if_name);
        if (!ioctl(fd, SIOCGIFFLAGS, &request) && (request.ifr_flags & IFF_UP) &&
            !(request.ifr_flags & IFF_LOOPBACK)) active = 1;
    }
    return active ? 0 : ENETUNREACH;
}

/* try_unix: connect to the abstract socket that the parent opened. */
static int try_unix(void) {
    struct sockaddr_un to = {.sun_family = AF_UNIX, .sun_path = "\0opal-confine"};
    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0) return errno;
    socklen_t size = offsetof(struct sockaddr_un, sun_path) + 13;
    return connect(fd, (struct sockaddr *)&to, size) ? errno : 0;
}

/* try_exec: execute a program of the system. */
static int try_exec(void) {
    int fd = open("/dev/null", O_WRONLY | O_CLOEXEC);
    dup2(fd, 1);
    execl("/system/bin/true", "true", (char *)NULL);
    return errno;
}

/* try_uring: a recent interface with a long history of flaws. The structure is 120 bytes. */
static int try_uring(void) {
    char parameters[120] = {0};
    return syscall(__NR_io_uring_setup, 1, parameters) < 0 ? errno : 0;
}

/* try_userns: create a user namespace, the entrance of most container tools. */
static int try_userns(void) { return unshare(CLONE_NEWUSER) ? errno : 0; }

static const struct probe {
    const char *name;
    int (*attempt)(void);
} probes[] = {
    {"read its configuration", try_config},
    {"write its state", try_state},
    {"use 64 MB of memory", try_memory},
    {"see an active interface", try_network},
    {"read packages.xml", try_packages},
    {"read /proc/1/maps", try_maps},
    {"chroot()", try_chroot},
    {"signal process 1", try_signal},
    {"connect to an abstract socket", try_unix},
    {"read /system/etc/hosts", try_hosts},
    {"execute /system/bin/true", try_exec},
    {"io_uring_setup()", try_uring},
    {"create a user namespace", try_userns},
};

/* attempt: run one operation in a child, because the answer may be a signal. */
static int attempt(const struct probe *probe) {
    int status;
    pid_t pid = fork();
    if (pid == 0) _exit(probe->attempt());
    if (pid < 0 || waitpid(pid, &status, 0) < 0) return errno;
    return WIFSIGNALED(status) ? -WTERMSIG(status) : WEXITSTATUS(status);
}

/* word: the short name of a result. */
static const char *word(int code) {
    static char other[16];
    switch (code) {
    case 0: return "yes";
    case EPERM: return "EPERM";
    case EACCES: return "EACCES";
    case ENOENT: return "ENOENT";
    case EINVAL: return "EINVAL";
    case ECONNREFUSED: return "refused";
    case ENETUNREACH: return "none";
    case -SIGKILL: return "killed";
    }
    snprintf(other, sizeof(other), "%d", code);
    return other;
}

/* status_line: one field of /proc/self/status, without the tabulation. */
static void status_line(const char *field, char *value, size_t size) {
    char line[256];
    FILE *file = fopen("/proc/self/status", "re");
    snprintf(value, size, "-");
    while (file && fgets(line, sizeof(line), file))
        if (!strncmp(line, field, strlen(field)) && line[strlen(field)] == ':')
            sscanf(line + strlen(field) + 1, "%63s", value);
    if (file) fclose(file);
}

struct column {                 /* what one level of confinement gives */
    int error;                  /* errno of the step that failed, or 0 */
    int results[COUNT(probes)];
    char caps[64], nnp[64];
};

/* measure: in a new process, apply the steps up to "last", then try everything. */
static void measure(size_t last, struct column *column) {
    pid_t pid = fork();
    if (pid) {
        waitpid(pid, NULL, 0);
        return;
    }
    for (size_t i = 1; i <= last; i++) {
        if (steps[i].needs_root && !root) continue;
        if (steps[i].apply == step_landlock) {            /* the last moment to read /proc */
            status_line("CapBnd", column->caps, sizeof(column->caps));
            status_line("NoNewPrivs", column->nnp, sizeof(column->nnp));
        }
        if (steps[i].apply()) {
            column->error = errno;
            _exit(1);
        }
    }
    if (last < 4) {
        status_line("CapBnd", column->caps, sizeof(column->caps));
        status_line("NoNewPrivs", column->nnp, sizeof(column->nnp));
    }
    for (size_t i = 0; i < COUNT(probes); i++) column->results[i] = attempt(&probes[i]);
    _exit(0);
}

/* prepare: the directory, its two files, and the abstract socket. */
static int prepare(void) {
    struct sockaddr_un name = {.sun_family = AF_UNIX, .sun_path = "\0opal-confine"};
    uid_t owner = getuid() ? getuid() : NOBODY;
    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    const char *paths[] = {config, state};
    socklen_t size = offsetof(struct sockaddr_un, sun_path) + 13;
    if (bind(fd, (struct sockaddr *)&name, size)) return -1;
    if (listen(fd, 16) || (mkdir(directory, 0700) && errno != EEXIST)) return -1;
    if (chown(directory, owner, owner)) return -1;
    snprintf(config, sizeof(config), "%s/config", directory);
    snprintf(state, sizeof(state), "%s/state", directory);
    for (size_t i = 0; i < COUNT(paths); i++) {
        int file = open(paths[i], O_RDWR | O_CREAT | O_CLOEXEC, 0600);
        if (file < 0 || fchown(file, owner, owner)) return -1;
        close(file);
    }
    return 0;
}

/* main: one column per level, one line per operation. */
int main(int argc, char **argv) {
    root = getuid() == 0;
    if (argc != 2) {
        fprintf(stderr, "usage: confine DIRECTORY\n");
        return 2;
    }
    directory = argv[1];
    if (prepare()) {
        perror(directory);
        return 1;
    }
    struct column *columns = mmap(NULL, sizeof(struct column) * COUNT(steps),
                                  PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0);
    for (size_t s = 0; s < COUNT(steps); s++)
        if (root || !steps[s].needs_root) measure(s, &columns[s]);
    printf("%-30s", "operation / after the step");
    for (size_t s = 0; s < COUNT(steps); s++)
        if (root || !steps[s].needs_root) printf(" %-10s", steps[s].name);
    for (size_t p = 0; p < COUNT(probes); p++) {
        printf("\n%-30s", probes[p].name);
        for (size_t s = 0; s < COUNT(steps); s++)
            if (root || !steps[s].needs_root)
                printf(" %-10s", columns[s].error ? "-" : word(columns[s].results[p]));
    }
    printf("\n");
    for (size_t s = 0; s < COUNT(steps); s++) {
        if (!root && steps[s].needs_root) continue;
        printf("%-10s bounding set %s, no_new_privs %s", steps[s].name, columns[s].caps,
               columns[s].nnp);
        printf(columns[s].error ? ", step refused: %s\n" : "%s\n",
               columns[s].error ? strerror(columns[s].error) : "");
    }
    unlink(config);
    unlink(state);
    rmdir(directory);
    if (root) rmdir(CGROUP);
    return 0;
}
