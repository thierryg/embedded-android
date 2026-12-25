/*
 * tap.c - a touch that starts where the real ones start: in the kernel.
 *
 * The program creates a virtual touch screen with /dev/uinput, puts one finger on it and
 * lifts it. "input tap" injects an event in InputDispatcher, in the middle of the way; this
 * one crosses every stage: evdev, EventHub, InputReader, InputDispatcher, the socket of the
 * window, the application.
 *
 * Usage: tap [X Y [MILLISECONDS]]      coordinates from 0 to 999, in thousandths of the screen
 */
#include <errno.h>
#include <fcntl.h>
#include <linux/uinput.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#define NAME "aa virtual touch screen"

/* Stop with a message when a system call failed. */
static void check(int result, const char *what)
{
    if (result < 0) {
        fprintf(stderr, "tap: %s: %s\n", what, strerror(errno));
        exit(1);
    }
}

/* Sleep for a number of milliseconds. */
static void pause_ms(long ms)
{
    struct timespec t = { ms / 1000, ms % 1000 * 1000000 };

    nanosleep(&t, NULL);
}

/* Write one event. The kernel ignores the time stamp and puts its own. */
static void emit(int fd, int type, int code, int value)
{
    struct input_event e = { .type = type, .code = code, .value = value };

    check(write(fd, &e, sizeof(e)), "write an event");
}

/* Declare one absolute axis, with values from 0 to MAX. */
static void axis(int fd, int code, int max)
{
    struct uinput_abs_setup a = { .code = code, .absinfo = { .maximum = max } };

    check(ioctl(fd, UI_ABS_SETUP, &a), "UI_ABS_SETUP");
}

/* [snippet:create] */
/* Create the device: the kernel gives it a node /dev/input/eventN, as for a real panel. */
static int create(void)
{
    struct uinput_setup s = { .id = { .bustype = BUS_VIRTUAL, .vendor = 1, .product = 1 } };
    int fd = open("/dev/uinput", O_WRONLY | O_CLOEXEC);

    check(fd, "/dev/uinput");
    strcpy(s.name, NAME);
    check(ioctl(fd, UI_SET_EVBIT, EV_KEY), "EV_KEY");
    check(ioctl(fd, UI_SET_KEYBIT, BTN_TOUCH), "BTN_TOUCH");
    check(ioctl(fd, UI_SET_EVBIT, EV_ABS), "EV_ABS");      /* or Android sees a stylus button */
    check(ioctl(fd, UI_SET_PROPBIT, INPUT_PROP_DIRECT), "INPUT_PROP_DIRECT"); /* not a touch pad */
    axis(fd, ABS_MT_SLOT, 1);
    axis(fd, ABS_MT_TRACKING_ID, 65535);
    axis(fd, ABS_MT_POSITION_X, 999);
    axis(fd, ABS_MT_POSITION_Y, 999);
    check(ioctl(fd, UI_DEV_SETUP, &s), "UI_DEV_SETUP");
    check(ioctl(fd, UI_DEV_CREATE), "UI_DEV_CREATE");
    return fd;
}
/* [/snippet] */

/* [snippet:tap] */
/* Protocol B of the kernel: a contact lives in a slot, from a tracking ID to the value -1. */
static void tap(int fd, int x, int y, long ms)
{
    emit(fd, EV_ABS, ABS_MT_SLOT, 0);
    emit(fd, EV_ABS, ABS_MT_TRACKING_ID, 1);
    emit(fd, EV_ABS, ABS_MT_POSITION_X, x);
    emit(fd, EV_ABS, ABS_MT_POSITION_Y, y);
    emit(fd, EV_KEY, BTN_TOUCH, 1);
    emit(fd, EV_SYN, SYN_REPORT, 0);            /* the end of a frame: ACTION_DOWN */
    pause_ms(ms);
    emit(fd, EV_ABS, ABS_MT_TRACKING_ID, -1);
    emit(fd, EV_KEY, BTN_TOUCH, 0);
    emit(fd, EV_SYN, SYN_REPORT, 0);            /* ACTION_UP */
}
/* [/snippet] */

int main(int argc, char **argv)
{
    int x = argc > 2 ? atoi(argv[1]) : 500, y = argc > 2 ? atoi(argv[2]) : 500;
    long ms = argc > 3 ? atol(argv[3]) : 60;
    int fd = create();

    pause_ms(1500);     /* EventHub learns of the new node by inotify, then opens it */
    tap(fd, x, y, ms);
    printf("tap at %d,%d during %ld ms on \"%s\"\n", x, y, ms, NAME);
    pause_ms(500);      /* the device disappears with the file descriptor */
    close(fd);
    return 0;
}
