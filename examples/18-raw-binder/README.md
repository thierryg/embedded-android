# 18-raw-binder: the protocol of the Binder driver, without libbinder

C programs that open `/dev/binder`, map the receive buffer, and exchange `BC_*` commands and
`BR_*` returns with `ioctl(BINDER_WRITE_READ)`. `rawbinder.c` holds the protocol and prints
every command.

| Program | What it shows |
|---|---|
| `sm` | the service manager: ping, list of the services, handle and interface of a service |
| `server`, `client` | a context manager, an object created by a call, references, one-way, death |
| `states` | the size limits, the detection of one-way spam, a frozen and a dead process |
| `world` | runs a command in a private Binder world: new mount namespace, new binderfs |

    make
    make check      # on the virtual device of ../cuttlefish/cvd.sh
    adb shell /data/local/tmp/rb-sm -v get activity           # as the user shell

`server`, `client`, and `states` need a device without a context manager. `world` gives them
one: it mounts a new instance of binderfs in a private mount namespace. It must run as root
(a userdebug build), and changes nothing for the rest of the system:

    ./world ./states /dev/binder
    ./world -s service list         # another servicemanager: it knows only itself

Expected result: the test prints the exchange of `client` and `server`, and `7 passed`.
