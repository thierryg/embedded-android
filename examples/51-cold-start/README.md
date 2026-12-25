# 51-cold-start: measure a start, and know when a difference is real

* `coldstart.sh`: starts an application cold, several times, in several variants, *interleaved*. Each
  variant is prepared by a command of the device.
* `stats.py`, `stats.sh`: median, dispersion, 95% interval of the median, and a comparison round by round.
* `data/filters.txt`: 24 rounds with the compilation filters `verify`, `speed`, and `speed` again.
* `data/wait.txt`, `data/wait60.txt`: 16 and 57 rounds of the application with and without a sleep of 150 ms.

      make
      ./coldstart.sh -n 20 org.example.opal.trace/.SlowActivity \
          'verify=cmd package compile -m verify -f org.example.opal.trace' \
          'speed=cmd package compile -m speed -f org.example.opal.trace' > times.txt
      ./stats.py times.txt
      make check                       # 9 checks, about 30 seconds

The measurements in `data/` were taken on a virtual device, on a computer that did other work. This is
why they are so dispersed, and why they are good examples.
