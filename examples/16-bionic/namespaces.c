/*
 * namespaces.c - what may this program load? The answer depends on its directory.
 *
 * Usage: namespaces [LIBRARY]...
 *
 * The dynamic linker reads /linkerconfig/ld.config.txt: the directory of the executable selects
 * a section, and the section defines the linker namespaces. For each library, the program prints
 * the file that dlopen() has loaded, or the reason of the refusal.
 */
#include <dlfcn.h>
#include <link.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

/* A wish and its answer, for dl_iterate_phdr(). */
struct query {
    const char *name;
    char path[256];
};

/* Called for each library of the process: keep the path of the last one that has our name. */
static int visit(struct dl_phdr_info *info, size_t size, void *data)
{
    struct query *query = data;
    const char *base = strrchr(info->dlpi_name, '/');

    (void)size;
    if (strcmp(base ? base + 1 : info->dlpi_name, query->name) == 0)
        snprintf(query->path, sizeof(query->path), "%s", info->dlpi_name);
    return 0;
}

/* [snippet:load] */
/* Try to load one library, and print where it was found. */
static void load(const char *name)
{
    struct query query = {.name = name};

    if (dlopen(name, RTLD_NOW | RTLD_LOCAL)) {
        dl_iterate_phdr(visit, &query);
        printf("%-22s %s\n", name, query.path);
    } else {
        const char *reason = strstr(dlerror(), "not found");
        printf("%-22s %s\n", name, reason ? "NOT FOUND in this namespace" : "refused");
    }
}
/* [/snippet] */

int main(int argc, char **argv)
{
    static const char *const libraries[] = {
        "libc.so",            /* bionic, in the APEX com.android.runtime */
        "liblog.so",          /* public for applications, and LLNDK */
        "libbinder_ndk.so",   /* the same */
        "libbinder.so",       /* private: its C++ interface changes with each release */
        "libutils.so",        /* private */
        "libandroid.so",      /* public for applications, but not LLNDK */
        "libselinux.so",      /* LLNDK, but not public for applications */
        "libGLES_mesa.so",    /* a library of the vendor on the virtual device */
        "libdrm.so",          /* one copy in /system, another one in /vendor */
        "libnetd_resolv.so",  /* in the APEX com.android.resolv: not exported */
    };
    char path[256];
    ssize_t n = readlink("/proc/self/exe", path, sizeof(path) - 1);

    path[n > 0 ? n : 0] = '\0';
    printf("== %s\n", path);
    if (argc > 1)
        while (*++argv)
            load(*argv);
    else
        for (size_t i = 0; i < sizeof(libraries) / sizeof(*libraries); i++)
            load(libraries[i]);
    return 0;
}
