# 38-sensors: the sensors with the NDK

`sensors.c` lists the sensors of the device, reads one, and prints what matters to tune a
product: the real period of the events, the number of times that the program was woken up, and
the delay between the measure and its delivery.

    make check                          # compiles, then tests on the device
    adb push bin/sensors /data/local/tmp/
    $ sensors
    TYPE MODE        MAX-HZ FIFO WAKE DIRECT NAME
       1 continuous     100    0 no        0 Goldfish 3-axis Accelerometer
    ...
    $ sensors -t 1 -r 50 -n 100
    Goldfish 3-axis Accelerometer: 100 events, 101 wakeups, period 20.0 ms, delay 0.8 ms (max 1.8)

Options: `-t TYPE` the sensor (the numbers of `ASENSOR_TYPE_*`), `-r HZ` the rate, `-l MS` the
delay that is accepted to receive the events in groups, `-n EVENTS` the number of events, `-v`
print each event.

- A sensor has one rate, the highest that a client asks: the test shows it with two programs.
- The groups of `-l` need a sensor with a FIFO (column FIFO): the virtual device has none.
- `ALooper_prepare()` needs the option `ALOOPER_PREPARE_ALLOW_NON_CALLBACKS`. Without it the
  queue is not attached to the looper, and no event comes; there is no error message.
