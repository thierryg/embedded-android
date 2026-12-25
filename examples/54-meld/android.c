/*
 * android.c - the Android side: a client compiled with the NDK, for Bionic.
 *
 * It connects to the server of linux.c and prints its answer. In a product, this side would be a
 * HAL or a service, and would publish an AIDL interface to the framework.
 */
#include <pwd.h>
#include <stdio.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

int main(void)
{
    struct sockaddr_un name = { .sun_family = AF_UNIX, .sun_path = "\0org.example.meld" };
    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    char text[256];
    ssize_t n;

    if (connect(fd, (struct sockaddr *)&name, sizeof(name)) < 0) {
        perror("android");
        return 1;
    }
    /* Bionic has no /etc/passwd: the names of the users are compiled in the library. */
    printf("Bionic, API level %d, process %d, user %s\n", __ANDROID_API__, getpid(),
           getpwuid(getuid())->pw_name);
    while ((n = read(fd, text, sizeof(text))) > 0)
        fwrite(text, 1, n, stdout);
    return 0;
}
