# 36-bpf-maps: how the kernel counts and filters the traffic

`netmaps.c` reads the BPF maps that the network programs of Android share with `system_server`:
counters per UID and per interface, firewall chains, permissions, local networks, socket tags.
It uses the system call `bpf(2)` without a library. It must run as root.

    make check
    ../cuttlefish/cvd.sh sh '/data/local/tmp/netmaps rules'

The test sends pings to the gateway of the device with the UID of two applications, changes the
firewall with `cmd connectivity`, and compares what the maps say with what the network does:

| Case | Result |
|---|---|
| application in the background | dropped (chain `BACKGROUND`) |
| allowed in the background, with the permission `ACCESS_LOCAL_NETWORK` | passes |
| allowed in the background, without it | dropped |
| chain `OEM_DENY_3` | dropped |
