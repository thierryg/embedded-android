// probe.cpp - says what the sandbox of the current process is, and what it refuses.
//
// The same file is compiled twice: with sandbox.cpp as a native program (run by adb shell, by
// root, or by run-as), and in a library that the application loads through JNI. So the barriers
// of Android can be compared for the same code: user and groups, capabilities, seccomp, SELinux,
// mount namespace.
#include "probe.h"

#include <errno.h>
#include <fcntl.h>
#include <linux/io_uring.h>
#include <linux/netlink.h>
#include <netinet/in.h>
#include <sched.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>
#include <sys/mount.h>
#include <sys/ptrace.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>

// Append a formatted line to the report.
static void add(std::string &out, const char *format, ...) {
    char line[512];
    va_list args;
    va_start(args, format);
    vsnprintf(line, sizeof(line), format, args);
    va_end(args);
    out += line;
    out += '\n';
}

// Read a small file of /proc and remove the zero or the newline at its end.
static std::string slurp(const char *path) {
    char buffer[4096];
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    ssize_t n = fd < 0 ? 0 : read(fd, buffer, sizeof(buffer));
    if (fd >= 0) close(fd);
    while (n > 0 && (buffer[n - 1] == '\n' || buffer[n - 1] == 0)) n--;
    return std::string(buffer, n > 0 ? n : 0);
}

// Return the value of one field of /proc/self/status.
static std::string status(const std::string &text, const char *field) {
    size_t at = text.find(std::string("\n") + field + ":\t");
    if (at == std::string::npos) return "?";
    at += strlen(field) + 3;
    return text.substr(at, text.find('\n', at) - at);
}

// Open a file and close it at once: 0, or -1 and errno, like a system call.
static int open_and_close(const char *path, int flags) {
    int fd = open(path, flags | O_CLOEXEC);
    return fd < 0 ? -1 : close(fd);
}

// Each function below is one attempt, with the same convention.
static int read_packages() { return open_and_close("/data/system/packages.xml", O_RDONLY); }
// List the private directories of all the applications.
static int list_data() { return open_and_close("/data/data", O_RDONLY | O_DIRECTORY); }
// See the processes of the other users in /proc.
static int read_init() { return open_and_close("/proc/1/cmdline", O_RDONLY); }
// Read the SELinux policy that the kernel uses.
static int read_policy() { return open_and_close("/sys/fs/selinux/policy", O_RDONLY); }
// Read the messages of the kernel.
static int open_kmsg() { return open_and_close("/dev/kmsg", O_RDONLY); }
// Open the Binder device of the framework.
static int open_binder() { return open_and_close("/dev/binder", O_RDWR); }
// Open the Binder device reserved to the processes of the vendor partition.
static int open_vndbinder() { return open_and_close("/dev/vndbinder", O_RDWR); }
// Create an Internet socket: needs the group inet, given by the permission INTERNET.
static int inet_socket() { return socket(AF_INET, SOCK_STREAM | SOCK_CLOEXEC, 0) < 0 ? -1 : 0; }
// Create a raw socket: needs CAP_NET_RAW.
static int raw_socket() {
    return socket(AF_INET, SOCK_RAW | SOCK_CLOEXEC, IPPROTO_ICMP) < 0 ? -1 : 0;
}
// Bind a routing socket, the first step to read the MAC addresses.
static int netlink_link() {
    struct sockaddr_nl address = {};
    address.nl_family = AF_NETLINK;
    int fd = socket(AF_NETLINK, SOCK_RAW | SOCK_CLOEXEC, NETLINK_ROUTE);
    return fd < 0 ? -1 : bind(fd, (struct sockaddr *)&address, sizeof(address));
}
// Trace init. PTRACE_SEIZE, not PTRACE_ATTACH: root is allowed to do it, and an attached init
// stays stopped when its tracer exits.
static int do_ptrace() { return ptrace(PTRACE_SEIZE, 1, nullptr, nullptr) < 0 ? -1 : 0; }
// Become root.
static int do_setuid() { return syscall(__NR_setresuid, 0, 0, 0); }
// Change the root directory.
static int do_chroot() { return chroot("/"); }
// Mount a file system. Where it is allowed, it happens in a private mount namespace, which
// disappears with the child process: the device is not changed.
static int do_mount() {
    if (geteuid() == 0 && (unshare(CLONE_NEWNS) < 0 ||
                           mount(nullptr, "/", nullptr, MS_REC | MS_PRIVATE, nullptr) < 0))
        return -1;
    return mount("none", "/mnt", "tmpfs", MS_RDONLY, nullptr);
}
// Load an eBPF object (the arguments are wrong on purpose: only the permission matters).
static int do_bpf() { return syscall(__NR_bpf, 0, nullptr, 0) < 0 ? -1 : 0; }
// Use the key rings of the kernel.
static int do_keyctl() { return syscall(__NR_keyctl, 0, -3, 0) < 0 ? -1 : 0; }
// Create an io_uring instance.
static int do_io_uring() {
    struct io_uring_params params = {};
    return syscall(__NR_io_uring_setup, 1, &params) < 0 ? -1 : 0;
}

