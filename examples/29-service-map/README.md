# 29-service-map: the services of a device

`collect.sh` asks a device for its services and writes one line per service: name, interface,
process, SELinux type. `svcmap.py` and `svcmap.sh` (same commands, same output) read these files.

    make device.map                      about 20 s, needs a device
    ./svcmap.py summary device.map       processes, with the number of their services
    ./svcmap.py show device.map audio    services whose line contains "audio"
    ./svcmap.py diff phone.map tv.map    what the second one removes, adds, moves
    make check                           about 30 s

`diff` returns 1 when the maps differ, so a build server can compare a product with its reference:
a service that disappears after a merge is found the same day.

Output on the virtual device (Android 17):

      236 system_server
       10 /apex/com.google.cf.rild/bin/hw/android.hardware.radio-service.cuttlefish
        9 com.android.phone
        ...
      367 services, 81 processes
