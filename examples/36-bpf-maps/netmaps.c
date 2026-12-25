/*
 * netmaps.c - read the BPF maps by which Android counts and filters the traffic.
 *
 * The programs of packages/modules/Connectivity/bpf/progs/netd.c run in the kernel for each
 * packet and each socket. They share hash tables with system_server, pinned as files under
 * /sys/fs/bpf/netd_shared. This program opens them with the system call bpf(2), without any
 * library, and decodes them. The structures come from bpf/progs/include/netd.h.
 *
 * Usage (as root):
 *   netmaps uids [UID]       packets and bytes of each UID since the boot
 *   netmaps ifaces           the same for each interface
 *   netmaps rules [UID]      active chains, and the rules of the UIDs
 *   netmaps perms UID        permissions of a UID, as the kernel sees them
 *   netmaps lan              addresses that need the permission ACCESS_LOCAL_NETWORK
 *   netmaps tags             sockets with a tag (TrafficStats.setThreadStatsTag)
 */
#include <arpa/inet.h>
#include <errno.h>
#include <linux/bpf.h>
#include <net/if.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/syscall.h>
#include <unistd.h>

#define DIRECTORY "/sys/fs/bpf/netd_shared/map_netd_"

/* [snippet:structures] */
struct stats { uint64_t rx_packets, rx_bytes, tx_packets, tx_bytes; };  /* StatsValue */
struct owner { uint32_t iif, rule; };                                   /* UidOwnerValue */
struct tag { uint32_t uid, tag; };                                      /* UidTagValue */
struct lan {                                                            /* LocalNetAccessKey */
    uint32_t prefix_bits, ifindex;      /* the prefix counts ifindex, address, protocol, port */
    struct in6_addr address;            /* IPv4 as ::ffff:a.b.c.d */
    uint16_t protocol, port;
};

enum { PERMISSION_COUNT = 7, UIDS_PER_INT64 = 64 / PERMISSION_COUNT, CHUNK_INT64_COUNT = 128,
       CHUNK_UID_COUNT = CHUNK_INT64_COUNT * UIDS_PER_INT64 };
struct chunk { uint64_t block[CHUNK_INT64_COUNT]; };                    /* UidPermissionChunk */
/* [/snippet] */

/* Names of the bits of a rule (UidOwnerMatchType), and what the bit means for a packet. */
static const char *const chains[] = {
    "HAPPY_BOX", "PENALTY_BOX_USER", "DOZABLE", "STANDBY", "POWERSAVE", "RESTRICTED",
    "LOW_POWER_STANDBY", "IIF", "LOCKDOWN_VPN", "OEM_DENY_1", "OEM_DENY_2", "OEM_DENY_3",
    "BACKGROUND", "PENALTY_BOX_ADMIN",
};
static const char *const permissions[] = {
    "ACCESS_LOCAL_NETWORK", "UPDATE_DEVICE_STATS", "NO_INTERNET", "USE_LOOPBACK_INTERFACE",
    "FORCE_USE_LOOPBACK_INTERFACE", "INTERACT_ACROSS_USERS_FULL",
    "INTERACT_ACROSS_USERS_OR_PROFILES",
};

/* [snippet:syscall] */
/* The system call; every operation has its own part of the union bpf_attr. */
static int bpf(int command, union bpf_attr *attr)
{
    return (int)syscall(__NR_bpf, command, attr, sizeof(*attr));
}

/* Open a pinned map, for reading only: the modes and SELinux decide who can. */
static int open_map(const char *name)
{
    char path[128];
    union bpf_attr attr = { .file_flags = BPF_F_RDONLY };
    int fd;

    snprintf(path, sizeof(path), DIRECTORY "%s", name);
    attr.pathname = (uintptr_t)path;
    fd = bpf(BPF_OBJ_GET, &attr);
    if (fd < 0) {
        fprintf(stderr, "netmaps: %s: %s\n", path, strerror(errno));
        exit(1);
    }
    return fd;
}

/* Read the value of a key. Returns 0 if the key exists. */
static int lookup(int fd, const void *key, void *value)
{
    union bpf_attr attr = { .map_fd = fd, .key = (uintptr_t)key, .value = (uintptr_t)value };

    return bpf(BPF_MAP_LOOKUP_ELEM, &attr);
}

/* Find the key that follows another one; NULL gives the first key. */
static int next_key(int fd, const void *key, void *next)
{
    union bpf_attr attr = { .map_fd = fd, .key = (uintptr_t)key, .next_key = (uintptr_t)next };

    return bpf(BPF_MAP_GET_NEXT_KEY, &attr);
}
/* [/snippet] */

/* Print the counters of one line. */
static void print_stats(const char *name, const struct stats *s)
{
    printf("%-14s %10llu %12llu %10llu %12llu\n", name, (unsigned long long)s->rx_packets,
           (unsigned long long)s->rx_bytes, (unsigned long long)s->tx_packets,
           (unsigned long long)s->tx_bytes);
}