static const struct {
    const char *name;
    int (*run)();
} attempts[] = {
    {"open /dev/binder", open_binder},
    {"open /dev/vndbinder", open_vndbinder},
    {"open /dev/kmsg", open_kmsg},
    {"read /proc/1/cmdline", read_init},
    {"read /sys/fs/selinux/policy", read_policy},
    {"read /data/system/packages.xml", read_packages},
    {"list /data/data", list_data},
    {"socket(AF_INET)", inet_socket},
    {"socket(AF_INET, SOCK_RAW)", raw_socket},
    {"bind(AF_NETLINK, route)", netlink_link},
    {"ptrace(init)", do_ptrace},
    {"setresuid(0)", do_setuid},
    {"io_uring_setup()", do_io_uring},
    {"bpf()", do_bpf},
    {"keyctl()", do_keyctl},
    {"chroot()", do_chroot},
    {"mount()", do_mount},
};

/* [snippet:attempt] */
// Try one operation in a child process: a system call refused by the seccomp filter does not
// return an error, it raises SIGSYS.
static std::string attempt(int (*run)()) {
    pid_t child = fork();
    if (child == 0) {
        // Restore the default action, or debuggerd writes a tombstone. In an application, ART
        // claims SIGSYS and libsigchain replaces signal(): only the system call reaches the
        // kernel. A structure full of zeros means SIG_DFL.
        char action[64] = {};
        syscall(__NR_rt_sigaction, SIGSYS, action, nullptr, 8);
        _exit(run() == 0 ? 0 : errno);
    }
    int result = 0;
    waitpid(child, &result, 0);
    if (WIFSIGNALED(result))
        return WTERMSIG(result) == SIGSYS ? "SIGSYS (seccomp)" : strsignal(WTERMSIG(result));
    return WEXITSTATUS(result) == 0 ? "allowed" : strerror(WEXITSTATUS(result));
}
/* [/snippet] */

// Execute a file that this process has just written: forbidden to recent applications.
static std::string exec_own_file(const std::string &directory) {
    std::string path = directory + "/probe.sh";
    int fd = open(path.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0700);
    if (fd < 0) return std::string("cannot write: ") + strerror(errno);
    const char script[] = "#!/system/bin/sh\nexit 0\n";
    bool written = write(fd, script, sizeof(script) - 1) == sizeof(script) - 1;
    close(fd);
    pid_t child = fork();
    if (child == 0) {
        execl(path.c_str(), path.c_str(), nullptr);
        _exit(errno);
    }
    int result = 0;
    waitpid(child, &result, 0);
    unlink(path.c_str());
    if (!written) return "cannot write";
    if (WIFSIGNALED(result)) return strsignal(WTERMSIG(result));
    return WEXITSTATUS(result) == 0 ? "allowed" : strerror(WEXITSTATUS(result));
}

// Write the complete report. DIRECTORY is a directory where this process may write.
std::string probe(const std::string &directory) {
    std::string out, text = slurp("/proc/self/status");
    gid_t groups[64];
    int count = getgroups(64, groups);

    add(out, "%-32s %d / %d", "uid / gid", getuid(), getgid());
    std::string list;
    for (int i = 0; i < count; i++) list += (i ? " " : "") + std::to_string(groups[i]);
    add(out, "%-32s %s", "supplementary groups", list.empty() ? "none" : list.c_str());
    add(out, "%-32s %s", "SELinux context", slurp("/proc/self/attr/current").c_str());
    add(out, "%-32s %s", "effective capabilities", status(text, "CapEff").c_str());
    add(out, "%-32s %s", "bounding capabilities", status(text, "CapBnd").c_str());
    add(out, "%-32s %s", "seccomp mode (2 = filter)", status(text, "Seccomp").c_str());
    add(out, "%-32s %s", "no_new_privs", status(text, "NoNewPrivs").c_str());
    for (const auto &a : attempts)
        add(out, "%-32s %s", a.name, attempt(a.run).c_str());
    add(out, "%-32s %s", "exec a file it has written", exec_own_file(directory).c_str());
    return out;
}
