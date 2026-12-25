# 10-adb-protocol: speak to a device without adb and without fastboot

| File | Content |
|---|---|
| `adbproto.py`, `adbproto.sh` | client of the adb server (`version`, `devices`, `shell`, `pull`, `push`), and `direct`, which speaks to adbd itself and prints each message |
| `fbproto.py`, `fbproto.sh` | client of the fastboot protocol over TCP: `getvar`, `flash`, any command |
| `run.sh` | runs one of them in the container of the virtual device, where the ports are |
| `test.sh` | compares the results with those of `adb` |
| `test-modes.sh` | on the second virtual device: authentication with a key, fastbootd, overlayfs |

    ./run.sh adbproto.py devices
    ./run.sh adbproto.sh shell 'ls /nofile'; echo $?
    ./run.sh adbproto.py direct 127.0.0.1:6520 "exec:uname -r"
    ./adbproto.py shell id               # with an adb server on this machine
    make check                           # 14 checks, 10 seconds
    ./test-modes.sh                      # 3 minutes, 3 GB of memory; not in "make check"

`direct` needs a device that accepts connections over TCP. `direct ADDRESS SERVICE KEY.pem` signs the
token of adbd with an RSA key; `adb keygen FILE` makes one. The programs do not implement TLS, so
they cannot use the port of wireless debugging. Python: standard library only, with `openssl` for the
signature. Bash: `/dev/tcp`, `od`, and `openssl`.

The Python and bash versions have the same options and the same output.

Tested on Android 17 QPR2 (build CP4A.261205.010).
