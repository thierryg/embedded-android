# 48-bringup: why does the boot stop, and which HALs are there?

* `bootstop.py`, `bootstop.sh`: read a log (`logcat -b all`) and print the last milestone of the boot,
  the restarts of the zygote, the exceptions of the system server, the native crashes with their abort
  message, and the services for which somebody waited.
* `data/`: the logs of seven boots of the virtual device, each without one HAL package (the lines that
  the tools use). They were recorded with `adb remount`, then `mv /vendor/apex/<package> ...` and a reboot.
* `hals.py`, `hals.sh`: compares the HALs declared in the vendor manifest, those registered in
  `servicemanager`, and those of the compatibility matrix of the framework.

      adb logcat -d -b all | ./bootstop.py
      ./bootstop.py data/no-health.txt
      ./hals.py                               # or: ./hals.py "adb -s SERIAL"
      make check                              # 16 checks, 20 seconds

Expected on the virtual device: 72 instances declared, 69 registered. The three others are started on
demand, or after a user action.