/* Walk through a table of counters indexed by a 32-bit number (UID or interface). */
static void counters(const char *map, const char *names, long only)
{
    int fd = open_map(map), name_fd = names ? open_map(names) : -1;
    uint32_t key, *previous = NULL, copy;
    struct stats s;

    printf("%-14s %10s %12s %10s %12s\n", names ? "interface" : "uid", "rx packets", "rx bytes",
           "tx packets", "tx bytes");
    while (next_key(fd, previous, &key) == 0) {
        char name[32] = "";

        if (name_fd >= 0)
            lookup(name_fd, &key, name);
        else
            snprintf(name, sizeof(name), "%u", key);
        if ((only < 0 || key == only) && lookup(fd, &key, &s) == 0)
            print_stats(name, &s);
        copy = key;
        previous = &copy;
    }
}

/* Print the names of the bits that are set. */
static void print_bits(uint32_t bits, const char *const *names, int count)
{
    if (!bits)
        printf(" none");
    for (int i = 0; i < count; i++)
        if (bits & 1u << i)
            printf(" %s", names[i]);
    printf("\n");
}

/* Print the active chains, then the rules of each UID. */
static void rules(long only)
{
    int config = open_map("configuration_map"), owner = open_map("uid_owner_map");
    uint32_t key = 0, value = 0, *previous = NULL, copy;
    struct owner o;

    lookup(config, &key, &value);
    printf("active chains:");
    print_bits(value, chains, 14);
    while (next_key(owner, previous, &key) == 0) {
        if ((only < 0 || key == only) && lookup(owner, &key, &o) == 0) {
            printf("uid %-8u", key);
            print_bits(o.rule, chains, 14);
        }
        copy = key;
        previous = &copy;
    }
}

/* [snippet:permissions] */
/* Permissions of a UID: 7 bits, 9 UIDs in each 64-bit word, 128 words in each entry. */
static void perms(uint32_t uid)
{
    static struct chunk c;
    uint32_t key = uid / CHUNK_UID_COUNT, position = uid % CHUNK_UID_COUNT;
    uint32_t bits = 0;

    if (lookup(open_map("uid_permission_chunk_map"), &key, &c) == 0)
        bits = c.block[position / UIDS_PER_INT64] >> position % UIDS_PER_INT64 * PERMISSION_COUNT;
    printf("uid %u:", uid);
    print_bits(bits & ((1 << PERMISSION_COUNT) - 1), permissions, PERMISSION_COUNT);
}
/* [/snippet] */

/* Print the prefixes of the local networks: what an application without permission cannot reach. */
static void lan(void)
{
    int fd = open_map("local_net_access_map");
    struct lan key, copy, *previous = NULL;
    bool allowed;

    while (next_key(fd, previous, &key) == 0) {
        char address[64], name[IF_NAMESIZE] = "?";
        int prefix = (int)key.prefix_bits - 32;         /* without the index of the interface */

        if (prefix > 128)
            prefix = 128;
        if (IN6_IS_ADDR_V4MAPPED(&key.address)) {
            inet_ntop(AF_INET, &key.address.s6_addr[12], address, sizeof(address));
            prefix -= 96;
        } else {
            inet_ntop(AF_INET6, &key.address, address, sizeof(address));
        }
        if_indextoname(key.ifindex, name);
        if (lookup(fd, &key, &allowed) == 0)
            printf("%-12s %s/%d %s\n", name, address, prefix,
                   allowed ? "free" : "needs ACCESS_LOCAL_NETWORK");
        copy = key;
        previous = &copy;
    }
}

/* Print the sockets that have a tag. */
static void tags(void)
{
    int fd = open_map("cookie_tag_map");
    uint64_t key, copy, *previous = NULL;
    struct tag t;

    while (next_key(fd, previous, &key) == 0) {
        if (lookup(fd, &key, &t) == 0)
            printf("socket %-8llu uid %-6u tag 0x%x\n", (unsigned long long)key, t.uid, t.tag);
        copy = key;
        previous = &copy;
    }
}

int main(int argc, char **argv)
{
    const char *what = argc > 1 ? argv[1] : "";
    long uid = argc > 2 ? atol(argv[2]) : -1;

    if (!strcmp(what, "uids"))
        counters("app_uid_stats_map", NULL, uid);
    else if (!strcmp(what, "ifaces"))
        counters("iface_stats_map", "iface_index_name_map", -1);
    else if (!strcmp(what, "rules"))
        rules(uid);
    else if (!strcmp(what, "perms") && uid >= 0)
        perms((uint32_t)uid);
    else if (!strcmp(what, "lan"))
        lan();
    else if (!strcmp(what, "tags"))
        tags();
    else {
        fprintf(stderr, "usage: netmaps uids [UID] | ifaces | rules [UID] | perms UID | lan | tags\n");
        return 2;
    }
    return 0;
}
