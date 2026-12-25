# 27-input: an input device made of software

`vinput.c` creates a keypad or a touch screen with `/dev/uinput`, then writes the events that a
driver would send. Android treats it like any other device: `EventHub` opens `/dev/input/eventN`,
finds its configuration files, `InputReader` decodes the events and `InputDispatcher` delivers them.

    make check

The test

1. presses the key `KEY_PROG1` (148): `Generic.kl` does not know it, the key code is `UNKNOWN`;
2. writes one line, `key 148 CALCULATOR`, into a key layout file named after the vendor and the
   product of the keypad, in `/data/system/devices/keylayout`: the same scan code now gives
   `KEYCODE_CALCULATOR`. A product ships such a file in `/vendor/usr/keylayout`;
3. touches the middle of the upper edge, in the coordinates of the panel (0 to 32767), and finds
   the same point in pixels in the queue of the dispatcher.

By hand: `vinput swipe 16384 2000 16384 30000` opens the notification shade.
It needs root: `/dev/uinput` belongs to the user `uhid`. The files are removed at the end.
