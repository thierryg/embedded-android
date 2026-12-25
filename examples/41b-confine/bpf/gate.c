/*
 * gate.c - load the two programs of gate.bpf.c, attach them to one cgroup, show their effect.
 *
 * Usage: gate gate.bpf.o
 *
 * Without library, to show what bpf(2) needs: the instructions, taken from the section of the
 * ELF file, and the number of the hook in the types (BTF) of the running kernel. A real tool
 * uses libbpf. The programs are attached with links: when this process ends, for any reason,
 * they are gone. Only the processes of the new cgroup are concerned. Needs root.
 */
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/bpf.h>
#include <linux/btf.h>
#include <netinet/in.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>

#define LSM_CGROUP 43                 /* BPF_LSM_CGROUP, Linux 6.0; older headers lack it */

static char log_text[4096];                             /* what the verifier says */

/* bpf: the system call; the C library has no wrapper for it. */
static int bpf(enum bpf_cmd command, union bpf_attr *attr) {
    return syscall(__NR_bpf, command, attr, sizeof(*attr));
}

/* slurp: read a whole file; the files of /sys do not announce their size. */
static char *slurp(const char *path, size_t *size) {
    char *data = NULL;
    size_t room = 0;
    ssize_t n = 1;
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    for (*size = 0; fd >= 0 && n > 0; *size += n > 0 ? n : 0) {
        if (*size == room) data = realloc(data, room = room ? room * 2 : 1 << 20);
        if (!data) break;
        n = read(fd, data + *size, room - *size);
    }
    if (fd >= 0) close(fd);
    return data;
}

/* hook_id: the number of the function "bpf_lsm_NAME" in the types of the kernel, or -1. */
static int hook_id(const char *name) {
    static char *btf;
    char wanted[64];
    size_t size;
    if (!btf && !(btf = slurp("/sys/kernel/btf/vmlinux", &size))) return -1;
    const struct btf_header *header = (void *)btf;
    const char *strings = btf + header->hdr_len + header->str_off;
    const char *at = btf + header->hdr_len + header->type_off, *end = at + header->type_len;
    snprintf(wanted, sizeof(wanted), "bpf_lsm_%s", name);
    for (int id = 1; at < end; id++) {
        const struct btf_type *type = (void *)at;
        unsigned count = BTF_INFO_VLEN(type->info), extra = 0;
        switch (BTF_INFO_KIND(type->info)) {            /* the data that follows depends on the kind */
        case BTF_KIND_FUNC:
            if (!strcmp(strings + type->name_off, wanted)) return id;
            break;
        case BTF_KIND_INT: case BTF_KIND_VAR: case 17: extra = 4; break;          /* 17: DECL_TAG */
        case BTF_KIND_ARRAY: extra = sizeof(struct btf_array); break;
        case BTF_KIND_STRUCT: case BTF_KIND_UNION: extra = count * sizeof(struct btf_member); break;
        case BTF_KIND_ENUM: case BTF_KIND_FUNC_PROTO: extra = count * 8; break;
        case BTF_KIND_DATASEC: case 19: extra = count * 12; break;                /* 19: ENUM64 */
        }
        at += sizeof(*type) + extra;
    }
    return -1;
}

/* load: give the section "lsm_cgroup/HOOK" of the ELF file to the kernel. */
static int load(const char *elf, const char *hook) {
    const Elf64_Ehdr *header = (void *)elf;
    const Elf64_Shdr *sections = (void *)(elf + header->e_shoff);
    const char *names = elf + sections[header->e_shstrndx].sh_offset;
    union bpf_attr attr = {0};
    for (int i = 0; i < header->e_shnum; i++) {
        const char *name = names + sections[i].sh_name;
        if (strncmp(name, "lsm_cgroup/", 11) || strcmp(name + 11, hook)) continue;
        attr.prog_type = BPF_PROG_TYPE_LSM;
        attr.expected_attach_type = LSM_CGROUP;
        attr.attach_btf_id = hook_id(hook);
        attr.insns = (unsigned long)(elf + sections[i].sh_offset);
        attr.insn_cnt = sections[i].sh_size / sizeof(struct bpf_insn);
        attr.license = (unsigned long)"GPL";
        attr.log_buf = (unsigned long)log_text;
        attr.log_size = sizeof(log_text);
        attr.log_level = 1;
        return bpf(BPF_PROG_LOAD, &attr);
    }
    errno = ENOENT;
    return -1;
}

/* attach: link a loaded program to the group. */
static int attach(int program, int cgroup) {
    union bpf_attr attr = {0};
    attr.link_create.prog_fd = program;
    attr.link_create.target_fd = cgroup;
    attr.link_create.attach_type = LSM_CGROUP;
    return bpf(BPF_LINK_CREATE, &attr);
}

/* try_connect: connect to a port of the loopback; "refused" because nobody listens is a yes. */
static int try_connect(int port) {
    struct sockaddr_in to = {.sin_family = AF_INET, .sin_port = htons(port)};
    int fd = socket(AF_INET, SOCK_STREAM | SOCK_CLOEXEC, 0);
    to.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    int code = connect(fd, (struct sockaddr *)&to, sizeof(to)) ? errno : 0;
    close(fd);
    return code == ECONNREFUSED ? 0 : code;
}

/* try_exec: execute this program again with no argument, in a child; 0 or errno of execve(). */
static int try_exec(void) {
    int status = 0;
    pid_t pid = fork();
    if (pid == 0) {
        execl("/proc/self/exe", "gate", "--nothing", (char *)NULL);
        _exit(errno);
    }
    waitpid(pid, &status, 0);
    return WEXITSTATUS(status);
}

/* report: the three operations, outside or inside the group. */
static void report(const char *where) {
    int exec = try_exec(), https = try_connect(443), http = try_connect(80);
    printf("%-14s execve: %s, port 443: %s, port 80: %s\n", where, exec ? strerror(exec) : "yes",
           https ? strerror(https) : "yes", http ? strerror(http) : "yes");
    fflush(stdout);
}

/* main: create the group, load, attach, measure outside and inside, and remove the group. */
int main(int argc, char **argv) {
    static const char group[] = "/sys/fs/cgroup/opal_gate";
    static const char *const hooks[] = {"bprm_check_security", "socket_connect"};
    size_t size;
    if (argc == 2 && !strcmp(argv[1], "--nothing")) return 0;
    char *elf = argc == 2 ? slurp(argv[1], &size) : NULL;
    if (!elf || (mkdir(group, 0755) && errno != EEXIST)) {
        fprintf(stderr, "usage: gate gate.bpf.o, as root\n");
        return 2;
    }
    int cgroup = open(group, O_RDONLY | O_DIRECTORY | O_CLOEXEC), code = 0;
    for (int i = 0; i < 2 && !code; i++) {
        int program = load(elf, hooks[i]);
        printf("%-20s load: %s", hooks[i], program < 0 ? strerror(errno) : "yes");
        if (program < 0) printf("\n%s", log_text);
        else printf(", attach: %s\n", attach(program, cgroup) < 0 ? (code = 1, strerror(errno)) : "yes");
        if (program < 0) code = 1;
    }
    if (!code) {
        report("outside");
        pid_t pid = fork();
        if (pid == 0) {
            int procs = openat(cgroup, "cgroup.procs", O_WRONLY | O_CLOEXEC);
            if (write(procs, "0", 1) != 1) perror("cgroup.procs");
            report("in the group");
            _exit(0);
        }
        waitpid(pid, NULL, 0);
    }
    rmdir(group);
    return code;
}
