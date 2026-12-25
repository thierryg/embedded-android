/*
 * atcmd.c - send AT commands to a modem, and print its answers.
 *
 *   atcmd [-d DEVICE] [-n] [-w SECONDS] COMMAND...
 *
 *   -d DEVICE   serial port of the modem, for example /dev/ttyUSB2. Without it: the modem
 *               simulator of Cuttlefish, whose vsock port is in ro.boot.modem_simulator_ports
 *   -n          do not wait for the answers
 *   -w SECONDS  after the last answer, print the messages that the modem sends on its own
 *
 * Example: atcmd AT+CSQ 'AT+COPS?'
 * Exit status: 0 if the modem accepted every command, 1 otherwise. Must run as root.
 */
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/system_properties.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>
#include <linux/vm_sockets.h>

#define ANSWER_TIMEOUT 5000             /* ms */

/* Stop with a message. */
static void die(const char *what)
{
    fprintf(stderr, "atcmd: %s: %s\n", what, strerror(errno));
    exit(1);
}

/* [snippet:open] */
/* Open a serial port in raw mode: no echo, no translation of the line ends. */
static int open_serial(const char *path)
{
    struct termios t;
    int fd = open(path, O_RDWR | O_NOCTTY | O_CLOEXEC);

    if (fd < 0 || tcgetattr(fd, &t) < 0)
        die(path);
    cfmakeraw(&t);
    cfsetspeed(&t, B115200);            /* ignored by a USB port */
    tcsetattr(fd, TCSAFLUSH, &t);
    return fd;
}

/* Connect to the modem simulator, on the host of the virtual machine. */
static int open_simulator(void)
{
    char ports[PROP_VALUE_MAX] = "";
    struct sockaddr_vm host = { .svm_family = AF_VSOCK, .svm_cid = VMADDR_CID_HOST };
    int fd = socket(AF_VSOCK, SOCK_STREAM | SOCK_CLOEXEC, 0);

    __system_property_get("ro.boot.modem_simulator_ports", ports);
    host.svm_port = strtoul(ports, NULL, 10);
    if (!host.svm_port) {
        fprintf(stderr, "atcmd: no modem simulator here, use -d DEVICE\n");
        exit(1);
    }
    if (fd < 0 || connect(fd, (struct sockaddr *)&host, sizeof(host)) < 0)
        die("vsock");
    return fd;
}
/* [/snippet] */

/* Read one line (the end is CR, LF, or both). False if nothing comes before the timeout. */
static bool read_line(int fd, char *line, size_t size, int timeout)
{
    struct pollfd p = { .fd = fd, .events = POLLIN };
    size_t used = 0;
    char c;

    while (poll(&p, 1, timeout) > 0) {
        if (read(fd, &c, 1) != 1)
            return false;
        if (c != '\r' && c != '\n') {
            if (used + 1 < size)
                line[used++] = c;
        } else if (used) {
            line[used] = '\0';
            return true;
        }
    }
    return false;
}

/* Send a command and print the lines of the answer. True if the last one is OK. */
static bool command(int fd, const char *text)
{
    char line[1024];

    printf("> %s\n", text);
    if (dprintf(fd, "%s\r", text) < 0)
        die("write");
    while (read_line(fd, line, sizeof(line), ANSWER_TIMEOUT)) {
        if (!strcmp(line, text))        /* echo of a real modem */
            continue;
        printf("%s\n", line);
        if (!strcmp(line, "OK"))
            return true;
        if (!strcmp(line, "ERROR") || !strncmp(line, "+CME ERROR", 10)
            || !strncmp(line, "+CMS ERROR", 10))
            return false;
    }
    printf("(no answer)\n");
    return false;
}

/* Read the options, open the modem, send the commands. */
int main(int argc, char **argv)
{
    const char *device = NULL;
    int option, fd, wait = 0;
    bool good = true, answers = true;
    char line[1024];

    while ((option = getopt(argc, argv, "d:nw:")) != -1) {
        if (option == 'd')
            device = optarg;
        else if (option == 'n')
            answers = false;
        else if (option == 'w')
            wait = atoi(optarg);
        else
            optind = argc + 1;
    }
    if (optind > argc || (optind == argc && !wait)) {
        fprintf(stderr, "usage: atcmd [-d DEVICE] [-n] [-w SECONDS] COMMAND...\n");
        return 2;
    }
    setvbuf(stdout, NULL, _IOLBF, 0);
    fd = device ? open_serial(device) : open_simulator();
    for (int i = optind; i < argc; i++) {
        if (answers)
            good &= command(fd, argv[i]);
        else if (dprintf(fd, "%s\r", argv[i]) < 0)
            die("write");
    }
    for (time_t end = time(NULL) + wait; time(NULL) < end;)
        if (read_line(fd, line, sizeof(line), 500))
            printf("< %s\n", line);
    close(fd);
    return good ? 0 : 1;
}
