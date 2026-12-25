/*
 * gate.bpf.c - a security module of 30 lines for one cgroup: its processes may start no
 *              program, and may only connect to port 443.
 *
 * Compiled with "clang --target=bpf". Attached to one cgroup, it does not see the others.
 */
#define SEC(name) __attribute__((section(name), used))

/* This structure is part of the interface with the programs: its offsets never change. */
struct sockaddr { unsigned short sa_family; char sa_data[14]; };

/* [snippet:gate] */
/* The hook of execve(). The result is 1 to accept, 0 to refuse: the convention of cgroups. */
SEC("lsm_cgroup/bprm_check_security")
int gate_exec(unsigned long long *arguments) {
    (void)arguments;
    return 0;
}

/* The hook of connect(): its arguments are (socket, address, length). */
SEC("lsm_cgroup/socket_connect")
int gate_connect(unsigned long long *arguments) {
    struct sockaddr *address = (struct sockaddr *)arguments[1];
    if (address->sa_family != 2 && address->sa_family != 10) return 1;   /* AF_INET, AF_INET6 */
    unsigned port = (unsigned char)address->sa_data[0] << 8 | (unsigned char)address->sa_data[1];
    return port == 443;
}
/* [/snippet] */

char _license[] SEC("license") = "GPL";
