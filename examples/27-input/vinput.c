/*
 * vinput.c - create an input device with /dev/uinput, then send raw events through it.
 *
 *   vinput key CODE           a keypad with one key; press and release it (CODE: a Linux KEY_ value)
 *   vinput tap X Y            a touch screen of the size of the display; touch it once
 *   vinput swipe X Y X2 Y2    the same, with a movement of 300 ms
 *
 * Android cannot tell the difference with a real driver: the kernel creates /dev/input/eventN,
 * EventHub opens it, looks for its configuration files, and InputReader decodes the events.
 * The keypad says it is vendor 0x0afe, product 0x0001: InputReader searches for the files
 * Vendor_0afe_Product_0001.kl (scan codes to key codes) and Vendor_0afe_Product_0001.idc.
 */
#include <errno.h>
#include <fcntl.h>
#include <linux/uinput.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

#define VENDOR 0x0afe
#define PANEL 32767 /* maximum of the coordinates; InputReader scales them to the display */

static int fd;

/* Prints the error and stops. */
static void die(const char *what)
{
    fprintf(stderr, "vinput: %s: %s\n", what, strerror(errno));
    exit(1);
}

/* [snippet:emit] */
/* Writes one event: type (key, absolute axis, synchronization...), code, value. */
static void emit(int type, int code, int value)
{
    struct input_event e = {.type = type, .code = code, .value = value};

    if (write(fd, &e, sizeof(e)) != sizeof(e))
        die("write");
}

/* Ends a report: everything since the last SYN_REPORT happened at the same time. */
static void report(void)
{
    emit(EV_SYN, SYN_REPORT, 0);
}
/* [/snippet] */

/* Declares an absolute axis from 0 to max. */
static void axis(int code, int max)
{
    struct uinput_abs_setup a = {.code = code, .absinfo = {.maximum = max}};

    if (ioctl(fd, UI_SET_ABSBIT, code) || ioctl(fd, UI_ABS_SETUP, &a))
        die("UI_ABS_SETUP");
}

/* Creates the device and waits until Android has opened it. */
static void create(const char *name, int product)
{
    struct uinput_setup s = {.id = {.bustype = BUS_USB, .vendor = VENDOR, .product = product}};
    char sys[64];

    snprintf(s.name, sizeof(s.name), "%s", name);
    if (ioctl(fd, UI_DEV_SETUP, &s) || ioctl(fd, UI_DEV_CREATE))
        die("UI_DEV_CREATE");
    if (ioctl(fd, UI_GET_SYSNAME(sizeof(sys)), sys) >= 0)
        printf("created /sys/devices/virtual/input/%s \"%s\"\n", sys, name);
    fflush(stdout);
    sleep(2); /* ueventd creates the node, EventHub sees it with inotify, InputReader configures it */
}

/* Presses and releases a key. */
static void key(int code)
{
    ioctl(fd, UI_SET_EVBIT, EV_KEY);
    if (ioctl(fd, UI_SET_KEYBIT, code))
        die("UI_SET_KEYBIT");
    create("Opal keypad", 1);
    emit(EV_KEY, code, 1);
    report();
    usleep(50000);
    emit(EV_KEY, code, 0);
    report();
}

/* [snippet:touch] */
/* One contact of the multi-touch protocol B, from (x, y) to (x2, y2). */
static void touch(int x, int y, int x2, int y2, int steps)
{
    emit(EV_ABS, ABS_MT_SLOT, 0);
    emit(EV_ABS, ABS_MT_TRACKING_ID, 1); /* a new contact */
    emit(EV_KEY, BTN_TOUCH, 1);
    for (int i = 0; i <= steps; i++) {
        emit(EV_ABS, ABS_MT_POSITION_X, x + (x2 - x) * i / (steps ? steps : 1));
        emit(EV_ABS, ABS_MT_POSITION_Y, y + (y2 - y) * i / (steps ? steps : 1));
        report();
        usleep(steps ? 300000 / steps : 50000);
    }
    emit(EV_ABS, ABS_MT_TRACKING_ID, -1); /* the contact is lifted */
    emit(EV_KEY, BTN_TOUCH, 0);
    report();
}
/* [/snippet] */

/* Creates the touch screen. */
static void panel(void)
{
    ioctl(fd, UI_SET_EVBIT, EV_KEY);
    ioctl(fd, UI_SET_KEYBIT, BTN_TOUCH);
    ioctl(fd, UI_SET_EVBIT, EV_ABS);
    ioctl(fd, UI_SET_PROPBIT, INPUT_PROP_DIRECT); /* a screen, not a touch pad */
    axis(ABS_MT_SLOT, 9);
    axis(ABS_MT_TRACKING_ID, 65535);
    axis(ABS_MT_POSITION_X, PANEL);
    axis(ABS_MT_POSITION_Y, PANEL);
    create("Opal panel", 2);
}

int main(int argc, char **argv)
{
    int v[4] = {0};

    for (int i = 2; i < argc && i < 6; i++)
        v[i - 2] = atoi(argv[i]);
    fd = open("/dev/uinput", O_WRONLY | O_CLOEXEC);
    if (fd < 0)
        die("/dev/uinput");
    if (argc == 3 && !strcmp(argv[1], "key")) {
        key(v[0]);
    } else if (argc == 4 && !strcmp(argv[1], "tap")) {
        panel();
        touch(v[0], v[1], v[0], v[1], 0);
    } else if (argc == 6 && !strcmp(argv[1], "swipe")) {
        panel();
        touch(v[0], v[1], v[2], v[3], 20);
    } else {
        fprintf(stderr, "usage: vinput key CODE | tap X Y | swipe X Y X2 Y2 (0 to %d)\n", PANEL);
        return 2;
    }
    sleep(1); /* let the dispatcher finish; closing the file removes the device */
    return 0;
}
