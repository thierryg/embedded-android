/*
 * hello.c - the smallest native program for Android, and what it says about its environment.
 *
 * It is an ordinary Linux program: main(), printf(), system calls. Three things differ from
 * a desktop distribution: the C library is Bionic, the loader is /system/bin/linker64, and
 * the configuration of the system is in properties, read here with <sys/system_properties.h>.
 */
#include <stdio.h>
#include <sys/system_properties.h>
#include <unistd.h>

/* Print one system property. The value has at most PROP_VALUE_MAX bytes with this interface. */
static void show(const char *name)
{
    char value[PROP_VALUE_MAX];

    if (__system_property_get(name, value) > 0)
        printf("%-28s %s\n", name, value);
}

int main(void)
{
    printf("Hello from process %d, user %d, built for API level %d\n",
           getpid(), getuid(), __ANDROID_API__);
    show("ro.build.version.release");
    show("ro.build.version.sdk_full");
    show("ro.product.cpu.abi");
    show("ro.build.version.security_patch");
    printf("%-28s %ld bytes\n", "size of a page", sysconf(_SC_PAGESIZE));
    return 0;
}
