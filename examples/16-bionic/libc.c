/*
 * libc.c - the same source with three C libraries: what changes on Android?
 *
 * Compiled with the NDK it uses bionic; compiled statically with the compiler of a PC it
 * contains glibc (or musl) and also runs on Android, because the interface of the kernel is the same. What
 * fails is what a libc looks for around itself: files in /etc, and daemons.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <locale.h>
#include <netdb.h>
#include <pthread.h>
#include <pwd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

#ifdef __BIONIC__
#include <sys/system_properties.h>
#define LIBC "bionic"
#elif defined(__GLIBC__)
#define LIBC "glibc"
#else
#define LIBC "other (musl?)"
#endif

/* Print the name of a user, or how the libc fails. */
static void user(uid_t uid)
{
    struct passwd *pw = getpwuid(uid);

    printf("getpwuid(%u): %s\n", uid, pw ? pw->pw_name : "unknown");
}

/* Print the address of a host, or how the libc fails. */
static void host(const char *name)
{
    struct addrinfo hints = {.ai_socktype = SOCK_STREAM}, *list;
    int error = getaddrinfo(name, "80", &hints, &list);

    printf("getaddrinfo(%s): %s\n", name, error ? gai_strerror(error) : "ok");
}

int main(void)
{
    pthread_attr_t attr;
    size_t stack = 0;
    time_t now = 0;
    char date[40];

    printf("libc: %s\n", LIBC);
    user(0);
    user(1000);     /* a fixed user of Android, "system" */
    user(10123);    /* an application, user 0 */
    user(1010123);  /* the same application, for the user 10 */
    host("localhost");
    host("example.com");
    pthread_attr_init(&attr);
    pthread_attr_getstacksize(&attr, &stack);
    printf("default stack of a thread: %zu KB, BUFSIZ %d, sizeof(pthread_mutex_t) %zu\n",
           stack / 1024, BUFSIZ, sizeof(pthread_mutex_t));
    printf("setlocale(LC_ALL, \"fr_FR.UTF-8\"): %s\n",
           setlocale(LC_ALL, "fr_FR.UTF-8") ? "accepted" : "refused");
    strftime(date, sizeof(date), "%H:%M %Z", localtime(&now));
    printf("epoch: %s\n", date);
    printf("system(\"true\"): %d\n", system("true"));
#ifdef __BIONIC__
    char value[PROP_VALUE_MAX];
    __system_property_get("ro.build.version.sdk", value);
    printf("ro.build.version.sdk: %s\n", value);
#endif
    return 0;
}
