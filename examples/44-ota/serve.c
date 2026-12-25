/*
 * serve.c - the smallest update server: one file over HTTP, with ranges.
 *
 * Usage: serve PORT FILE [KILOBYTES_PER_SECOND]
 *
 * An A/B update is not downloaded and then installed: update_engine reads the payload while it
 * writes the other slot, and starts again at the last byte when the connection breaks. A server
 * only needs to answer "Range: bytes=first-last". Each request is printed on the standard
 * output. The optional speed limit gives the time to observe, or to interrupt, an update.
 */
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/sendfile.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

/* Print a message for the last error and stop. */
static void die(const char *what)
{
    perror(what);
    exit(1);
}

/* Return the time in seconds, from a clock that never goes back. */
static double now(void)
{
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec + t.tv_nsec / 1e9;
}

/* Read the header of a request, up to the empty line. Return its length, 0 if there is none. */
static size_t read_header(int client, char *buffer, size_t size)
{
    size_t used = 0;
    while (used < size - 1) {
        ssize_t n = read(client, buffer + used, size - 1 - used);
        if (n <= 0)
            break;
        used += (size_t)n;
        buffer[used] = '\0';
        if (strstr(buffer, "\r\n\r\n"))
            return used;
    }
    return 0;
}

/* [snippet:range] */
/* Find the first and last bytes that a request asks for. Return 1 for a range, 0 for the whole
 * file, -1 if the range is outside of the file. */
static int parse_range(const char *header, off_t size, off_t *first, off_t *last)
{
    const char *range = strcasestr(header, "\r\nRange: bytes=");
    long long a, b;
    *first = 0;
    *last = size - 1;
    if (!range)
        return 0;
    int n = sscanf(range + 15, "%lld-%lld", &a, &b);
    if (n < 1 || a < 0 || a >= size || (n == 2 && b < a))
        return -1;
    *first = a;
    if (n == 2 && b < size)
        *last = b;
    return 1;
}

/* Send the bytes first to last of the file, with an optional limit in bytes per second. */
static off_t send_range(int client, int file, off_t first, off_t last, double limit)
{
    off_t at = first;
    double start = now();
    while (at <= last) {
        size_t chunk = (size_t)(last + 1 - at < 65536 ? last + 1 - at : 65536);
        ssize_t n = sendfile(client, file, &at, chunk);
        if (n <= 0)
            break;                                  /* the client closed the connection */
        double ahead = limit > 0 ? (double)(at - first) / limit - (now() - start) : 0;
        if (ahead > 0)
            usleep((useconds_t)(ahead * 1e6));
    }
    return at - first;
}
/* [/snippet] */

/* Answer one connection. */
static void serve(int client, const char *path, double limit)
{
    char header[8192], answer[512];
    struct stat info;
    off_t first, last;
    int file = open(path, O_RDONLY | O_CLOEXEC);
    if (file >= 0 && fstat(file, &info) == 0 && read_header(client, header, sizeof(header)) > 0) {
        int kind = parse_range(header, info.st_size, &first, &last);
        if (kind < 0) {
            dprintf(client, "HTTP/1.1 416 Range Not Satisfiable\r\nContent-Range: bytes */%lld\r\n"
                            "Content-Length: 0\r\nConnection: close\r\n\r\n",
                    (long long)info.st_size);
            printf("416\n");
        } else {
            int n = snprintf(answer, sizeof(answer),
                             "HTTP/1.1 %s\r\nAccept-Ranges: bytes\r\nContent-Length: %lld\r\n"
                             "Content-Type: application/octet-stream\r\nConnection: close\r\n",
                             kind ? "206 Partial Content" : "200 OK", (long long)(last - first + 1));
            if (kind)
                n += snprintf(answer + n, sizeof(answer) - (size_t)n,
                              "Content-Range: bytes %lld-%lld/%lld\r\n", (long long)first,
                              (long long)last, (long long)info.st_size);
            double start = now();
            dprintf(client, "%.*s\r\n", n, answer);
            off_t sent = strncmp(header, "HEAD", 4) ? send_range(client, file, first, last, limit) : 0;
            printf("%d bytes %lld-%lld, sent %lld in %.1f s\n", kind ? 206 : 200, (long long)first,
                   (long long)last, (long long)sent, now() - start);
        }
        fflush(stdout);
    }
    if (file >= 0)
        close(file);
}

/* Listen on the local interface and answer the requests one after the other. */
int main(int argc, char **argv)
{
    int one = 1, server = socket(AF_INET, SOCK_STREAM | SOCK_CLOEXEC, 0);
    struct sockaddr_in address = {.sin_family = AF_INET, .sin_addr.s_addr = htonl(INADDR_LOOPBACK)};
    if (argc < 3) {
        fprintf(stderr, "Usage: %s PORT FILE [KILOBYTES_PER_SECOND]\n", argv[0]);
        return 1;
    }
    signal(SIGPIPE, SIG_IGN);
    address.sin_port = htons((uint16_t)atoi(argv[1]));
    setsockopt(server, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
    if (server < 0 || bind(server, (struct sockaddr *)&address, sizeof(address)) || listen(server, 8))
        die("serve");
    printf("serving %s on port %s\n", argv[2], argv[1]);
    fflush(stdout);
    for (;;) {
        int client = accept(server, NULL, NULL);
        if (client < 0)
            continue;
        serve(client, argv[2], argc > 3 ? atof(argv[3]) * 1000 : 0);
        close(client);
    }
}
