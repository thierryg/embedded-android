# 36-ethernet: a second Ethernet port, its configuration, and its network

`cable.sh` creates a virtual Ethernet port `eth9` whose cable goes to another "machine" (a network
namespace with a small server). `EthernetService` discovers the port because of its name.
`ethconf`, a Java program started by `app_process`, configures it and follows a network request:

    make check

| Command (as root) | Effect |
|---|---|
| `ethconf list` | interfaces and their configuration |
| `ethconf static eth9 10.9.0.2/24 10.9.0.1` | static address, gateway (also used as DNS server) |
| `ethconf dhcp eth9` | back to DHCP |
| `ethconf watch 9 10.9.0.1 7777` | request a network, print the callbacks, talk to the server |

Expected result: the network appears next to the default one, is never validated (it has no
Internet), does not become the default network, and is lost when the other end goes down.
The configuration is stored in `/data/misc/apexdata/com.android.tethering/misc/ethernet`; the test
does not run if this file exists, and removes the one that it creates.
